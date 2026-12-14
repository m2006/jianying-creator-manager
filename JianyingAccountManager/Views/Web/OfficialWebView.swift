import SwiftUI
import UIKit
import WebKit

/// 官方网页容器：每个账号使用独立的持久化 `WKWebsiteDataStore`（iOS 17+ `forIdentifier:`），
/// 互不共享 Cookie / 本地存储。
/// 页面加载完成后，由外层调用 `readVisibleText()`，用 `evaluateJavaScript` 读取
/// 当前文档已经渲染出来的可见文字（`document.body.innerText`），不读取 Cookie / token，不拦截网络请求。
struct OfficialWebView: UIViewRepresentable {
    let storeIdentifier: UUID
    let startURL: URL
    /// 使用桌面版 Safari User-Agent，让官方登录页显示电脑版二维码登录。
    var usesDesktopUserAgent: Bool = false
    /// 页面缩放比例，桌面版页面在手机上显示较小，可适当放大二维码。
    var pageZoom: CGFloat = 1.0
    var onTitleChange: ((String?) -> Void)? = nil
    var onURLChange: ((URL?) -> Void)? = nil
    var onLoadingChange: ((Bool) -> Void)? = nil
    /// 一次页面加载完成（含失败）时回调。
    var onPageLoaded: (() -> Void)? = nil
    /// 外层通过它拿到当前 WKWebView，用于读取可见文字。
    var reader: VisibleTextReader? = nil

    static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: storeIdentifier)
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        if usesDesktopUserAgent {
            config.customUserAgent = Self.desktopUserAgent
        }

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.pageZoom = pageZoom
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear

        context.coordinator.observe(webView)
        reader?.webView = webView
        webView.load(URLRequest(url: startURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if let reader, reader.webView == nil {
            reader.webView = webView
        }
        if abs(webView.pageZoom - pageZoom) > 0.001 {
            webView.pageZoom = pageZoom
        }
        // 切换账号时外层会换新的 Representable 实例；此处不主动改 store。
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.teardown()
        if coordinator.parent.reader?.webView === uiView {
            coordinator.parent.reader?.webView = nil
        }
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

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.onPageLoaded?()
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

/// 读取 WKWebView 当前页面的可见文字。只执行 `document.body.innerText`，
/// 不读取 Cookie、localStorage、请求内容或密码框的值。
@MainActor
final class VisibleTextReader {
    weak var webView: WKWebView?

    struct QRCodePayload {
        let dataURL: String?
        let sourceURL: String?
    }

    private static let script = """
    (function () {
      try {
        if (!document.body) { return ""; }
        return document.body.innerText || "";
      } catch (e) {
        return "";
      }
    })();
    """

    private static let qrScript = """
    (function () {
      try {
        function hintOf(el) {
          var cls = "";
          try { cls = typeof el.className === "string" ? el.className : ""; } catch (e) {}
          var extra = "";
          try {
            extra = (el.getAttribute("alt") || "") + " " + (el.getAttribute("aria-label") || "") + " " + (el.getAttribute("data-testid") || "");
          } catch (e) {}
          return ((el.id || "") + " " + cls + " " + extra).toLowerCase();
        }
        var candidates = [];
        var nodes = document.querySelectorAll("canvas, img");
        for (var i = 0; i < nodes.length; i++) {
          var el = nodes[i];
          var r = el.getBoundingClientRect();
          if (r.width < 64 || r.height < 64 || r.width > 700 || r.height > 700) continue;
          var ratio = Math.min(r.width, r.height) / Math.max(r.width, r.height);
          if (ratio < 0.72) continue;
          var cs = window.getComputedStyle(el);
          if (!cs || cs.display === "none" || cs.visibility === "hidden" || parseFloat(cs.opacity || "1") < 0.05) continue;
          if (r.bottom <= 0 || r.right <= 0 || r.top >= window.innerHeight || r.left >= window.innerWidth) continue;
          var score = r.width;
          if (el.tagName === "CANVAS") score += 200;
          if (/qr|qrcode|scan|login|code/.test(hintOf(el))) score += 1000;
          candidates.push({ el: el, score: score });
        }
        candidates.sort(function (a, b) { return b.score - a.score; });
        for (var j = 0; j < candidates.length; j++) {
          var el = candidates[j].el;
          var dataUrl = null;
          var src = null;
          try {
            if (el.tagName === "CANVAS") {
              dataUrl = el.toDataURL("image/png");
            } else {
              src = el.currentSrc || el.src || null;
              var w = el.naturalWidth || el.width || 0;
              var h = el.naturalHeight || el.height || 0;
              if (w > 0 && h > 0 && w <= 1400 && h <= 1400) {
                var c = document.createElement("canvas");
                c.width = w;
                c.height = h;
                var ctx = c.getContext("2d");
                ctx.drawImage(el, 0, 0, w, h);
                try { dataUrl = c.toDataURL("image/png"); } catch (err) { dataUrl = null; }
              }
              if (!dataUrl && src && src.indexOf("data:image") === 0) dataUrl = src;
            }
          } catch (err) {}
          if (dataUrl || src) {
            return JSON.stringify({ dataUrl: dataUrl || null, src: src || null });
          }
        }
        return "";
      } catch (e) {
        return "";
      }
    })();
    """

    /// 返回可见文字；页面不是 http(s) 或读取失败时返回 nil。
    func readVisibleText() async -> String? {
        guard let webView else { return nil }
        guard let scheme = webView.url?.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        do {
            let value = try await webView.evaluateJavaScript(Self.script)
            return value as? String
        } catch {
            return nil
        }
    }

    /// 从官方登录页里找出方形二维码元素（canvas / img），返回图片数据。
    func readQRCode() async -> QRCodePayload? {
        guard let webView else { return nil }
        guard let scheme = webView.url?.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        do {
            let value = try await webView.evaluateJavaScript(Self.qrScript)
            guard let raw = value as? String, !raw.isEmpty,
                  let data = raw.data(using: .utf8),
                  let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            return QRCodePayload(
                dataURL: object["dataUrl"] as? String,
                sourceURL: object["src"] as? String
            )
        } catch {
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
