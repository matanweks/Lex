import Security
import SwiftUI
import WebKit

/// Spotter: a personal trainer for the gym. The screens are the Spotter design (Web/index.html,
/// built from web-source/spotter.html) running full-screen in a web view, with the 3D engine
/// bundled so it works offline in a basement gym. The phone side keeps the Hevy API key in the
/// Keychain and makes the Hevy calls, so the key never reaches the page.
@main
struct SpotterApp: App {
    var body: some Scene {
        WindowGroup {
            TrainerView()
                .ignoresSafeArea()
                // The workout screens promise the screen stays on while you train.
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        }
    }
}

struct TrainerView: UIViewRepresentable {
    func makeCoordinator() -> NativeBridge { NativeBridge() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "spotter")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .systemGroupedBackground
        web.scrollView.backgroundColor = .systemGroupedBackground
        // The page lays itself out around the notch and home indicator, and scrolls inside.
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        if let page = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}
}

/// What the page asks the phone for, through `webkit.messageHandlers.spotter.postMessage(...)`,
/// which returns a promise with the answer:
///   {op: "hevy.status"}                        → {connected}
///   {op: "hevy.connect", key}                  → checks the key with Hevy, keeps it if it works
///   {op: "hevy.disconnect"}                    → forgets the key
///   {op: "hevy.request", method, path, body?}  → {status, body}, with the key added
@MainActor
final class NativeBridge: NSObject, WKScriptMessageHandlerWithReply {
    private let hevy = URL(string: "https://api.hevyapp.com")!

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let body = message.body as? [String: Any] ?? [:]
        Task {
            let answer = await handle(body)
            replyHandler(answer, nil)
        }
    }

    private func handle(_ body: [String: Any]) async -> [String: Any] {
        switch body["op"] as? String ?? "" {
        case "hevy.status":
            return ["connected": Keychain.read() != nil]
        case "hevy.connect":
            let key = (body["key"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { return ["ok": false, "status": 400] }
            var check = await send("GET", "/v1/user/info", nil, key: key)
            if check["status"] as? Int == 404 {
                check = await send("GET", "/v1/workouts/count", nil, key: key)
            }
            let ok = check["status"] as? Int == 200
            if ok { Keychain.save(key) }
            check["ok"] = ok
            return check
        case "hevy.disconnect":
            Keychain.delete()
            return ["ok": true]
        case "hevy.request":
            guard let key = Keychain.read() else { return ["status": 401, "error": "not connected"] }
            let method = (body["method"] as? String ?? "GET").uppercased()
            let path = body["path"] as? String ?? ""
            guard path.hasPrefix("/v1/"), ["GET", "POST", "PUT"].contains(method) else {
                return ["status": 400, "error": "not allowed"]
            }
            return await send(method, path, body["body"] as? String, key: key)
        default:
            return ["status": 400, "error": "unknown request"]
        }
    }

    private func send(_ method: String, _ path: String, _ json: String?, key: String) async -> [String: Any] {
        guard let url = URL(string: path, relativeTo: hevy) else { return ["status": 400, "error": "bad path"] }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = method
        request.setValue(key, forHTTPHeaderField: "api-key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let json {
            request.httpBody = Data(json.utf8)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            return ["status": status, "body": String(decoding: data, as: UTF8.self)]
        } catch {
            return ["status": 0, "error": error.localizedDescription]
        }
    }
}

/// The Hevy API key, in this iPhone's Keychain. It stays on the device (not in backups to other
/// phones) and is readable once the phone has been unlocked after a restart.
enum Keychain {
    private static let item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "dev.lex.spotter.hevy",
        kSecAttrAccount as String: "api-key",
    ]

    static func read() -> String? {
        var query = item
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
              let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ key: String) {
        delete()
        var add = item
        add[kSecValueData as String] = Data(key.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func delete() {
        SecItemDelete(item as CFDictionary)
    }
}
