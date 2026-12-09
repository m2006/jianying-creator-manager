import SwiftUI
import SwiftData

struct RevenueFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.nickname) private var accounts: [Account]

    @State private var accountID: UUID?
    @State private var amountText = ""
    @State private var type: RevenueType = .templateShare
    @State private var date = Date()
    @State private var note = ""

    private var amount: Double? {
        Double(amountText.replacingOccurrences(of: ",", with: ""))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("归属账号") {
                    Picker("账号", selection: $accountID) {
                        Text("请选择").tag(UUID?.none)
                        ForEach(accounts.filter { $0.status != .archived }, id: \.uuid) { a in
                            Text(a.nickname).tag(Optional(a.uuid))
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
                Section {
                    Text("「官方登录」页会自动记下官方网页上显示的收益。这里用于手动补充或修改。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("录入收益")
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
                if accountID == nil {
                    accountID = accounts.first(where: { $0.status == .active })?.uuid
                        ?? accounts.first?.uuid
                }
            }
        }
    }

    private func save() {
        guard let accountID, let amount, amount > 0,
              let account = accounts.first(where: { $0.uuid == accountID }) else { return }
        modelContext.insert(RevenueRecord(
            amount: amount,
            type: type,
            date: date,
            note: note,
            account: account
        ))
        try? modelContext.save()
        dismiss()
    }
}
