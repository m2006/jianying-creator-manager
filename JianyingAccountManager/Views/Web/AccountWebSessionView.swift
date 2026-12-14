import SwiftUI
import SwiftData
import WebKit

/// 多账号官方网页会话：切换账号即切换独立持久化登录态。
/// 页面为剪映官方站，由用户自行登录。页面加载完成后，自动读取这一页已经显示出来的可见文字，
/// 把识别到的收益和流量记到当前账号的本地图表。不调用接口、不读取 Cookie，也不保存平台密码。
struct AccountWebSessionView: View {
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @State private var selectedAccountID: UUID?
    @State private var pageTitle: String?
    @State private var currentURL: URL?
    @State private var isLoading = false
    @State private var reloadToken = 0
    @State private var sessionURL: URL = OfficialSite.loginURL
    @State private var confirmClear = false
    @State private var bannerVisible = true
    @State private var desktopMode = true
    @State private var pageZoom: CGFloat = 1.35
    @State private var reader = VisibleTextReader()
    @State private var captureStatus: CaptureStatus = .idle
    @State private var captureTask: Task<Void, Never>?
    @State private var lastCaptureRequest = Date.distantPast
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
                    if bannerVisible {
                        noticeBanner
                    }

                    accountSwitcher
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                    if let account = selectedAccount {
                        OfficialWebView(
                            storeIdentifier: account.uuid,
                            startURL: sessionURL,
                            usesDesktopUserAgent: desktopMode,
                            pageZoom: pageZoom,
                            onTitleChange: { pageTitle = $0 },
                            onURLChange: { url in
                                let changed = url != currentURL
                                currentURL = url
                                // 网页内跳转（不一定触发整页加载完成）也重新识别
                                if changed, url != nil { scheduleAutoCapture() }
                            },
                            onLoadingChange: { isLoading = $0 },
                            onPageLoaded: { scheduleAutoCapture() },
                            reader: reader
                        )
                        .id("\(account.uuid.uuidString)-\(reloadToken)-\(sessionURL.absoluteString)-\(desktopMode)")
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                        }
                        .padding(.horizontal, 12)

