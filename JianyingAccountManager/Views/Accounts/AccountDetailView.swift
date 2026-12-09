import SwiftUI
import SwiftData

struct AccountDetailView: View {
    @Bindable var account: Account
    @Query private var allRevenues: [RevenueRecord]
    @Query private var allTraffics: [TrafficRecord]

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

            Section("汇总") {
                LabeledContent("累计收益", value: Formatters.money(totalRevenue))
                LabeledContent("累计播放", value: Formatters.count(totalPlays))
                LabeledContent("收益条数", value: "\(revenues.count)")
                LabeledContent("流量条数", value: "\(traffics.count)")
            }

            Section("最近收益") {
                if revenues.isEmpty {
                    Text("暂无收益记录").foregroundStyle(.secondary)
                } else {
                    ForEach(revenues.prefix(5)) { r in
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

            Section("最近流量") {
                if traffics.isEmpty {
                    Text("暂无流量记录").foregroundStyle(.secondary)
                } else {
                    ForEach(traffics.prefix(5)) { t in
                        HStack {
                            Text(Formatters.fullDay.string(from: t.date))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("播放 \(Formatters.count(t.plays))")
                        }
                    }
                }
            }
        }
        .navigationTitle(account.nickname)
    }
}
