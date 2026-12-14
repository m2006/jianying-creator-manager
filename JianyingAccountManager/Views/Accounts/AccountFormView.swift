import SwiftUI
import SwiftData

struct AccountFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var account: Account?

    @State private var nickname = ""
    @State private var groupName = "默认"
    @State private var status: AccountStatus = .active
    @State private var note = ""

    private var isEditing: Bool { account != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("昵称", text: $nickname)
                    TextField("分组", text: $groupName)
                    Picker("状态", selection: $status) {
                        ForEach(AccountStatus.allCases) { s in
                            Text(s.label).tag(s)
                        }
                    }
                }
                Section("备注") {
                    TextField("备注（可选）", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section {
                    Text("本地只保存账号昵称等元数据。可在「扫码登录」页用剪映 / 抖音 App 扫描官方二维码登录；每个账号使用独立会话存储。本应用不保存平台密码，也不会用非官方接口拉取数据。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(isEditing ? "编辑账号" : "添加账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let account {
                    nickname = account.nickname
                    groupName = account.groupName
                    status = account.status
                    note = account.note
                }
            }
        }
    }

    private func save() {
        let name = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = groupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "默认"
            : groupName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let account {
            account.nickname = name
            account.groupName = group
            account.status = status
            account.note = note
            account.updatedAt = Date()
        } else {
            modelContext.insert(Account(
                nickname: name,
                groupName: group,
                status: status,
                note: note
            ))
        }
        try? modelContext.save()
        dismiss()
    }
}
