import SwiftUI
import SwiftData

struct AccountsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @State private var showingForm = false
    @State private var editingAccount: Account?
    @State private var showArchived = false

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
            Group {
                if visible.isEmpty {
                    EmptyStateView(
                        title: "暂无账号",
                        systemImage: "person.2",
                        message: "添加剪映模板创作者账号后，可在本地记录收益与流量。不会保存平台密码。",
                        actionTitle: "添加账号",
                        action: { showingForm = true }
                    )
                } else {
                    List {
                        ForEach(grouped, id: \.0) { group, items in
                            Section(group) {
                                ForEach(items) { account in
                                    NavigationLink {
                                        AccountDetailView(account: account)
                                    } label: {
                                        accountRow(account)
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
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("账号")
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
