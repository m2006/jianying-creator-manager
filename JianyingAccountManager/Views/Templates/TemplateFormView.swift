import SwiftUI
import SwiftData

struct TemplateFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.nickname) private var accounts: [Account]

    var template: TemplateItem?

    @State private var name = ""
    @State private var accountID: UUID?
    @State private var note = ""

    private var usableAccounts: [Account] {
        accounts.filter { $0.status != .archived }
    }

    private var isEditing: Bool { template != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("模板信息") {
                    TextField("模板名称", text: $name)
                    Picker("所属账号", selection: $accountID) {
                        Text("请选择").tag(UUID?.none)
                        ForEach(usableAccounts, id: \.uuid) { account in
                            Text(account.nickname).tag(Optional(account.uuid))
                        }
                    }
                }
                Section("备注") {
                    TextField("备注（可选）", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                }
                Section {
                    Text("在录入收益或流量时可以选择对应模板，模板页会自动汇总每个模板的表现。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(isEditing ? "编辑模板" : "添加模板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || accountID == nil)
                }
            }
            .onAppear {
                if let template {
                    name = template.name
                    note = template.note
                    accountID = template.account?.uuid
                } else if accountID == nil {
                    accountID = usableAccounts.first(where: { $0.status == .active })?.uuid
                        ?? usableAccounts.first?.uuid
                }
            }
        }
    }

    private func save() {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              let accountID,
              let account = accounts.first(where: { $0.uuid == accountID }) else { return }
        if let template {
            template.name = cleaned
            template.note = note
            template.account = account
            template.updatedAt = Date()
        } else {
            modelContext.insert(TemplateItem(name: cleaned, note: note, account: account))
        }
        try? modelContext.save()
        dismiss()
    }
}
