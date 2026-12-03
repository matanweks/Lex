import Combine
import LexCore
import MediaPlayer
import UIKit
import WebKit

/// Loads an article from its link: posts and Articles on X through FxTwitter, any other page
/// in a hidden web view that runs the page script (`ArticleExtract.js`, Firefox's Readability).
@MainActor
final class ArticleLoader: NSObject, WKNavigationDelegate {
    enum Problem: LocalizedError {
        case xPost, noText

        var errorDescription: String? {
            switch self {
            case .xPost: return "Lex couldn't get this post from X. It may be deleted, from a private account, or not a post."
            case .noText: return "Lex couldn't find an article on this page. In Safari, open the article, then share it to Lex."
            }
        }
    }

    private var webView: WKWebView?
    private var loaded: CheckedContinuation<Void, Never>?

    func load(_ url: URL) async throws -> Article {
        if let id = ArticleLink.xPostID(url) {
            var request = URLRequest(url: FxTwitter.url(for: id), timeoutInterval: 20)
            request.setValue("Lex (personal reader)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let article = FxTwitter.article(from: data, url: url) else { throw Problem.xPost }
            return article
        }
        return try await loadPage(url)
    }

    private func loadPage(_ url: URL) async throws -> Article {
        let config = WKWebViewConfiguration()
        // Nothing kept between pages: no cookies, no history.
        config.websiteDataStore = .nonPersistent()
        config.applicationNameForUserAgent = "Version/26.0 Mobile/15E148 Safari/604.1"
        config.mediaTypesRequiringUserActionForPlayback = .all
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: config)
        web.navigationDelegate = self
        webView = web
        defer {
            web.stopLoading()
            webView = nil
        }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            loaded = done
            web.load(URLRequest(url: url, timeoutInterval: 25))
            // Some pages never quite finish (ads, live updates): read what's there by then.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(15))
                self?.finishLoading()
            }
        }
        guard let file = Bundle.main.url(forResource: "ArticleExtract", withExtension: "js"),
              let script = try? String(contentsOf: file, encoding: .utf8) else { throw Problem.noText }
        // Pages that fill in their text with JavaScript, or are slow, get a moment more, then
        // a second try.
        for wait in [1.2, 4.0] {
            try await Task.sleep(for: .seconds(wait))
            if let article = await extract(web, script) { return article }
        }
        throw Problem.noText
    }

    private func extract(_ web: WKWebView, _ script: String) async -> Article? {
        do {
            let page = try await web.evaluateJavaScript(script + "\nLexArticle.extract();") as? [String: Any]
            voiceLog.info("page script: \((page?["text"] as? String)?.count ?? 0) characters")
            return page.flatMap(Article.init(extracted:))
        } catch {
            voiceLog.error("page script failed: \((error as NSError).code)")
            return nil
        }
    }

    private func finishLoading() {
        loaded?.resume()
        loaded = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finishLoading() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finishLoading() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        // A redirect cancels the first load; the next one finishes.
        if (error as NSError).code != NSURLErrorCancelled { finishLoading() }
    }
}

/// The Read tab: the article you shared or pasted, read aloud (on with the phone locked, with
/// the lock screen's controls), summarized or translated, and what you read lately.
@MainActor
final class ArticleModel: ObservableObject {
    enum State: Equatable {
        case empty
        case loading(URL)
        case ready(Article)
        case failed(String, URL?)
    }

    /// A summary or a translation, made from the article or from the summary.
    struct Result: Equatable {
        enum Kind { case summary, translation }
        var kind: Kind
        var title: String
        var text = ""
        var done = false
        var problem: String?
        /// "1 of 4" while a long article is translated part by part.
        var progress: String?
    }

    @Published private(set) var state = State.empty
    @Published private(set) var result: Result?
    @Published private(set) var recent: [Article] = []
    /// When you finished each article (by its id): marked by you, or heard to the end.
    @Published private(set) var readAt: [String: Date] = [:]
    /// What's being read aloud ("Article", "Summary"), for the player bar and the lock screen.
    @Published private(set) var reading: String?
    let reader = Reader()

    private var loadTask: Task<Void, Never>?
    private var workTask: Task<Void, Never>?
    /// The summary or translation being written; an older one's late words are dropped.
    private var runID = UUID()
    /// The try at the part being written; a dropped try's late words are dropped too.
    private var tryID = UUID()
    /// After a part failed: goes on from that part, keeping the parts before.
    private var resume: (() -> Void)?
    /// Lets a summary or translation finish while you're briefly in another app.
    private var background = UIBackgroundTaskIdentifier.invalid
    private var watching: Set<AnyCancellable> = []
    private static var recentFile: URL { LocalStore.folder.appendingPathComponent("Articles.json") }
    private static let readKey = "articlesRead"
    /// What's being read aloud is the whole article (or its whole translation), so hearing it
    /// to the end marks it read; a summary doesn't.
    private var readingWholeArticle = false

