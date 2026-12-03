#if DEBUG
import Foundation
import LexCore

/// Test support: answers Claude requests with canned text, so the app, the share sheet and
/// Shortcuts can be tried in the Simulator without an API key. Launching the app with
/// `-LexStubClaude YES` turns it on and `NO` off; the share sheet and Shortcuts follow.
final class StubClaude: URLProtocol {
    static var isOn: Bool { SharedDefaults.standard.bool(forKey: "debugStubClaude") }

    /// Reads the launch argument and shares it with the extensions. A launch without it (iOS
    /// starting Lex for a shortcut) leaves the setting as it was.
    static func configure() {
        guard UserDefaults.standard.object(forKey: "LexStubClaude") != nil else { return }
        SharedDefaults.standard.set(UserDefaults.standard.bool(forKey: "LexStubClaude"), forKey: "debugStubClaude")
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "api.anthropic.com" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    /// `-LexStubDrops N`: the next N requests lose their connection after a word, as when the
    /// phone changes networks or Lex is in the background a while.
    nonisolated(unsafe) static var drops = UserDefaults.standard.integer(forKey: "LexStubDrops")

    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["content-type": "text/event-stream"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if Self.drops > 0 {
            Self.drops -= 1
            let delta = ["type": "content_block_delta", "index": 0, "delta": ["type": "text_delta", "text": "Half a "]] as [String: Any]
            client?.urlProtocol(self, didLoad: Data(("data: " + String(decoding: try! JSONSerialization.data(withJSONObject: delta), as: UTF8.self) + "\n\n").utf8))
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
            return
        }
        var sse = ""
        for word in Self.answer(to: body()).split(separator: " ", omittingEmptySubsequences: false) {
            let delta = ["type": "content_block_delta", "index": 0, "delta": ["type": "text_delta", "text": word + " "]] as [String: Any]
            sse += "data: " + String(decoding: try! JSONSerialization.data(withJSONObject: delta), as: UTF8.self) + "\n\n"
        }
        sse += "data: {\"type\":\"message_delta\",\"delta\":{\"stop_reason\":\"end_turn\"}}\n\n"
        client?.urlProtocol(self, didLoad: Data(sse.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    private func body() -> [String: Any] {
        var data = request.httpBody ?? Data()
        if data.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
            stream.close()
        }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    /// Echoes the text with a tag naming what was asked, so a test can see which action ran.
    static func answer(to body: [String: Any]) -> String {
        // A message is text, or blocks of text (the article translation's).
        let content = (body["messages"] as? [[String: Any]])?.first?["content"]
        let user = content as? String ?? ((content as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined(separator: "\n") ?? "")
        func tag(_ name: String) -> String? {
            guard let open = user.range(of: "<\(name)>"), let close = user.range(of: "</\(name)>", range: open.upperBound..<user.endIndex) else { return nil }
            return String(user[open.upperBound..<close.lowerBound])
        }
        if let open = user.range(of: "<sentence"), let start = user.range(of: ">", range: open.upperBound..<user.endIndex),
           let close = user.range(of: "</sentence>", range: start.upperBound..<user.endIndex) {
            // A sentence check: flag "has went", so the keyboard's fix can be tried.
            let sentence = user[start.upperBound..<close.lowerBound]
            return sentence.contains("has went") ? "has went | went | grammar | Wrong verb form" : "OK"
        }
        if tag("typed") != nil {
            // A sentence completion.
            return "see you there."
        }
        if let open = user.range(of: "<part"), let start = user.range(of: ">", range: open.upperBound..<user.endIndex),
           let close = user.range(of: "</part>", range: start.upperBound..<user.endIndex) {
            // An article part to translate.
            return "[translated] " + user[start.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let transcript = tag("transcript") {
            let tidy = transcript.replacingOccurrences(of: "um ", with: "").trimmingCharacters(in: .whitespaces)
            return tidy.prefix(1).uppercased() + tidy.dropFirst() + (tidy.hasSuffix(".") ? "" : ".")
        }
        if let message = tag("message") { return "Stub: \(message.count) characters that read friendly and clear." }
        if (tag("instruction") ?? "").hasPrefix("Summarize this article") {
            return "A stub summary of \((tag("text") ?? "").split(separator: " ").count) words.\n\n• The first point.\n• The second point."
        }
        let instruction = (tag("instruction") ?? "").split(separator: " ").prefix(3).joined(separator: " ")
        return "[\(instruction)] \(tag("text") ?? "")"
    }
}
#endif
