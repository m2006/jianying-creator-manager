import SwiftUI
import SwiftData

struct AccountsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @State private var showingForm = false
    @State private var editingAccount: Account?
    @State private var showArchived = false
    @State private var webSessionAccountID: UUID?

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
                Group {
                    if visible.isEmpty {
                        EmptyStateView(
                            title: "暂无账号",
                            systemImage: "person.2",
                            message: "添加剪映模板创作者账号后，可分别用剪映 / 抖音 App 扫码登录，并在本地记录收益与流量。不会保存平台密码。",
                            actionTitle: "添加账号",
                            action: { showingForm = true }
                        )
                    } else {
                        List {
                            Section {
                                Text("每个账号可使用独立的官方会话扫码登录；登录后，官方页面上的收益与流量会自动记到该账号的本地图表。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .listRowBackground(Color.clear)
                            }

                            ForEach(grouped, id: \.0) { group, items in
                                Section(group) {
                                    ForEach(items, id: \.uuid) { account in
                                        NavigationLink {
                                            AccountDetailView(account: account)
                                        } label: {
                                            accountRow(account)
                                        }
                                        .listRowBackground(
                                            GlassRowBackground(cornerRadius: 14)
                                                .padding(.vertical, 2)
                                        )
                                        .swipeActions(edge: .leading) {
                                            Button {
                                                webSessionAccountID = account.uuid
                                            } label: {
                                                Label("扫码登录", systemImage: "qrcode")
                                            }
                                            .tint(.cyan)
                                        }
                                        .swipeActions(edge: .trailing) {
                                            Button("编辑") { editingAccount = account }
                                                .tint(.blue)
                                            if account.status != .archived {
                                                Button("归档") {
                                                    account.status = .archived
                                                    account.updatedAt = Date()
                                                }
                                                .tint(.orange)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .scrollContentBackground(.hidden)
                        .listStyle(.insetGrouped)
                    }
                }
            }
            .navigationTitle("账号")
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Toggle(isOn: $showArchived) {
                        Image(systemName: showArchived ? "archivebox.fill" : "archivebox")
                    }
                    .toggleStyle(.button)
                    .accessibilityLabel("显示已归档")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingForm = true } label: {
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
            .sheet(item: Binding(
                get: {
                    webSessionAccountID.map { WebSessionSheet(id: $0) }
                },
                set: { webSessionAccountID = $0?.id }
            )) { item in
                AccountWebSessionView(initialAccountID: item.id, startAtLogin: true)
            }
        }
    }

    private func accountRow(_ account: Account) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(account.nickname)
                        .font(.body.weight(.medium))
                    if account.isSample { SampleBadge() }
                }
                Text(account.status.label)
                    .font(.caption)
                    .foregroundStyle(statusColor(account.status))
            }
            Spacer()
            Image(systemName: "globe")
                .font(.caption)
                .foregroundStyle(.cyan.opacity(0.8))
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func statusColor(_ status: AccountStatus) -> Color {
        switch status {
        case .active: return .green
        case .paused: return .orange
        case .archived: return .secondary
        }
    }
}

private struct WebSessionSheet: Identifiable {
    let id: UUID
}
