import SwiftUI
import SwiftData

struct AccountDetailView: View {
    @Bindable var account: Account
    @Query private var allRevenues: [RevenueRecord]
    @Query private var allTraffics: [TrafficRecord]
    @State private var showWebSession = false
    @State private var confirmClearWeb = false
    @State private var clearMessage: String?

    private var revenues: [RevenueRecord] {
        allRevenues.filter { $0.account?.uuid == account.uuid }
            .sorted { $0.date > $1.date }
    }

    private var traffics: [TrafficRecord] {
        allTraffics.filter { $0.account?.uuid == account.uuid }
            .sorted { $0.date > $1.date }
    }

    private var totalRevenue: Double {
        revenues.reduce(0) { $0 + $1.amount }
    }

    private var totalPlays: Int {
        traffics.reduce(0) { $0 + $1.plays }
    }

    var body: some View {
        ZStack {
            GlassBackground()
            List {
                Section {
                    LabeledContent("分组", value: account.groupName)
                    LabeledContent("状态", value: account.status.label)
                    if !account.note.isEmpty {
                        LabeledContent("备注", value: account.note)
                    }
                    if account.isSample {
                        HStack {
                            Text("数据类型")
                            Spacer()
                            SampleBadge()
                        }
                    }
                }
                .listRowBackground(GlassRowBackground(cornerRadius: 12))

                Section("官方网页会话") {
                    Button {
                        showWebSession = true
                    } label: {
                        Label("打开剪映官方网页登录", systemImage: "globe")
                    }
                    Text("将加载 \(OfficialSite.displayName)（\(OfficialSite.loginURL.host ?? "capcut.cn")）。由你在官方页自行登录；登录后页面上显示的收益/流量会自动记到本账号的本地图表。不保存平台密码，该账号使用独立网页存储。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button(role: .destructive) {
                        confirmClearWeb = true
                    } label: {
                        Label("清除此账号网页登录态", systemImage: "trash")
                    }
                    if let clearMessage {
                        Text(clearMessage)
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }
                .listRowBackground(GlassRowBackground(cornerRadius: 12))

                Section("汇总（本地记录）") {
                    LabeledContent("累计收益", value: Formatters.money(totalRevenue))
                    LabeledContent("累计播放", value: Formatters.count(totalPlays))
                    LabeledContent("收益条数", value: "\(revenues.count)")
                    LabeledContent("流量条数", value: "\(traffics.count)")
                }
                .listRowBackground(GlassRowBackground(cornerRadius: 12))

                Section("最近收益") {
                    if revenues.isEmpty {
                        Text("暂无收益记录").foregroundStyle(.secondary)
                    } else {
                        ForEach(revenues.prefix(5), id: \.uuid) { r in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(r.type.label)
                                    Text(Formatters.fullDay.string(from: r.date))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(Formatters.money(r.amount))
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }
                .listRowBackground(GlassRowBackground(cornerRadius: 12))

                Section("最近流量") {
                    if traffics.isEmpty {
                        Text("暂无流量记录").foregroundStyle(.secondary)
                    } else {
                        ForEach(traffics.prefix(5), id: \.uuid) { t in
                            HStack {
                                Text(Formatters.fullDay.string(from: t.date))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("播放 \(Formatters.count(t.plays))")
                            }
                        }
                    }
                }
                .listRowBackground(GlassRowBackground(cornerRadius: 12))
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(account.nickname)
        .compatibleGlassToolbar()
        .sheet(isPresented: $showWebSession) {
            AccountWebSessionView(initialAccountID: account.uuid, startAtLogin: true)
        }
        .confirmationDialog("清除网页登录态？", isPresented: $confirmClearWeb, titleVisibility: .visible) {
            Button("清除", role: .destructive) {
                Task { await clearWeb() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("仅清除该账号独立 WKWebsiteDataStore 中的 Cookie 等数据，本地收益/流量不受影响。")
        }
    }

    @MainActor
    private func clearWeb() async {
        await OfficialWebDataStore.clearAllData(for: account.uuid)
        clearMessage = "已清除网页登录态"
    }
}
