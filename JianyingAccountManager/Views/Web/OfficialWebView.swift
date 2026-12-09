import SwiftUI
import UIKit
import WebKit

/// 官方网页容器：每个账号使用独立的持久化 `WKWebsiteDataStore`（iOS 17+ `forIdentifier:`），
/// 互不共享 Cookie / 本地存储。不注入任何读取收益/流量的脚本。
struct OfficialWebView: UIViewRepresentable {
    let storeIdentifier: UUID
    let startURL: URL
    var onTitleChange: ((String?) -> Void)? = nil
    var onURLChange: ((URL?) -> Void)? = nil
    var onLoadingChange: ((Bool) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: storeIdentifier)
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear

        context.coordinator.observe(webView)
        webView.load(URLRequest(url: startURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        // 切换账号时外层会换新的 Representable 实例；此处不主动改 store。
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.teardown()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: OfficialWebView
        private var titleObs: NSKeyValueObservation?
        private var urlObs: NSKeyValueObservation?
        private var loadingObs: NSKeyValueObservation?

        init(parent: OfficialWebView) {
            self.parent = parent
        }

        func observe(_ webView: WKWebView) {
            titleObs = webView.observe(\.title, options: [.new]) { [weak self] view, _ in
                self?.parent.onTitleChange?(view.title)
            }
            urlObs = webView.observe(\.url, options: [.new]) { [weak self] view, _ in
                self?.parent.onURLChange?(view.url)
            }
            loadingObs = webView.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                self?.parent.onLoadingChange?(view.isLoading)
            }
        }

        func teardown() {
            titleObs?.invalidate()
            urlObs?.invalidate()
            loadingObs?.invalidate()
            titleObs = nil
            urlObs = nil
            loadingObs = nil
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            // 允许 about:blank / 同源跳转；非 HTTP(S) 交给系统（如拨号）
            if let scheme = url.scheme?.lowercased(),
               scheme != "http", scheme != "https", scheme != "about" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            // 把 target=_blank 收到当前页，避免丢进新窗口
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}

enum OfficialWebDataStore {
    /// 每个本地账号用自身 `uuid` 作为独立 Website Data Store 标识。
    static func store(for accountID: UUID) -> WKWebsiteDataStore {
        WKWebsiteDataStore(forIdentifier: accountID)
    }

    @MainActor
    static func clearAllData(for accountID: UUID) async {
        let store = store(for: accountID)
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await store.dataRecords(ofTypes: types)
        await store.removeData(ofTypes: types, for: records)
    }
}
