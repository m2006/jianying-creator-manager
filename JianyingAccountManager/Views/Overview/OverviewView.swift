import SwiftUI
import SwiftData
import Charts

struct OverviewView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @Query(sort: \RevenueRecord.date, order: .reverse) private var revenues: [RevenueRecord]
    @Query(sort: \TrafficRecord.date, order: .reverse) private var traffics: [TrafficRecord]

    @State private var range: DateRangePreset = .month

    private var interval: DateInterval { range.interval() }

    private var filteredRevenues: [RevenueRecord] {
        revenues.filter { interval.contains($0.date) }
    }

    private var filteredTraffics: [TrafficRecord] {
        traffics.filter { interval.contains($0.date) }
    }

    private var totalRevenue: Double {
        filteredRevenues.reduce(0) { $0 + $1.amount }
    }

    private var totalPlays: Int {
        filteredTraffics.reduce(0) { $0 + $1.plays }
    }

    private var activeCount: Int {
        accounts.filter { $0.status == .active }.count
    }

    private var revenueByAccount: [(Account, Double)] {
        let active = accounts.filter { $0.status != .archived }
        return active.map { account in
            let sum = filteredRevenues
                .filter { $0.account?.uuid == account.uuid }
                .reduce(0.0) { $0 + $1.amount }
            return (account, sum)
        }
        .sorted { $0.1 > $1.1 }
    }

    private var playsByDay: [(Date, Int)] {
        let cal = Calendar.current
        var map: [Date: Int] = [:]
        for t in filteredTraffics {
            let day = cal.startOfDay(for: t.date)
            map[day, default: 0] += t.plays
        }
        return map.keys.sorted().map { ($0, map[$0] ?? 0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    sampleBanner
                    Picker("时间范围", selection: $range) {
                        ForEach(DateRangePreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        StatCard(
                            title: "收益合计",
                            value: Formatters.money(totalRevenue),
                            subtitle: range.label,
                            systemImage: "yensign.circle.fill",
                            tint: .green
                        )
                        StatCard(
                            title: "播放合计",
                            value: Formatters.count(totalPlays),
                            subtitle: range.label,
                            systemImage: "play.circle.fill",
                            tint: .blue
                        )
                        StatCard(
                            title: "运营中账号",
                            value: "\(activeCount)",
                            subtitle: "共 \(accounts.count) 个",
                            systemImage: "person.2.fill",
                            tint: .purple
                        )
                        StatCard(
                            title: "收益条数",
                            value: "\(filteredRevenues.count)",
                            subtitle: "本区间录入",
                            systemImage: "list.bullet.rectangle",
                            tint: .orange
                        )
                    }

                    if !playsByDay.isEmpty {
                        chartSection
                    }

                    if !revenueByAccount.isEmpty {
                        rankSection
                    }

                    if accounts.isEmpty {
                        EmptyStateView(
                            title: "还没有账号",
                            systemImage: "person.crop.circle.badge.plus",
                            message: "先到「账号」页添加剪映模板创作者账号，再录入收益和流量。"
                        )
                        .frame(minHeight: 200)
                    }
                }
                .padding()
            }
            .navigationTitle("总览")
            .onAppear {
                SampleDataSeeder.seedIfNeeded(context: modelContext)
            }
        }
    }

    @ViewBuilder
    private var sampleBanner: some View {
        if accounts.contains(where: \.isSample) {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                Text("当前含【示例】数据，可在「设置」清除。数据均为本地手动录入，不会登录剪映。")
                    .font(.caption)
            }
            .foregroundStyle(.orange)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("播放趋势")
                .font(.headline)
            Chart(playsByDay, id: \.0) { item in
                LineMark(
                    x: .value("日期", item.0),
                    y: .value("播放", item.1)
                )
                .interpolationMethod(.catmullRom)
                AreaMark(
                    x: .value("日期", item.0),
                    y: .value("播放", item.1)
                )
                .foregroundStyle(.blue.opacity(0.12))
            }
            .frame(height: 180)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month().day())
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private var rankSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("账号收益排行")
                .font(.headline)
            ForEach(Array(revenueByAccount.prefix(8).enumerated()), id: \.element.0.uuid) { index, item in
                RankRow(
                    rank: index + 1,
                    title: item.0.nickname,
                    value: Formatters.money(item.1),
                    badge: item.0.isSample ? "示例 · \(item.0.groupName)" : item.0.groupName
                )
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
