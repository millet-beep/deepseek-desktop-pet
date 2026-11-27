import Cocoa
import WebKit

protocol SettingsWindowDelegate: AnyObject {
    func settingsSnapshot() -> [String: Any]
    func settingsAvatarPayload() -> [String: Any]
    func settingsWindow(_ controller: SettingsWindowController,
                        didReceive message: [String: Any])
}

/// A small WKWebView window that reuses the same settings page as Windows.
/// All values are applied immediately; the page only asks the native shell to
/// persist them and to perform menu-level actions.
final class SettingsWindowController: NSWindowController,
                                      WKScriptMessageHandler,
                                      WKNavigationDelegate {
    weak var settingsDelegate: SettingsWindowDelegate?

    private var webView: WKWebView!
    private var pageReady = false
    private var lastAvatarDataURL: String?

    init(delegate: SettingsWindowDelegate) {
        self.settingsDelegate = delegate

        let configuration = WKWebViewConfiguration()
        configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")

        let controller = WKUserContentController()
        let bootstrap = """
        window.SettingsNative = {
          send: function (message) {
            window.webkit.messageHandlers.settings.postMessage(message);
          }
        };
        """
        controller.addUserScript(WKUserScript(
            source: bootstrap,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        configuration.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false
        webView.menu = NSMenu()
        self.webView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 610, height: 790),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "\(PetPreferences.name) · 设置"
        window.contentView = webView
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 520, height: 640)
        window.backgroundColor = NSColor(calibratedRed: 0.93, green: 0.96, blue: 1.0, alpha: 1.0)
        window.titlebarAppearsTransparent = true
        window.center()

        super.init(window: window)

        // Keep the message handler on the controller (not the app delegate) so
        // the page-ready handshake and state pushes stay in one place. The
        // controller strongly retains itself through the user content controller
        // and the app delegate retains the window controller for the app's life.
        configuration.userContentController.add(self, name: "settings")
        webView.navigationDelegate = self
        loadPage()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func loadPage() {
        guard let resourceURL = Bundle.main.resourceURL else { return }
        let indexURL = resourceURL
            .appendingPathComponent("web", isDirectory: true)
            .appendingPathComponent("settings.html", isDirectory: false)
        webView.loadFileURL(indexURL, allowingReadAccessTo: resourceURL)
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.title = "\(PetPreferences.name) · 设置"
        refresh()
    }

    /// Test hook used by the debug snapshot environment variables.
    func captureSnapshot(to url: URL, completion: @escaping () -> Void) {
        let configuration = WKSnapshotConfiguration()
        configuration.rect = webView.bounds
        configuration.afterScreenUpdates = true
        webView.takeSnapshot(with: configuration) { image, error in
            defer { completion() }
            if let error = error {
                NSLog("ClaudePet settings snapshot error: \(error.localizedDescription)")
                return
            }
            guard let image = image,
                  let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else { return }
            try? png.write(to: url)
            NSLog("ClaudePet settings snapshot: \(url.path)")
        }
    }

    func refresh() {
        pushState()
        pushAvatarIfNeeded(force: false)
    }

    func showError(_ message: String) {
        guard pageReady else { return }
        evaluate("""
        window.dispatchEvent(new CustomEvent('settings-error', { detail: \(jsonLiteral(message)) }));
        """)
    }

    private func pushState() {
        guard pageReady, let delegate = settingsDelegate else { return }
        let state = delegate.settingsSnapshot()
        evaluate("""
        window.dispatchEvent(new CustomEvent('settings-state', { detail: \(jsonLiteral(state)) }));
        """)
        window?.title = "\(PetPreferences.name) · 设置"
    }

    private func pushAvatarIfNeeded(force: Bool) {
        guard pageReady, let delegate = settingsDelegate else { return }
        let payload = delegate.settingsAvatarPayload()
        let data = (payload["data"] as? String) ?? ""
        if !force, data == lastAvatarDataURL { return }
        lastAvatarDataURL = data
        evaluate("""
        window.dispatchEvent(new CustomEvent('settings-avatar', { detail: \(jsonLiteral(payload)) }));
        """)
    }

    private func evaluate(_ javascript: String) {
        guard pageReady else { return }
        webView.evaluateJavaScript(javascript) { _, error in
            if let error = error {
                NSLog("ClaudePet settings JS error: \(error.localizedDescription)")
            }
        }
    }

    private func jsonLiteral(_ object: Any) -> String {
        if JSONSerialization.isValidJSONObject(object),
           let data = try? JSONSerialization.data(withJSONObject: object),
           let string = String(data: data, encoding: .utf8) {
            return string
        }
        // Top-level fragments (for example an error string) are valid in
        // JavaScript but not as JSONSerialization roots; wrap and unwrap.
        if let data = try? JSONSerialization.data(withJSONObject: [object]),
           let string = String(data: data, encoding: .utf8) {
            return String(string.dropFirst().dropLast())
        }
        return "null"
    }

    // MARK: WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "settings",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }

        if type == "ready" {
            pageReady = true
            refresh()
            return
        }
        settingsDelegate?.settingsWindow(self, didReceive: body)
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        NSLog("ClaudePet: settings page loaded")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        NSLog("ClaudePet: settings navigation failed: \(error.localizedDescription)")
    }
}
