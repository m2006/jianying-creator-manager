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

        let webView = WKWebView(frame: .zero, configuration: config)
        if usesDesktopUserAgent {
            webView.customUserAgent = Self.desktopUserAgent
        }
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
          var parts = [];
          var node = el;
          for (var depth = 0; node && depth < 5; node = node.parentElement, depth++) {
            var cls = "";
            try { cls = typeof node.className === "string" ? node.className : ""; } catch (e) {}
            var src = "";
            try {
              src = node.getAttribute("src") || "";
              if (src.indexOf("data:") === 0) src = "";
            } catch (e) {}
            var extra = "";
            try {
              extra = (node.getAttribute("alt") || "") + " " + (node.getAttribute("aria-label") || "") + " " + (node.getAttribute("data-testid") || "");
            } catch (e) {}
            parts.push((node.id || "") + " " + cls + " " + extra + " " + src);
          }
          return parts.join(" ").toLowerCase();
        }
        function mentionsQR(text) {
          return /qr[-_]?code/.test(text) || /(^|[^a-z0-9])qr([^a-z]|$)/.test(text) || text.indexOf("二维码") >= 0 || text.indexOf("扫码") >= 0;
        }
        var candidates = [];
        var nodes = document.querySelectorAll("img, canvas, svg");
        for (var i = 0; i < nodes.length; i++) {
          var el = nodes[i];
          var r = el.getBoundingClientRect();
          if (r.width < 80 || r.height < 80 || r.width > 520 || r.height > 520) continue;
          var larger = Math.max(r.width, r.height);
          if (Math.abs(r.width - r.height) > larger * 0.14) continue;
          var cs = window.getComputedStyle(el);
          if (!cs || cs.display === "none" || cs.visibility === "hidden" || parseFloat(cs.opacity || "1") < 0.05) continue;
          if (r.bottom <= 0 || r.right <= 0 || r.top >= window.innerHeight || r.left >= window.innerWidth) continue;
          var img = el.tagName === "IMG" ? el : el.querySelector("img");
          if (img && (!img.complete || (img.naturalWidth > 0 && img.naturalWidth < 64))) continue;
          var hint = hintOf(el);
          var score = r.width;
          if (el.tagName === "CANVAS") score += 200;
          if (mentionsQR(hint)) score += 2000;
          candidates.push({ el: el, score: score });
        }
        candidates.sort(function (a, b) { return b.score - a.score; });
        function hasQRPattern(canvas) {
          try {
            var ctx = canvas.getContext("2d");
            if (!ctx) return true;
            var w = canvas.width;
            var h = canvas.height;
            if (!w || !h) return false;
            var stepX = Math.max(1, Math.floor(w / 36));
            var stepY = Math.max(1, Math.floor(h / 36));
            var dark = 0;
            var light = 0;
            var total = 0;
            for (var y = 0; y < h; y += stepY) {
              for (var x = 0; x < w; x += stepX) {
                var px = ctx.getImageData(x, y, 1, 1).data;
                if (px[3] < 20) continue;
                var lum = 0.299 * px[0] + 0.587 * px[1] + 0.114 * px[2];
                if (lum < 110) dark++;
                else if (lum > 200) light++;
                total++;
              }
            }
            if (total < 10) return false;
            return dark / total > 0.05 && light / total > 0.05;
          } catch (e) {
            return true;
          }
        }
        for (var j = 0; j < candidates.length; j++) {
          var el = candidates[j].el;
          var dataUrl = null;
          var src = null;
          try {
            if (el.tagName === "CANVAS") {
              if (!hasQRPattern(el)) continue;
              dataUrl = el.toDataURL("image/png");
            } else if (el.tagName === "IMG") {
              src = el.currentSrc || el.src || null;
              var w = el.naturalWidth || el.width || 0;
              var h = el.naturalHeight || el.height || 0;
              if (w > 0 && h > 0 && w <= 1400 && h <= 1400) {
                var c = document.createElement("canvas");
                c.width = w;
                c.height = h;
                var ctx = c.getContext("2d");
                ctx.drawImage(el, 0, 0, w, h);
                if (!hasQRPattern(c)) continue;
                try { dataUrl = c.toDataURL("image/png"); } catch (err) { dataUrl = null; }
              }
              if (!dataUrl && src && src.indexOf("data:image") === 0) dataUrl = src;
            } else {
              var xml = new XMLSerializer().serializeToString(el);
              if (xml && xml.length < 60000) {
                dataUrl = "data:image/svg+xml;base64," + btoa(unescape(encodeURIComponent(xml)));
              }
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

    private static let openLoginScript = """
    (function () {
      try {
        var nodes = document.querySelectorAll('button, a, [role="button"], div, span');
        var best = null;
        var bestArea = 1e12;
        for (var i = 0; i < nodes.length; i++) {
          var el = nodes[i];
          var text = (el.innerText || el.textContent || "").replace(/\\s+/g, "").trim();
          if (!text || text.length > 12) continue;
          if (!/^(登录|登录\\/注册|立即登录|扫码登录|登入)$/.test(text)) continue;
          if (text.indexOf("退出") >= 0) continue;
          var r = el.getBoundingClientRect();
          if (r.width <= 0 || r.height <= 0 || r.bottom <= 0 || r.right <= 0 || r.top >= window.innerHeight || r.left >= window.innerWidth) continue;
          var cs = window.getComputedStyle(el);
          if (!cs || cs.display === "none" || cs.visibility === "hidden") continue;
          var area = r.width * r.height;
          if (area < bestArea) { best = el; bestArea = area; }
        }
        if (best) {
          try { best.click(); } catch (e) {}
          return "clicked";
        }
        return "";
      } catch (e) {
        return "";
      }
    })();
    """

    private static let refreshExpiredScript = """
    (function () {
      try {
        var body = (document.body && document.body.innerText) || "";
        if (!/二维码.*(过期|失效)|二维码已失效|二维码已过期/.test(body)) return "";
        var nodes = document.querySelectorAll('button, a, [role="button"], div, span');
        var best = null;
        var bestArea = 1e12;
        for (var i = 0; i < nodes.length; i++) {
          var el = nodes[i];
          var text = (el.innerText || el.textContent || "").replace(/\\s+/g, "").trim();
          if (!/^(刷新|点击刷新|重新获取|刷新二维码)$/.test(text)) continue;
          var r = el.getBoundingClientRect();
          if (r.width <= 0 || r.height <= 0) continue;
          var cs = window.getComputedStyle(el);
          if (!cs || cs.display === "none" || cs.visibility === "hidden") continue;
          var area = r.width * r.height;
          if (area < bestArea) { best = el; bestArea = area; }
        }
        if (best) {
          try { best.click(); } catch (e) {}
          return "clicked";
        }
        return "expired";
      } catch (e) {
        return "";
      }
    })();
    """

    private static let creatorLinksScript = """
    (function () {
      try {
        var out = [];
        var seen = {};
        var anchors = document.querySelectorAll("a[href]");
        for (var i = 0; i < anchors.length; i++) {
          var a = anchors[i];
          var text = ((a.innerText || a.textContent || "") + " " + (a.getAttribute("title") || "") + " " + (a.getAttribute("aria-label") || "")).replace(/\\s+/g, " ").trim();
          if (!text || text.length > 80) continue;
          if (!/(创作|模板|收益|数据|结算|作者|工作台|首页)/.test(text)) continue;
          if (/(退出|登录|注册|下载|协议|隐私|帮助|客服|课程|学习|邀请|活动|规则)/.test(text)) continue;
          var href = "";
          try { href = new URL(a.href, location.href).href; } catch (e) { continue; }
          if (!/^https?:/.test(href)) continue;
          var key = href.split("#")[0];
          if (seen[key]) continue;
          seen[key] = true;
          out.push({ href: key, text: text });
          if (out.length >= 20) break;
        }
        return JSON.stringify(out);
      } catch (e) {
        return "[]";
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

    /// 没找到二维码时，尝试点击官方页面上的“登录”按钮，打开登录弹窗。
    func tryOpenLoginDialog() async -> Bool {
        guard let webView, isHTTPS(webView) else { return false }
        do {
            let value = try await webView.evaluateJavaScript(Self.openLoginScript)
            return (value as? String) == "clicked"
        } catch {
            return false
        }
    }

    /// 页面提示二维码过期时，点击官方页面自己的刷新按钮。
    func tryRefreshExpiredQR() async -> Bool {
        guard let webView, isHTTPS(webView) else { return false }
        do {
            let value = try await webView.evaluateJavaScript(Self.refreshExpiredScript)
            let result = value as? String ?? ""
            return result == "clicked" || result == "expired"
        } catch {
            return false
        }
    }

    /// 从已登录的官方页面中查找可能的数据页面链接（创作中心 / 模板 / 收益等），用于自动定位数据页。
    func readCreatorLinks() async -> [(url: URL, text: String)] {
        guard let webView, isHTTPS(webView) else { return [] }
        do {
            let value = try await webView.evaluateJavaScript(Self.creatorLinksScript)
            guard let raw = value as? String, !raw.isEmpty,
                  let data = raw.data(using: .utf8),
                  let list = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return []
            }
            var result: [(URL, String)] = []
            for item in list {
                guard let href = item["href"] as? String,
                      let url = URL(string: href),
                      OfficialSite.isAllowedHost(url.host) else { continue }
                let text = item["text"] as? String ?? ""
                result.append((url, text))
            }
            return result
        } catch {
            return []
        }
    }

    private func isHTTPS(_ webView: WKWebView) -> Bool {
        switch webView.url?.scheme?.lowercased() {
        case "http", "https": return true
        default: return false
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
