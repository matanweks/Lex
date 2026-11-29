import SwiftUI
import WebKit

/// Spotter: a personal trainer for the gym. This first version runs the clickable design
/// (web/index.html, built from web-source/spotter.html) full-screen in a web view, with the
/// 3D engine bundled so it works offline in a basement gym.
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
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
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
