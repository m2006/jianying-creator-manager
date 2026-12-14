import SwiftUI
import SwiftData

struct TrafficFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @Query(sort: \TemplateItem.name) private var templates: [TemplateItem]

    var record: TrafficRecord?

    @State private var accountID: UUID?
    @State private var templateID: UUID?
    @State private var plays = ""
    @State private var likes = ""
    @State private var comments = ""
    @State private var shares = ""
    @State private var followersDelta = ""
    @State private var date = Date()
    @State private var note = ""

    private var usableAccounts: [Account] { accounts.filter { $0.status != .archived } }
    private var availableTemplates: [TemplateItem] {
        templates.filter { template in
            guard template.account?.uuid == accountID else { return false }
            return template.account?.status != .archived
        }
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
                Section("数据") {
                    TextField("播放量", text: $plays).keyboardType(.numberPad)
                    TextField("点赞", text: $likes).keyboardType(.numberPad)
                    TextField("评论", text: $comments).keyboardType(.numberPad)
                    TextField("分享 / 使用", text: $shares).keyboardType(.numberPad)
                    TextField("粉丝增减（可为负）", text: $followersDelta).keyboardType(.numbersAndPunctuation)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }
                Section("备注") {
                    TextField("例如：某模板上新后的日数据", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(isEditing ? "编辑流量" : "录入流量")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(accountID == nil || (Int(plays) ?? 0) <= 0)
                }
            }
            .onAppear {
                if let record {
                    accountID = record.account?.uuid
                    templateID = record.template?.uuid
                    plays = "\(record.plays)"
                    likes = "\(record.likes)"
                    comments = "\(record.comments)"
                    shares = "\(record.shares)"
                    followersDelta = "\(record.followersDelta)"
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
        guard let accountID,
              let account = accounts.first(where: { $0.uuid == accountID }),
              let playCount = Int(plays), playCount > 0 else { return }
        let template = availableTemplates.first(where: { $0.uuid == templateID })
        if let record {
            record.account = account
            record.template = template
            record.plays = playCount
            record.likes = Int(likes) ?? 0
            record.comments = Int(comments) ?? 0
            record.shares = Int(shares) ?? 0
            record.followersDelta = Int(followersDelta) ?? 0
            record.date = date
            record.note = note
        } else {
            modelContext.insert(TrafficRecord(
                plays: playCount,
                likes: Int(likes) ?? 0,
                comments: Int(comments) ?? 0,
                shares: Int(shares) ?? 0,
                followersDelta: Int(followersDelta) ?? 0,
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