    init() {
        if let data = try? Data(contentsOf: Self.recentFile), let saved = try? JSONDecoder().decode([Article].self, from: data) { recent = saved }
        readAt = LocalStore.defaults.dictionary(forKey: Self.readKey) as? [String: Date] ?? [:]
        reader.onFinished = { [weak self] in
            guard let self, self.readingWholeArticle, let article = self.article else { return }
            self.setRead(article, true)
        }
        reader.$phase.combineLatest(reader.$speed).sink { [weak self] phase, _ in
            Task { @MainActor in self?.updateLockScreen(phase) }
        }.store(in: &watching)
        let center = MPRemoteCommandCenter.shared()
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.reader.togglePause() }
            return .success
        }
        center.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { if self?.reader.phase == .paused { self?.reader.togglePause() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { if self?.reader.phase == .playing { self?.reader.togglePause() } }
            return .success
        }
        // The lock screen's ±15 seconds, and its speed choices.
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: Reader.skipSeconds)]
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: Reader.skipSeconds)]
        center.skipForwardCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.reader.skip(Reader.skipSeconds) }
            return .success
        }
        center.skipBackwardCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.reader.skip(-Reader.skipSeconds) }
            return .success
        }
        center.changePlaybackRateCommand.supportedPlaybackRates = Reader.speeds.map { NSNumber(value: $0) }
        center.changePlaybackRateCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackRateCommandEvent,
                  let rate = Reader.speeds.first(where: { abs($0 - Double(event.playbackRate)) < 0.01 }) else { return .commandFailed }
            MainActor.assumeIsolated { self?.reader.setSpeed(rate) }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.stopReading() }
            return .success
        }
    }

    var article: Article? {
        if case .ready(let article) = state { return article }
        return nil
    }

    // MARK: Opening

    func open(_ url: URL) {
        stopWork()
        state = .loading(url)
        loadTask?.cancel()
        // A loader of its own, so a link opened meanwhile doesn't disturb this one.
        let loader = ArticleLoader()
        loadTask = Task {
            do {
                let article = try await loader.load(url)
                guard !Task.isCancelled else { return }
                show(article)
            } catch {
                guard !Task.isCancelled else { return }
                state = .failed(error.localizedDescription, url)
            }
        }
    }

    func show(_ article: Article) {
        stopWork()
        loadTask?.cancel()
        state = .ready(article)
        recent = Array(([article] + recent.filter { $0.id != article.id }).prefix(12))
        try? FileManager.default.createDirectory(at: Self.recentFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(recent).write(to: Self.recentFile, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Text copied or shared as a link (or the link itself).
    @discardableResult
    func open(text: String) -> Bool {
        guard let url = ArticleLink.find(in: text) else { return false }
        open(url)
        return true
    }

    /// The article the share sheet left for the app, if there is one.
    func takeFromShareSheet() -> Bool {
        guard let item = ArticleInbox.take() else { return false }
        if let article = item.article {
            show(article)
        } else if let url = URL(string: item.url) {
            open(url)
        } else {
            return false
        }
        return true
    }

    func close() {
        stopWork()
        loadTask?.cancel()
        state = .empty
    }

    func isRead(_ article: Article) -> Bool { readAt[article.id] != nil }

    func setRead(_ article: Article, _ read: Bool) {
        setRead(ids: [article.id], read)
    }

    /// Several at once (the list's Select).
    func setRead(ids: Set<String>, _ read: Bool) {
        for id in ids { readAt[id] = read ? Date() : nil }
        saveRead()
    }

    /// Only for the articles still listed.
    private func saveRead() {
        let listed = Set(recent.map(\.id))
        readAt = readAt.filter { listed.contains($0.key) }
        LocalStore.defaults.set(readAt, forKey: Self.readKey)
    }

    func forget(_ article: Article) {
        forget(ids: [article.id])
    }

    func forget(ids: Set<String>) {
        recent.removeAll { ids.contains($0.id) }
        saveRead()
        try? JSONEncoder().encode(recent).write(to: Self.recentFile, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    // MARK: Claude

    func summarize() {
        guard let article else { return }
        let model = Prefs.current.rewriteModel
        run(Result(kind: .summary, title: "Summary"), parts: [article.text]) { part, _, _, onText in
            try await LexEngine.claude.assist(text: part, instruction: RefineAction.articleSummary.instruction, model: model, onText: onText)
        }
    }

    /// The whole article, part by part (a long one is too much for one answer), each part with
    /// the whole article as context and the end of the part before.
    func translate() {
        guard let article else { return }
        let target = Translation.target(for: article.text)
        translate(article.text, title: article.title, into: target, as: "In \(target)")
    }

    /// The summary in the other language.
    func translateResult() {
        guard let result, result.done, !result.text.isEmpty, let article else { return }
        let target = Translation.target(for: result.text)
        translate(result.text, title: "Summary of \(article.title)", into: target, as: "Summary in \(target)")
    }

    private func translate(_ text: String, title: String, into target: String, as label: String) {
        let parts = ArticleText.chunks(text, words: 1000)
        let model = Prefs.articleModel
        run(Result(kind: .translation, title: label), parts: parts) { part, i, before, onText in
            try await LexEngine.claude.translateArticlePart(part, number: i + 1, of: parts.count, article: text, title: title,
                                                            previous: ArticleText.tail(before), into: target, model: model, onText: onText)
        }
    }

    func closeResult() {
        workTask?.cancel()
        runID = UUID()
        resume = nil
        holdInBackground(false)
        if reading != nil, reading != "Article" { stopReading() }
        result = nil
    }

    /// After a part failed: whether Try Again can go on from it.
    var canResume: Bool { resume != nil }

    func tryAgain() { resume?() }

    /// Writes the result part by part with `write` (the part, its index, what's written so far,
    /// and a callback for the text as it streams in), showing it as it comes. A part whose
    /// connection drops is written again, up to twice; if it still fails, Try Again goes on from
    /// that part (`first`, after the text written before it, `written`).
    private func run(_ start: Result, parts: [String], first: Int = 0, written: String = "",
                     write: @escaping (String, Int, String, @escaping (String) -> Void) async throws -> String) {
        workTask?.cancel()
        if reading != nil, reading != "Article" { stopReading() }
        result = start
        resume = nil
        let id = UUID()
        runID = id
        holdInBackground(true)
        workTask = Task {
            defer { if runID == id { holdInBackground(false) } }
            var done = written
            for i in first..<parts.count {
                let part = parts[i]
                let progress = parts.count > 1 ? "\(i + 1) of \(parts.count)" : nil
                result?.progress = progress
                let before = done.isEmpty ? "" : done + "\n\n"
                var tries = 0
                while true {
                    let attempt = UUID()
                    tryID = attempt
                    do {
                        let text = try await write(part, i, done) { partial in
                            Task { @MainActor [weak self] in
                                guard let self, self.runID == id, self.tryID == attempt, self.result?.done == false else { return }
                                self.result?.text = before + partial
                            }
                        }
                        guard !Task.isCancelled else { return }
                        done = before + text.trimmingCharacters(in: .whitespacesAndNewlines)
                        result?.text = done
                        break
                    } catch {
                        guard !Task.isCancelled else { return }
                        tries += 1
                        if tries <= 2, Self.passes(error) {
                            // Start the part over: drop what came of it, wait a moment, ask again.
                            tryID = UUID()
                            result?.text = done
                            result?.progress = "Reconnecting…"
                            try? await Task.sleep(for: .seconds(tries == 1 ? 2 : 5))
                            guard !Task.isCancelled else { return }
                            result?.progress = progress
                            continue
                        }
                        let partial = Result(kind: start.kind, title: start.title, text: done)
                        resume = { [weak self] in self?.run(partial, parts: parts, first: i, written: done, write: write) }
                        result?.text = done
                        result?.problem = error.localizedDescription
                        result?.done = true
                        return
                    }
                }
            }
            result?.progress = nil
            result?.done = true
        }
    }

    /// A connection that dropped or timed out (the phone changed networks, or Lex spent a while
    /// in the background), or Anthropic busy for a moment: worth asking again.
    private static func passes(_ error: Error) -> Bool {
        if let error = error as? URLError {
            return [.networkConnectionLost, .timedOut, .notConnectedToInternet, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed]
                .contains(error.code)
        }
        if case ClaudeError.http(let code, _) = error { return [500, 502, 503, 504, 529].contains(code) }
        return false
    }

    /// While a summary or translation is written, iOS lets Lex go on for a while in the
    /// background, so a quick look at another app doesn't drop the connection.
    private func holdInBackground(_ hold: Bool) {
        if hold, background == .invalid {
            background = UIApplication.shared.beginBackgroundTask(withName: "Lex article") { [weak self] in
                MainActor.assumeIsolated { self?.holdInBackground(false) }
            }
        } else if !hold, background != .invalid {
            UIApplication.shared.endBackgroundTask(background)
            background = .invalid
        }
    }

    private func stopWork() {
        workTask?.cancel()
        runID = UUID()
        resume = nil
        holdInBackground(false)
        result = nil
        stopReading()
    }

    // MARK: Reading aloud

    func read(_ text: String, as label: String) {
        if reading == label, reader.isActive {
            reader.togglePause()
            return
        }
        reader.read(text)
        reading = label
        readingWholeArticle = label == "Article" || (result?.kind == .translation && result?.title.hasPrefix("Summary") == false)
    }

    func stopReading() {
        reader.stop()
        reading = nil
    }

    private func updateLockScreen(_ phase: Reader.Phase) {
        guard phase != .idle, let article else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: reading == "Article" || reading == nil ? article.title : "\(reading ?? ""): \(article.title)",
            MPMediaItemPropertyArtist: article.site.isEmpty ? "Lex" : article.site,
            MPNowPlayingInfoPropertyPlaybackRate: phase == .playing ? reader.speed : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: reader.speed,
        ]
    }
}
