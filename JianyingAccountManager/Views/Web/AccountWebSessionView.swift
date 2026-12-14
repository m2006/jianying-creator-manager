import SwiftUI
import SwiftData
import WebKit
import UIKit

/// 多账号官方会话 + 原生扫码登录界面。
/// 前台只显示原生 SwiftUI 二维码；后台用不可见的 WKWebView 打开剪映官方登录页，
/// 从官方页面提取二维码图片并维持该账号独立的登录态。不调用非官方接口、不读取 Cookie。
struct AccountWebSessionView: View {
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @State private var selectedAccountID: UUID?
    @State private var pageTitle: String?
    @State private var currentURL: URL?
    @State private var isLoading = false
    @State private var reloadToken = 0
    @State private var sessionURL: URL = OfficialSite.loginURL
    @State private var confirmClear = false
    @State private var reader = VisibleTextReader()
    @State private var qrImage: UIImage?
    @State private var qrStatus: QRStatus = .loading
    @State private var captureStatus: CaptureStatus = .idle
    @State private var workTask: Task<Void, Never>?
    @State private var lastRequest = Date.distantPast
    @State private var attemptedDataPages: Set<String> = []
    @State private var lastDiscoveryAt = Date.distantPast
    @AppStorage("officialDataPageURL") private var savedDataPageURL = ""
    @Environment(\.modelContext) private var modelContext

    var initialAccountID: UUID? = nil
    var startAtLogin: Bool = true

    private var usableAccounts: [Account] {
        accounts.filter { $0.status != .archived }
    }

