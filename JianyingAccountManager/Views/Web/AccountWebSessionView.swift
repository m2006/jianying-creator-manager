import SwiftUI
import SwiftData
import WebKit

/// 多账号官方网页会话：切换账号即切换独立持久化登录态。
/// 页面为剪映官方站，由用户自行登录；本应用不抓取收益/流量，也不保存平台密码。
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
                            onTitleChange: { pageTitle = $0 },
                            onURLChange: { currentURL = $0 },
                            onLoadingChange: { isLoading = $0 }
                        )
                        .id("\(account.uuid.uuidString)-\(reloadToken)-\(sessionURL.absoluteString)")
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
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
                            Label("重新加载", systemImage: "arrow.clockwise")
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
        }
    }

    private var noticeBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.cyan)
            VStack(alignment: .leading, spacing: 4) {
                Text("正在打开\(OfficialSite.displayName)")
                    .font(.subheadline.weight(.semibold))
                Text("请在官方页面自行登录。此处不会自动同步收益或流量，数据仍需你在「收益 / 流量」里手动录入。每个本地账号使用独立网页存储，可同时保持多个登录态。")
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

    @MainActor
    private func clearSelectedStore() async {
        guard let id = selectedAccount?.uuid else { return }
        await OfficialWebDataStore.clearAllData(for: id)
        reloadToken += 1
    }
}
