import SwiftUI
import SwiftData

struct TrafficFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.nickname) private var accounts: [Account]

    @State private var accountID: UUID?
    @State private var plays = ""
    @State private var likes = ""
    @State private var comments = ""
    @State private var shares = ""
    @State private var followersDelta = ""
    @State private var date = Date()
    @State private var note = ""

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
                Section("当日数据") {
                    TextField("播放量", text: $plays).keyboardType(.numberPad)
                    TextField("点赞", text: $likes).keyboardType(.numberPad)
                    TextField("评论", text: $comments).keyboardType(.numberPad)
                    TextField("分享/使用", text: $shares).keyboardType(.numberPad)
                    TextField("粉丝增减（可为负）", text: $followersDelta).keyboardType(.numbersAndPunctuation)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }
                Section("备注") {
                    TextField("例如：某模板上新后的日数据", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }
                Section {
                    Text("数据请从剪映官方网页自行查看后抄录。本应用不做自动同步，也不读取网页内容。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("录入流量")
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
                if accountID == nil {
                    accountID = accounts.first(where: { $0.status == .active })?.uuid
                        ?? accounts.first?.uuid
                }
            }
        }
    }

    private func save() {
        guard let accountID,
              let account = accounts.first(where: { $0.uuid == accountID }),
              let playCount = Int(plays), playCount > 0 else { return }
        modelContext.insert(TrafficRecord(
            plays: playCount,
            likes: Int(likes) ?? 0,
            comments: Int(comments) ?? 0,
            shares: Int(shares) ?? 0,
            followersDelta: Int(followersDelta) ?? 0,
            date: date,
            note: note,
            account: account
        ))
        try? modelContext.save()
        dismiss()
    }
}
