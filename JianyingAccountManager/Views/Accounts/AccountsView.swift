import SwiftUI
import SwiftData

struct AccountsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @Query(sort: \RevenueRecord.date, order: .reverse) private var revenues: [RevenueRecord]
    @Query(sort: \TrafficRecord.date, order: .reverse) private var traffics: [TrafficRecord]

    @State private var showingForm = false
    @State private var editingAccount: Account?
    @State private var showArchived = false
    @State private var loginAccountID: UUID?
    @State private var showingLogin = false

    private var visible: [Account] {
        accounts.filter { showArchived || $0.status != .archived }
    }

    private var grouped: [(String, [Account])] {
        Dictionary(grouping: visible, by: \.groupName)
            .map { ($0.key, $0.value.sorted { $0.nickname < $1.nickname }) }
            .sorted { $0.0 < $1.0 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                if visible.isEmpty {
                    EmptyStateView(
                        title: "暂无账号",
                        systemImage: "person.2",
                        message: "添加剪映模板创作者账号后，可分别扫码登录并记录收益与流量。",
                        actionTitle: "添加账号",
                        action: { showingForm = true }
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            ForEach(grouped, id: \.0) { group, items in
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(group)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.leading, 4)

                                    ForEach(items, id: \.uuid) { account in
                                        NavigationLink {
                                            AccountDetailView(account: account)
                                        } label: {
                                            accountCard(account)
                                        }
                                        .buttonStyle(.plain)
                                        .contextMenu {
                                            Button {
                                                loginAccountID = account.uuid
                                                showingLogin = true
                                            } label: {
                                                Label("扫码登录", systemImage: "qrcode")
                                            }
                                            Button {
                                                editingAccount = account
                                            } label: {
                                                Label("编辑", systemImage: "pencil")
                                            }
                                            if account.status != .archived {
                                                Button(role: .destructive) {
                                                    account.status = .archived
                                                    account.updatedAt = Date()
                                                    try? modelContext.save()
                                                } label: {
                                                    Label("归档", systemImage: "archivebox")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle("账号")
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showArchived.toggle()
                    } label: {
                        Image(systemName: showArchived ? "archivebox.fill" : "archivebox")
                    }
                    .accessibilityLabel("显示已归档")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        loginAccountID = nil
                        showingLogin = true
                    } label: {
                        Image(systemName: "qrcode")
                    }
                    .accessibilityLabel("扫码登录")
                    Button {
                        showingForm = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingForm) {
                AccountFormView()
            }
            .sheet(item: $editingAccount) { account in
                AccountFormView(account: account)
            }
            .sheet(isPresented: $showingLogin) {
                AccountWebSessionView(initialAccountID: loginAccountID, startAtLogin: true)
            }
        }
    }

    private func accountCard(_ account: Account) -> some View {
        let revenue = revenues.filter { $0.account?.uuid == account.uuid }.reduce(0) { $0 + $1.amount }
        let plays = traffics.filter { $0.account?.uuid == account.uuid }.reduce(0) { $0 + $1.plays }
        let templateCount = account.templates.count

        return HStack(spacing: 12) {
            Text(String(account.nickname.prefix(1)))
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.accentColor)
                        .opacity(account.status == .archived ? 0.4 : 1)
                )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(account.nickname)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if account.isSample { SampleBadge() }
                }
                HStack(spacing: 8) {
                    Text(account.status.label)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(statusColor(account.status))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(statusColor(account.status).opacity(0.12), in: Capsule())
                    Text("\(templateCount) 个模板")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(Formatters.money(revenue))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.green)
                    .lineLimit(1)
                Text("播放 \(Formatters.count(plays))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .liquidGlassSurface(cornerRadius: 16)
    }

    private func statusColor(_ status: AccountStatus) -> Color {
        switch status {
        case .active: return .green
        case .paused: return .orange
        case .archived: return .secondary
        }
    }
}
