import SwiftUI
import SwiftData

struct RevenueFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @Query(sort: \TemplateItem.name) private var templates: [TemplateItem]

    var record: RevenueRecord?

    @State private var accountID: UUID?
    @State private var templateID: UUID?
    @State private var amountText = ""
    @State private var type: RevenueType = .templateShare
    @State private var date = Date()
    @State private var note = ""

    private var usableAccounts: [Account] { accounts.filter { $0.status != .archived } }
    private var availableTemplates: [TemplateItem] {
        templates.filter { template in
            guard template.account?.uuid == accountID else { return false }
            return template.account?.status != .archived
        }
    }
    private var amount: Double? {
        Double(amountText.replacingOccurrences(of: ",", with: ""))
    }
    private var isEditing: Bool { record != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("归属") {
                    Picker("账号", selection: $accountID) {
                        Text("请选择").tag(UUID?.none)
                        ForEach(usableAccounts, id: \.uuid) { account in
                            Text(account.nickname).tag(Optional(account.uuid))
                        }
                    }
                    Picker("模板", selection: $templateID) {
                        Text("不关联模板").tag(UUID?.none)
                        ForEach(availableTemplates, id: \.uuid) { template in
                            Text(template.name).tag(Optional(template.uuid))
                        }
                    }
                }
                Section("收益") {
                    TextField("金额（元）", text: $amountText)
                        .keyboardType(.decimalPad)
                    Picker("类型", selection: $type) {
                        ForEach(RevenueType.allCases) { Text($0.label).tag($0) }
                    }
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }
                Section("备注") {
                    TextField("例如：某模板分成结算", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(isEditing ? "编辑收益" : "录入收益")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(accountID == nil || amount == nil || (amount ?? 0) <= 0)
                }
            }
            .onAppear {
                if let record {
                    accountID = record.account?.uuid
                    templateID = record.template?.uuid
                    amountText = String(format: "%.2f", record.amount)
                    type = record.type
                    date = record.date
                    note = record.note
                } else if accountID == nil {
                    accountID = usableAccounts.first(where: { $0.status == .active })?.uuid
                        ?? usableAccounts.first?.uuid
                }
            }
            .onChange(of: accountID) { _, _ in
                if let templateID, !availableTemplates.contains(where: { $0.uuid == templateID }) {
                    self.templateID = nil
                }
            }
        }
    }

    private func save() {
        guard let accountID, let amount, amount > 0,
              let account = accounts.first(where: { $0.uuid == accountID }) else { return }
        let template = availableTemplates.first(where: { $0.uuid == templateID })
        if let record {
            record.account = account
            record.template = template
            record.amount = amount
            record.type = type
            record.date = date
            record.note = note
        } else {
            modelContext.insert(RevenueRecord(
                amount: amount,
                type: type,
                date: date,
                note: note,
                account: account,
                template: template
            ))
        }
        try? modelContext.save()
        dismiss()
    }
}
