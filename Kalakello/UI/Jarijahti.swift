import SwiftUI
import WebKit

/// The local game is bundled in the IPA. Only its three save slots cross the bridge.
struct Jarijahti: UIViewRepresentable {
    @Binding var failed: Bool

    func makeCoordinator() -> Coordinator { Coordinator(failed: $failed) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let content = config.userContentController
        let store = UserDefaults.standard.dictionary(forKey: Coordinator.storeKey) as? [String:String] ?? [:]
        if let data = try? JSONSerialization.data(withJSONObject: store) {
            let script = "window.JariInitial = " + String(decoding: data, as: UTF8.self) + ";"
            content.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        content.add(context.coordinator, name: "progress")
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = UIColor(Color(hex: 0x062633))
        view.navigationDelegate = context.coordinator
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.bounces = false
        view.allowsLinkPreview = false
        if let file = Coordinator.file {
            view.loadFileURL(file, allowingReadAccessTo: file)
        } else {
            DispatchQueue.main.async { failed = true }
        }
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "progress")
        uiView.stopLoading()
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        static let storeKey = "fastfishing.jari.1"
        static let file = Bundle.main.url(forResource: "Jarijahti", withExtension: "html")
        let failed: Binding<Bool>
        init(failed: Binding<Bool>) { self.failed = failed }

        func userContentController(_ content: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let params = message.body as? [String:String],
                  let key = params["key"], let value = params["value"], value.utf8.count < 250000,
                  ["ff-audio", "ff-jarijahti-practice-1.1", "ff-vetoloki-v1:h:Oma peli"].contains(key) else { return }
            var saved = UserDefaults.standard.dictionary(forKey: Self.storeKey) as? [String:String] ?? [:]
            saved[key] = value
            UserDefaults.standard.set(saved, forKey: Self.storeKey)
        }

        func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(action.request.url?.standardizedFileURL == Self.file?.standardizedFileURL ? .allow : .cancel)
        }
        func webViewWebContentProcessDidTerminate(_ view: WKWebView) { failed.wrappedValue = true }
        func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { failed.wrappedValue = true }
        }
    }
}

struct GameScreen: View {
    @State private var failed = false
    var body: some View {
        if failed {
            ContentUnavailableView {
                Label("Peli ei käynnistynyt", systemImage: "gamecontroller")
            } description: { Text("Avaa paikallinen peli uudelleen.") } actions: { Button("Yritä uudelleen") { failed = false } }
        } else {
            Jarijahti(failed: $failed).background(Color(hex: 0x062633))
        }
    }
}
