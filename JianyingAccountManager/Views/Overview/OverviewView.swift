import SwiftUI
import SwiftData
import Charts

struct OverviewView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @Query(sort: \TemplateItem.name) private var templates: [TemplateItem]
    @Query(sort: \RevenueRecord.date, order: .reverse) private var revenues: [RevenueRecord]
    @Query(sort: \TrafficRecord.date, order: .reverse) private var traffics: [TrafficRecord]

    @State private var range: DateRangePreset = .month
    @State private var trendMetric: TrendMetric = .revenue
    @State private var showingSettings = false
    @State private var showingLogin = false

    private enum TrendMetric: String, CaseIterable, Identifiable {
        case revenue = "收益"
        case plays = "播放"
        var id: String { rawValue }
    }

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

    private var totalFollowers: Int {
        filteredTraffics.reduce(0) { $0 + $1.followersDelta }
    }

    private var totalLikes: Int {
        filteredTraffics.reduce(0) { $0 + $1.likes }
    }

    private var activeAccounts: [Account] {
        accounts.filter { $0.status != .archived }
    }

    private var visibleTemplates: [TemplateItem] {
        templates.filter { $0.account?.status != .archived }
    }

    private var accountStats: [(account: Account, revenue: Double, plays: Int)] {
        activeAccounts.map { account in
            let revenue = filteredRevenues
                .filter { $0.account?.uuid == account.uuid }
                .reduce(0.0) { $0 + $1.amount }
            let plays = filteredTraffics
                .filter { $0.account?.uuid == account.uuid }
                .reduce(0) { $0 + $1.plays }
            return (account, revenue, plays)
        }
        .sorted { $0.revenue > $1.revenue }
    }

    private var templateStats: [(template: TemplateItem, revenue: Double, plays: Int)] {
        visibleTemplates.map { template in
            let revenue = filteredRevenues
                .filter { $0.template?.uuid == template.uuid }
                .reduce(0.0) { $0 + $1.amount }
            let plays = filteredTraffics
                .filter { $0.template?.uuid == template.uuid }
                .reduce(0) { $0 + $1.plays }
            return (template, revenue, plays)
        }
        .filter { $0.revenue > 0 || $0.plays > 0 }
        .sorted {
            if $0.revenue == $1.revenue { return $0.plays > $1.plays }
            return $0.revenue > $1.revenue
        }
    }

    private var trendPoints: [(date: Date, value: Double)] {
        let calendar = Calendar.current
        if trendMetric == .revenue {
            var map: [Date: Double] = [:]
            for r in filteredRevenues {
                map[calendar.startOfDay(for: r.date), default: 0] += r.amount
            }
            return map.keys.sorted().map { ($0, map[$0] ?? 0) }
        } else {
            var map: [Date: Int] = [:]
            for t in filteredTraffics {
                map[calendar.startOfDay(for: t.date), default: 0] += t.plays
            }
            return map.keys.sorted().map { ($0, Double(map[$0] ?? 0)) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        if accounts.contains(where: \.isSample) {
                            sampleBanner
                        }

                        rangePicker

                        summaryGrid

                        trendCard

                        if !accountStats.isEmpty {
                            accountRankCard
                        }

                        if !templateStats.isEmpty {
                            templateRankCard
                        }

                        if accounts.isEmpty {
                            EmptyStateView(
                                title: "还没有账号",
                                systemImage: "person.crop.circle.badge.plus",
                                message: "先到「账号」页添加账号并扫码登录，数据会自动汇总到这里。",
                                actionTitle: "扫码登录",
                                action: { showingLogin = true }
                            )
                            .frame(minHeight: 220)
                            .glassCard()
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("数据概览")
            .navigationBarTitleDisplayMode(.large)
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingLogin = true
                    } label: {
                        Label("扫码登录", systemImage: "qrcode")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("设置")
                }
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $showingLogin) {
                AccountWebSessionView(startAtLogin: true)
            }
            .onAppear {
                SampleDataSeeder.seedIfNeeded(context: modelContext)
            }
        }
    }

    private var rangePicker: some View {
        Picker("时间范围", selection: $range) {
            ForEach(DateRangePreset.allCases) { preset in
                Text(preset.label).tag(preset)
            }
        }
        .pickerStyle(.segmented)
    }

    private var summaryGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatCard(
                title: "收益",
                value: Formatters.money(totalRevenue),
                subtitle: "\(range.label) · \(filteredRevenues.count) 条记录",
                systemImage: "yensign.circle.fill",
                tint: .green
            )
            StatCard(
                title: "播放",
                value: Formatters.count(totalPlays),
                subtitle: "\(range.label) · \(filteredTraffics.count) 条记录",
                systemImage: "play.circle.fill",
                tint: .accentColor
            )
            StatCard(
                title: "点赞",
                value: Formatters.count(totalLikes),
                subtitle: "互动合计",
                systemImage: "heart.fill",
                tint: .pink
            )
            StatCard(
                title: "粉丝净增",
                value: totalFollowers >= 0 ? "+\(Formatters.count(totalFollowers))" : "-\(Formatters.count(abs(totalFollowers)))",
                subtitle: "\(activeAccounts.count) 个运营中账号",
                systemImage: "person.badge.plus",
                tint: .orange
            )
        }
    }

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("趋势")
                    .font(.headline)
                Spacer()
                Picker("指标", selection: $trendMetric) {
                    ForEach(TrendMetric.allCases) { metric in
                        Text(metric.rawValue).tag(metric)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }

            if trendPoints.isEmpty {
                Text("当前区间暂无\(trendMetric.rawValue)数据")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                Chart(trendPoints, id: \.date) { point in
                    AreaMark(
                        x: .value("日期", point.date),
                        y: .value(trendMetric.rawValue, point.value)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.25), Color.accentColor.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    LineMark(
                        x: .value("日期", point.date),
                        y: .value(trendMetric.rawValue, point.value)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                .frame(height: 170)
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                        AxisValueLabel()
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                        AxisGridLine().foregroundStyle(Color.clear)
                        AxisValueLabel(format: .dateTime.month().day())
                    }
                }
            }
        }
        .glassCard()
    }

    private var accountRankCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("账号表现")
                .font(.headline)
            ForEach(Array(accountStats.prefix(6).enumerated()), id: \.element.account.uuid) { index, item in
                RankRow(
                    rank: index + 1,
                    title: item.account.nickname,
                    value: Formatters.money(item.revenue),
                    badge: item.account.isSample ? "示例 · \(item.account.groupName)" : item.account.groupName,
                    subtitle: "播放 \(Formatters.count(item.plays)) · \(item.account.templates.count) 个模板"
                )
                if index < min(accountStats.count, 6) - 1 {
                    Divider().opacity(0.4)
                }
            }
        }
        .glassCard()
    }

    private var templateRankCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("模板表现")
                    .font(.headline)
                Spacer()
                Text("按收益排序")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(templateStats.prefix(6).enumerated()), id: \.element.template.uuid) { index, item in
                RankRow(
                    rank: index + 1,
                    title: item.template.name,
                    value: Formatters.money(item.revenue),
                    subtitle: "\(item.template.account?.nickname ?? "未关联") · 播放 \(Formatters.count(item.plays))"
                )
                if index < min(templateStats.count, 6) - 1 {
                    Divider().opacity(0.4)
                }
            }
        }
        .glassCard()
    }

    private var sampleBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.orange)
            Text("当前包含示例数据，可在设置中清除。所有数据均保存在本机。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.orange.opacity(0.10))
        )
    }
}