    private var selectedAccount: Account? {
        usableAccounts.first { $0.uuid == selectedAccountID }
            ?? usableAccounts.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()

                VStack(spacing: 0) {
                    accountSwitcher
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                    if let account = selectedAccount {
                        Spacer(minLength: 8)
                        qrLoginCard(account: account)
                        Spacer(minLength: 8)
                        captureBar
                            .padding(.horizontal, 12)
                            .padding(.bottom, 10)
                    } else {
                        EmptyStateView(
                            title: "先添加账号",
                            systemImage: "person.crop.circle.badge.plus",
                            message: "添加本地账号后，即可在这里用剪映 / 抖音 App 扫码登录，并按账号分别保持登录态。"
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .background { hiddenOfficialSession }
            .navigationTitle("扫码登录")
            .navigationBarTitleDisplayMode(.inline)
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if isLoading {
                        ProgressView()
                    }
                    Menu {
                        Button {
                            refreshLogin()
                        } label: {
                            Label("刷新登录二维码", systemImage: "arrow.clockwise")
                        }
                        .disabled(selectedAccount == nil)

                        Button {
                            sessionURL = OfficialSite.homeURL
                            qrImage = nil
                            qrStatus = .loading
                            captureStatus = .idle
                            attemptedDataPages.removeAll()
                            reloadToken += 1
                        } label: {
                            Label("打开官方首页", systemImage: "house")
                        }
                        .disabled(selectedAccount == nil)

                        Divider()

                        Button(role: .destructive) {
                            confirmClear = true
                        } label: {
                            Label("清除该账号登录态", systemImage: "trash")
                        }
                        .disabled(selectedAccount == nil)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog(
                "清除「\(selectedAccount?.nickname ?? "")」的登录态？",
                isPresented: $confirmClear,
                titleVisibility: .visible
            ) {
                Button("清除 Cookie 与网站数据", role: .destructive) {
                    Task { await clearSelectedStore() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只会清除该账号独立网页存储中的登录状态，不影响本地收益/流量记录。需重新扫码登录。")
            }
            .onAppear {
                sessionURL = startAtLogin ? OfficialSite.loginURL : OfficialSite.homeURL
                if selectedAccountID == nil {
                    selectedAccountID = initialAccountID
                        ?? usableAccounts.first(where: { $0.status == .active })?.uuid
                        ?? usableAccounts.first?.uuid
                }
            }
            .onDisappear {
                workTask?.cancel()
            }
            .task(id: pollingKey) {
                await pollLoginQR()
            }
        }
    }

    private var pollingKey: String {
        "\(selectedAccount?.uuid.uuidString ?? "none")-\(reloadToken)-\(sessionURL.absoluteString)"
    }

    // MARK: - 后台不可见官方会话

    @ViewBuilder
    private var hiddenOfficialSession: some View {
        if let account = selectedAccount {
            GeometryReader { proxy in
                OfficialWebView(
                    storeIdentifier: account.uuid,
                    startURL: sessionURL,
                    usesDesktopUserAgent: true,
                    pageZoom: 1.35,
                    onTitleChange: { pageTitle = $0 },
                    onURLChange: { url in
                        let changed = url != currentURL
                        currentURL = url
                        if changed, url != nil { refreshLoginPage() }
                    },
                    onLoadingChange: { isLoading = $0 },
                    onPageLoaded: { refreshLoginPage() },
                    reader: reader
                )
                .id("\(account.uuid.uuidString)-\(reloadToken)-\(sessionURL.absoluteString)")
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .opacity(0.001)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: - 原生二维码登录卡片

    private func qrLoginCard(account: Account) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "qrcode")
                        .foregroundStyle(Color.accentColor)
                    Text("扫码登录")
                        .font(.title3.weight(.semibold))
                    Text("· \(account.nickname)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text("请用另一台手机上的剪映 / 抖音 App 扫描下方二维码")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white)
                    .frame(width: 276, height: 276)

                if let qrImage {
                    Image(uiImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 240, height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else if qrStatus == .loading {
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(.accentColor)
                        Text("正在获取官方登录二维码…")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Color.black.opacity(0.65))
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: qrStatus.icon)
                            .font(.system(size: 36))
                            .foregroundStyle(Color.black.opacity(0.35))
                        Text(qrStatus.text)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Color.black.opacity(0.65))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
            }

            if qrImage != nil {
                Text("二维码来自剪映官方登录页；过期或扫码失败时请点刷新")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                Button {
                    refreshLogin()
                } label: {
                    Label("刷新二维码", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                }
                .liquidGlassButton()
                .disabled(selectedAccount == nil)

                if qrImage == nil, qrStatus != .loading {
                    Button {
                        refreshLoginPage(delays: [0, 1_500, 3_500], force: true)
                    } label: {
                        Label("重新获取", systemImage: "qrcode.viewfinder")
                            .font(.subheadline.weight(.semibold))
                    }
                    .liquidGlassButton()
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 20)
        .padding(.horizontal, 16)
    }

    private var accountSwitcher: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.2.fill")
                .foregroundStyle(Color.accentColor)
            if usableAccounts.isEmpty {
                Text("无可用账号")
                    .foregroundStyle(.secondary)
            } else {
                Picker("切换账号", selection: Binding(
                    get: { selectedAccountID ?? usableAccounts.first?.uuid },
                    set: { newValue in
                        selectedAccountID = newValue
                        pageTitle = nil
                        currentURL = nil
                        workTask?.cancel()
                        qrImage = nil
                        qrStatus = .loading
                        captureStatus = .idle
                        attemptedDataPages.removeAll()
                        reloadToken += 1
                    }
                )) {
                    ForEach(usableAccounts, id: \.uuid) { account in
                        Text(account.nickname).tag(Optional(account.uuid))
                    }
                }
                .pickerStyle(.menu)
            }
            Spacer(minLength: 0)
            if let title = pageTitle, !title.isEmpty {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCapsule()
    }

    // MARK: - 状态

    private enum QRStatus: Equatable {
        case loading
        case ready
        case loggedIn
        case noQRCode

        var text: String {
            switch self {
            case .loading: return "正在获取官方登录二维码…"
            case .ready: return "等待扫码"
            case .loggedIn: return "已登录"
            case .noQRCode: return "没有看到登录二维码，请点下方按钮重试"
            }
        }

        var icon: String {
            switch self {
            case .loading: return "hourglass"
            case .ready: return "qrcode"
            case .loggedIn: return "checkmark.circle.fill"
            case .noQRCode: return "qrcode.viewfinder"
            }
        }

        var tint: Color {
            switch self {
            case .loggedIn: return .green
            default: return .secondary
            }
        }
    }

    private enum CaptureStatus: Equatable {
        case idle
        case scanning
        case saved(String)
        case none
        case noAccount
        case failed

        var text: String {
            switch self {
            case .idle: return "扫码登录后，会自动识别官方页面上的收益和流量"
            case .scanning: return "正在识别"
            case let .saved(items): return "已记下：\(items)"
            case .none: return "这一页没有看到收益或流量数字"
            case .noAccount: return "先添加账号，识别到的数字才能记到账号下"
            case .failed: return "识别结果保存失败，请稍后再试"
            }
        }

        var icon: String {
            switch self {
            case .idle: return "text.magnifyingglass"
            case .scanning: return "hourglass"
            case .saved: return "checkmark.circle.fill"
            case .none, .noAccount: return "minus.circle"
            case .failed: return "exclamationmark.triangle.fill"
            }
        }

        var isSaved: Bool {
            if case .saved = self { return true }
            return false
        }

        var tint: Color {
            switch self {
            case .saved: return .green
            case .failed: return .orange
            default: return .secondary
            }
        }
    }

    private var captureBar: some View {
        HStack(spacing: 10) {
            if captureStatus == .scanning {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: captureStatus.icon)
                    .foregroundStyle(captureStatus.tint)
            }
            Text(captureStatus.text)
                .font(.caption)
                .foregroundStyle(captureStatus.isSaved ? Color.primary : Color.secondary)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                refreshLoginPage(delays: [0, 1_500], force: true)
            } label: {
                Label("重新识别", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()
            .disabled(selectedAccount == nil)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlassSurface(cornerRadius: 16)
    }

    // MARK: - 刷新与识别

    private func refreshLogin() {
        workTask?.cancel()
        qrImage = nil
        qrStatus = .loading
        captureStatus = .idle
        attemptedDataPages.removeAll()
        sessionURL = OfficialSite.loginURL
        reloadToken += 1
    }

    /// 页面加载或跳转后：提取官方二维码，并尝试识别页面上的收益/流量。
    /// 动态页面可能晚一点才出现二维码，所以分几次读取。
    private func refreshLoginPage(
        delays: [Int] = [700, 2_200, 5_000],
        force: Bool = false
    ) {
        let requestedAt = Date()
        if !force, requestedAt.timeIntervalSince(lastRequest) < 1.0 {
            return
        }
        lastRequest = requestedAt
        workTask?.cancel()

        guard let account = selectedAccount else {
            captureStatus = .noAccount
            return
        }
        let accountID = account.uuid
        if qrImage == nil, qrStatus != .ready {
            qrStatus = .loading
        }
        if case .saved = captureStatus {
            // 保留上一次成功提示，等本轮有更新再覆盖
        } else {
            captureStatus = .scanning
        }

        workTask = Task { @MainActor in
            var savedItems: [String] = []
            var saveFailed = false
            var foundQR = false

            for delay in delays {
                if delay > 0 {
                    try? await Task.sleep(for: .milliseconds(delay))
                }
                if Task.isCancelled { return }
                guard selectedAccount?.uuid == accountID else { return }

                if let payload = await reader.readQRCode(),
                   let imageData = await Self.decodeQRCodeData(payload),
                   let image = UIImage(data: imageData) {
                    if Task.isCancelled { return }
                    guard selectedAccount?.uuid == accountID else { return }
                    foundQR = true
                    qrImage = image
                    qrStatus = .ready
                }

                guard let text = await reader.readVisibleText() else { continue }
                if Task.isCancelled { return }
                guard selectedAccount?.uuid == accountID, let current = selectedAccount else { return }

                let parsed = VisiblePageMetricParser.parse(text)
                guard !parsed.isEmpty else { continue }

                let outcome = PageMetricRecorder.record(parsed, for: current, context: modelContext)
                if outcome.saveFailed {
                    saveFailed = true
                    continue
                }
                savedItems = Self.mergeDescriptions(savedItems, fresh: outcome.savedDescriptions)
                if !savedItems.isEmpty {
                    captureStatus = .saved(savedItems.joined(separator: "、"))
                    qrStatus = .loggedIn
                    if let url = currentURL,
                       OfficialSite.isAllowedHost(url.host),
                       !url.absoluteString.lowercased().contains("login") {
                        savedDataPageURL = url.absoluteString
                    }
                }
            }

            if Task.isCancelled { return }

            if savedItems.isEmpty {
                if saveFailed {
                    captureStatus = .failed
                } else if foundQR {
                    qrStatus = .ready
                    captureStatus = .idle
                } else if qrStatus != .loggedIn && qrImage == nil {
                    qrStatus = .noQRCode
                    captureStatus = .idle
                } else {
                    captureStatus = .idle
                }
            } else if !foundQR {
                qrStatus = .loggedIn
            }
        }
    }

    private static func decodeQRCodeData(_ payload: VisibleTextReader.QRCodePayload) async -> Data? {
        if let dataURL = payload.dataURL {
            if let marker = dataURL.range(of: "base64,"),
               let data = Data(base64Encoded: String(dataURL[marker.upperBound...])) {
                return data
            }
            if dataURL.hasPrefix("data:image/"), let url = URL(string: dataURL),
               let (data, _) = try? await URLSession.shared.data(from: url) {
                return data
            }
        }
        if let source = payload.sourceURL {
            if source.hasPrefix("data:image/"), let url = URL(string: source),
               let (data, _) = try? await URLSession.shared.data(from: url) {
                return data
            }
            if let url = URL(string: source), url.scheme?.hasPrefix("http") == true,
               let (data, _) = try? await URLSession.shared.data(from: url) {
                return data
            }
        }
        return nil
    }

    @MainActor
    private func pollLoginQR() async {
        guard let accountID = selectedAccount?.uuid else { return }
        try? await Task.sleep(for: .milliseconds(900))
        var lastImageData: Data?
        var openTries = 0
        var lastOpenTry = Date.distantPast
        var lastRefreshTry = Date.distantPast

        while !Task.isCancelled {
            guard selectedAccount?.uuid == accountID else { return }

            if qrStatus != .loggedIn {
                if let payload = await reader.readQRCode(),
                   let data = await Self.decodeQRCodeData(payload),
                   let image = UIImage(data: data) {
                    if Task.isCancelled { return }
                    guard selectedAccount?.uuid == accountID else { return }
                    if lastImageData != data {
                        lastImageData = data
                        qrImage = image
                        qrStatus = .ready
                    } else if qrStatus == .loading || qrStatus == .noQRCode {
                        qrImage = image
                        qrStatus = .ready
                    }
                } else {
                    if qrImage == nil, qrStatus != .loggedIn {
                        qrStatus = isLoading ? .loading : .noQRCode
                    }
                    if Date().timeIntervalSince(lastRefreshTry) > 2.5 {
                        lastRefreshTry = Date()
                        if await reader.tryRefreshExpiredQR() {
                            qrImage = nil
                            lastImageData = nil
                            qrStatus = .loading
                        }
                    }
                    if openTries < 4, Date().timeIntervalSince(lastOpenTry) > 2.5 {
                        lastOpenTry = Date()
                        if await reader.tryOpenLoginDialog() {
                            openTries += 1
                            qrStatus = .loading
                        }
                    }
                    if lastImageData != nil, let url = currentURL,
                       !url.absoluteString.lowercased().contains("login") {
                        qrImage = nil
                        lastImageData = nil
                        qrStatus = .loggedIn
                    }
                }
            }

            if qrStatus == .loggedIn, Date().timeIntervalSince(lastDiscoveryAt) > 4 {
                lastDiscoveryAt = Date()
                await restoreOrDiscoverDataPage(accountID: accountID)
            }

            try? await Task.sleep(for: .milliseconds(1_600))
        }
    }

    @MainActor
    private func restoreOrDiscoverDataPage(accountID: UUID) async {
        guard selectedAccount?.uuid == accountID else { return }

        if !savedDataPageURL.isEmpty,
           let saved = URL(string: savedDataPageURL),
           OfficialSite.isAllowedHost(saved.host) {
            if saved == currentURL { return }
            if attemptedDataPages.insert(saved.absoluteString).inserted {
                sessionURL = saved
                reloadToken += 1
                return
            }
        }

        let links = await reader.readCreatorLinks()
        guard selectedAccount?.uuid == accountID else { return }
        let current = currentURL?.absoluteString.split(separator: "?").first.map(String.init) ?? ""
        let candidates = links
            .filter { link in
                let absolute = link.url.absoluteString
                let lower = absolute.lowercased()
                if absolute == current || attemptedDataPages.contains(absolute) { return false }
                if lower.contains("login") || lower.contains("logout") || lower.contains("download") { return false }
                return absolute.hasPrefix("http")
            }
            .sorted { lhs, rhs in
                Self.dataLinkScore(lhs) > Self.dataLinkScore(rhs)
            }
        guard let next = candidates.first(where: { Self.dataLinkScore($0) > 0 }) else { return }
        attemptedDataPages.insert(next.url.absoluteString)
        sessionURL = next.url
        reloadToken += 1
    }

    private static func dataLinkScore(_ link: (url: URL, text: String)) -> Int {
        let text = link.text
        let href = link.url.absoluteString.lowercased()
        var score = 0
        if text.contains("收益") { score += 6 }
        if text.contains("数据") { score += 5 }
        if text.contains("创作中心") || text.contains("创作服务") || text.contains("创作平台") { score += 4 }
        if text.contains("模板") { score += 3 }
        if text.contains("结算") || text.contains("提现") { score += 2 }
        if href.contains("creator") || href.contains("income") || href.contains("revenue") || href.contains("template") { score += 2 }
        return score
    }

    /// 同一标签只保留最新一次的描述，例如「播放量 1.2万」被「播放量 1.3万」替换。
    private static func mergeDescriptions(_ existing: [String], fresh: [String]) -> [String] {
        func label(of item: String) -> String {
            item.split(separator: " ").first.map(String.init) ?? item
        }
        var result = existing
        for item in fresh {
            if let idx = result.firstIndex(where: { label(of: $0) == label(of: item) }) {
                result[idx] = item
            } else {
                result.append(item)
            }
        }
        return result
    }

    @MainActor
    private func clearSelectedStore() async {
        guard let id = selectedAccount?.uuid else { return }
        workTask?.cancel()
        await OfficialWebDataStore.clearAllData(for: id)
        qrImage = nil
        qrStatus = .loading
        captureStatus = .idle
        attemptedDataPages.removeAll()
        savedDataPageURL = ""
        reloadToken += 1
    }
}