                        captureBar
                            .padding(.horizontal, 12)
                            .padding(.bottom, 10)
                    } else {
                        EmptyStateView(
                            title: "先添加账号",
                            systemImage: "person.crop.circle.badge.plus",
                            message: "添加本地账号后，即可在此打开剪映官方网页，并按账号分别保持登录态。"
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .navigationTitle("官方登录")
            .navigationBarTitleDisplayMode(.inline)
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if isLoading {
                        ProgressView()
                    }
                    Menu {
                        Button {
                            sessionURL = OfficialSite.loginURL
                            reloadToken += 1
                        } label: {
                            Label("打开官方登录页", systemImage: "person.badge.key")
                        }
                        .disabled(selectedAccount == nil)

                        Button {
                            sessionURL = OfficialSite.homeURL
                            reloadToken += 1
                        } label: {
                            Label("打开官方首页", systemImage: "house")
                        }
                        .disabled(selectedAccount == nil)

                        Button {
                            reloadToken += 1
                        } label: {
                            Label(desktopMode ? "刷新登录二维码" : "重新加载", systemImage: "arrow.clockwise")
                        }
                        .disabled(selectedAccount == nil)

                        Button {
                            desktopMode.toggle()
                            reloadToken += 1
                        } label: {
                            Label(
                                desktopMode ? "切换为手机版页面" : "切换为桌面版（显示二维码）",
                                systemImage: desktopMode ? "iphone" : "qrcode"
                            )
                        }
                        .disabled(selectedAccount == nil)

                        Divider()

                        Button {
                            pageZoom = min(2.4, pageZoom + 0.2)
                        } label: {
                            Label("放大页面", systemImage: "plus.magnifyingglass")
                        }
                        .disabled(selectedAccount == nil || pageZoom >= 2.4)

                        Button {
                            pageZoom = max(1.0, pageZoom - 0.2)
                        } label: {
                            Label("缩小页面", systemImage: "minus.magnifyingglass")
                        }
                        .disabled(selectedAccount == nil || pageZoom <= 1.0)

                        Button {
                            pageZoom = desktopMode ? 1.35 : 1.0
                        } label: {
                            Label("重置页面缩放", systemImage: "1.magnifyingglass")
                        }
                        .disabled(selectedAccount == nil)

                        Divider()

                        Button(role: .destructive) {
                            confirmClear = true
                        } label: {
                            Label("清除该账号网页登录态", systemImage: "trash")
                        }
                        .disabled(selectedAccount == nil)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog(
                "清除「\(selectedAccount?.nickname ?? "")」的网页登录态？",
                isPresented: $confirmClear,
                titleVisibility: .visible
            ) {
                Button("清除 Cookie 与网站数据", role: .destructive) {
                    Task { await clearSelectedStore() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只会清除该账号独立网页存储中的登录状态，不影响本地收益/流量记录。需重新在官方页登录。")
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
                captureTask?.cancel()
            }
        }
    }

    private var noticeBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.cyan)
            VStack(alignment: .leading, spacing: 4) {
                Text(desktopMode ? "正在打开\(OfficialSite.displayName)（桌面版扫码）" : "正在打开\(OfficialSite.displayName)")
                    .font(.subheadline.weight(.semibold))
                Text(desktopMode
                     ? "桌面版官方登录页会显示二维码。请用另一台手机上的剪映 / 抖音 App 扫码确认；二维码太小可在右上角菜单放大页面。登录后页面显示的收益和流量会自动记到当前账号的本地图表。"
                     : "请在官方页面自行登录。页面加载完成后，会自动识别这一页已经显示出来的收益和流量，记到当前账号的本地图表。每个本地账号使用独立网页存储，可同时保持多个登录态。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let currentURL {
                    Text(currentURL.host ?? currentURL.absoluteString)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button {
                withAnimation { bannerVisible = false }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(6)
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 16)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var accountSwitcher: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.2.crop.square.stack.fill")
                .foregroundStyle(.cyan)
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
                        captureTask?.cancel()
                        captureStatus = .idle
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

    // MARK: - 识别状态

    private enum CaptureStatus: Equatable {
        case idle
        case scanning
        case saved(String)
        case none
        case noAccount
        case failed

        var text: String {
            switch self {
            case .idle: return "页面加载完成后，会自动识别本页显示的收益和流量"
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
                scheduleAutoCapture(delays: [0, 1_500], force: true)
            } label: {
                Label("重新识别本页", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
            }
            .liquidGlassButton()
            .disabled(selectedAccount == nil)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlassSurface(cornerRadius: 16)
    }

    /// 页面加载完成后自动识别。网页内容可能是动态渲染的，所以分几次读取可见文字，晚出现的数字也能记下。
    /// 只在读到数字时写入；几次都没读到，才提示「这一页没有看到收益或流量数字」。
    private func scheduleAutoCapture(
        delays: [Int] = [800, 2_500, 5_000],
        force: Bool = false
    ) {
        // 加载完成和地址变化常常接连触发，1 秒内的重复请求合并成一次
        let requestedAt = Date()
        if !force, requestedAt.timeIntervalSince(lastCaptureRequest) < 1.0, captureStatus == .scanning {
            return
        }
        lastCaptureRequest = requestedAt
        captureTask?.cancel()
        guard let account = selectedAccount else {
            captureStatus = .noAccount
            return
        }
        let accountID = account.uuid
        captureStatus = .scanning
        captureTask = Task { @MainActor in
            var savedItems: [String] = []
            var saveFailed = false
            for delay in delays {
                if delay > 0 {
                    try? await Task.sleep(for: .milliseconds(delay))
                }
                if Task.isCancelled { return }
                guard selectedAccount?.uuid == accountID else { return }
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
                }
            }
            if Task.isCancelled { return }
            if savedItems.isEmpty {
                captureStatus = saveFailed ? .failed : .none
            }
        }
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
        await OfficialWebDataStore.clearAllData(for: id)
        reloadToken += 1
    }
}
