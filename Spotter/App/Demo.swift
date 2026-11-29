import SpotterCore
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// The 3D movement demos (Web/demo.html: the human body in body.glb posed by rigs.js, on three.js).
/// There's one web view, moved to whichever screen shows a demo, so there's one WebGL context
/// however many screens are stacked.
@MainActor
final class DemoEngine: NSObject, WKScriptMessageHandler {
    static let shared = DemoEngine()

    struct Config: Equatable, Encodable {
        var rig: String
        var weight: Double
        var path = false
        /// q (front three-quarter), s, f, b (back three-quarter), or auto: q, or b when the muscles
        /// it works face away.
        var view = "q"
        /// Lit on the body: primary red, secondary amber.
        var muscles = Muscles()
        var interactive = false
        var zoom = 1.0
        var ty = 0.0
        /// "dark", "light" or "soft".
        var theme = "dark"
        /// Which screen wins when several want the demo: Today 0, the workout 1, a sheet 2.
        var level = 0

        private enum CodingKeys: String, CodingKey { case rig, weight, path, view, muscles, interactive, zoom, ty, theme }
    }

    private final class Host {
        weak var view: UIView?
        var config: Config

        init(view: UIView, config: Config) {
            self.view = view
            self.config = config
        }
    }

    let web: WKWebView
    private var ready = false
    private var queued: [String] = []
    private var hosts: [Host] = []

    override init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        // From a custom scheme, not file://: WebKit won't run module scripts or fetch body.glb from files.
        config.setURLSchemeHandler(BundleFiles(), forURLScheme: BundleFiles.scheme)
        web = WKWebView(frame: CGRect(x: 0, y: 0, width: 300, height: 200), configuration: config)
        super.init()
        controller.add(WeakHandler(self), name: "spotter")
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.load(URLRequest(url: URL(string: "\(BundleFiles.scheme)://app/demo.html")!))
    }

    nonisolated func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        let body = message.body as? String
        Task { @MainActor in
            guard body == "ready" else { return }
            self.ready = true
            let pending = self.queued
            self.queued = []
            for script in pending { self.web.evaluateJavaScript(script) }
        }
    }

    func attach(_ view: UIView, config: Config) {
        hosts.removeAll { $0.view == nil || $0.view === view }
        hosts.append(Host(view: view, config: config))
        showBest()
    }

    func update(_ view: UIView, config: Config) {
        guard let host = hosts.first(where: { $0.view === view }) else { return attach(view, config: config) }
        guard host.config != config else { return }
        host.config = config
        if web.superview === view { show(on: view, config) }
    }

    func detach(_ view: UIView) {
        hosts.removeAll { $0.view == nil || $0.view === view }
        if web.superview === view { web.removeFromSuperview() }
        showBest()
    }

    /// The demo goes to the screen on top: the highest level, and the newest among equals.
    private func showBest() {
        let live = hosts.filter { $0.view?.window != nil }
        guard let best = live.max(by: { $0.config.level <= $1.config.level }), let v = best.view else {
            if web.superview == nil { run("spotter.hide()") }
            return
        }
        show(on: v, best.config)
    }

    func play(_ on: Bool) { run("spotter.play(\(on))") }
    func speed(_ x: Double) { run("spotter.speed(\(x))") }

    private func show(on view: UIView, _ c: Config) {
        if web.superview !== view {
            web.removeFromSuperview()
            web.frame = view.bounds
            view.addSubview(web)
        }
        web.isUserInteractionEnabled = c.interactive
        guard let json = try? JSONEncoder().encode(c) else { return }
        run("spotter.show(\(String(decoding: json, as: UTF8.self)))")
    }

    private func run(_ script: String) {
        if ready { web.evaluateJavaScript(script) } else { queued.append(script) }
    }
}

/// Serves the demo's files (demo.html, rigs.js, three.js, body.glb) from the app bundle.
private final class BundleFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "spotter-demo"

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let name = url.lastPathComponent
        let ext = (name as NSString).pathExtension.lowercased()
        let allowed = ["html", "js", "glb"]
        guard allowed.contains(ext), let file = Bundle.main.url(forResource: (name as NSString).deletingPathExtension, withExtension: ext),
              let data = try? Data(contentsOf: file) else {
            task.didReceive(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!)
            task.didFinish()
            return
        }
        let type = ext == "js" ? "text/javascript" : ext == "glb" ? "model/gltf-binary" : UTType(filenameExtension: ext)?.preferredMIMEType ?? "text/html"
        task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                        headerFields: ["Content-Type": type, "Content-Length": "\(data.count)", "Access-Control-Allow-Origin": "*"])!)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// WKUserContentController keeps its handlers; this keeps it from keeping the engine.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(c, didReceive: message)
    }
}

/// A movement demo on screen. Without a demo for the exercise, a quiet placeholder.
struct DemoView: View {
    var rig: String?
    var weight: Double = 0
    var path = false
    var view = "q"
    var muscles = Muscles()
    var interactive = false
    var zoom = 1.0
    var ty = 0.0
    var theme: String? = nil
    /// Today 0, the workout 1, a sheet 2 (see DemoEngine.Config.level).
    var level = 0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let rig {
            DemoHost(config: .init(rig: rig, weight: weight, path: path, view: view, muscles: muscles, interactive: interactive, zoom: zoom, ty: ty,
                                   theme: theme ?? (scheme == .dark ? "dark" : "light"), level: level))
        } else {
            ZStack {
                Rectangle().fill(.quaternary)
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 44))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

private struct DemoHost: UIViewRepresentable {
    let config: DemoEngine.Config

    func makeUIView(context: Context) -> HostView {
        let v = HostView()
        v.config = config
        v.backgroundColor = .clear
        return v
    }

    func updateUIView(_ v: HostView, context: Context) {
        v.config = config
        if v.window != nil { DemoEngine.shared.update(v, config: config) }
    }

    static func dismantleUIView(_ v: HostView, coordinator: ()) {
        DemoEngine.shared.detach(v)
    }

    final class HostView: UIView {
        var config = DemoEngine.Config(rig: "bench", weight: 0)

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { DemoEngine.shared.attach(self, config: config) }
        }
    }
}
