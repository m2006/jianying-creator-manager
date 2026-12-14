import SwiftUI
import SwiftData
import Charts

struct AccountDetailView: View {
    @Bindable var account: Account
    @Query private var allRevenues: [RevenueRecord]
    @Query private var allTraffics: [TrafficRecord]

    @State private var showWebSession = false
    @State private var confirmClearWeb = false
    @State private var clearMessage: String?
    @State private var range: DateRangePreset = .thirtyDays
    @State private var showingEdit = false

    private var interval: DateInterval { range.interval() }

    private var revenues: [RevenueRecord] {
        allRevenues.filter { $0.account?.uuid == account.uuid && interval.contains($0.date) }
            .sorted { $0.date > $1.date }
    }

    private var traffics: [TrafficRecord] {
        allTraffics.filter { $0.account?.uuid == account.uuid && interval.contains($0.date) }
            .sorted { $0.date > $1.date }
    }

    private var totalRevenue: Double { revenues.reduce(0) { $0 + $1.amount } }
    private var totalPlays: Int { traffics.reduce(0) { $0 + $1.plays } }
    private var totalLikes: Int { traffics.reduce(0) { $0 + $1.likes } }
    private var totalFollowers: Int { traffics.reduce(0) { $0 + $1.followersDelta } }

    private var trendPoints: [(date: Date, value: Double)] {
        let cal = Calendar.current
        var map: [Date: Double] = [:]
        for r in revenues { map[cal.startOfDay(for: r.date), default: 0] += r.amount }
        return map.keys.sorted().map { ($0, map[$0] ?? 0) }
    }

    private var templateRows: [(TemplateItem, Double, Int)] {
        account.templates.map { template in
            let rev = revenues.filter { $0.template?.uuid == template.uuid }.reduce(0.0) { $0 + $1.amount }
            let plays = traffics.filter { $0.template?.uuid == template.uuid }.reduce(0) { $0 + $1.plays }
            return (template, rev, plays)
        }
        .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                VStack(spacing: 16) {
                    profileCard
                    Picker("时间范围", selection: $range) {
                        ForEach(DateRangePreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        StatCard(title: "收益", value: Formatters.money(totalRevenue), subtitle: range.label, systemImage: "yensign.circle.fill", tint: .green)
                        StatCard(title: "播放", value: Formatters.count(totalPlays), subtitle: range.label, systemImage: "play.circle.fill", tint: .accentColor)
                        StatCard(title: "点赞", value: Formatters.count(totalLikes), subtitle: "互动合计", systemImage: "heart.fill", tint: .pink)
                        StatCard(title: "粉丝净增", value: totalFollowers >= 0 ? "+\(Formatters.count(totalFollowers))" : "-\(Formatters.count(abs(totalFollowers)))", subtitle: "区间变化", systemImage: "person.badge.plus", tint: .orange)
                    }

                    if !trendPoints.isEmpty {
                        revenueChart
                    }

                    templateSection

                    recentSection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(account.nickname)
        .navigationBarTitleDisplayMode(.inline)
        .compatibleGlassToolbar()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingEdit = true
                    } label: {
                        Label("编辑账号", systemImage: "pencil")
                    }
                    Button {
                        showWebSession = true
                    } label: {
                        Label("扫码登录", systemImage: "qrcode")
                    }
                    Divider()
                    Button(role: .destructive) {
                        confirmClearWeb = true
                    } label: {
                        Label("清除此账号登录态", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showWebSession) {
            AccountWebSessionView(initialAccountID: account.uuid, startAtLogin: true)
        }
        .sheet(isPresented: $showingEdit) {
            AccountFormView(account: account)
        }
        .confirmationDialog("清除登录态？", isPresented: $confirmClearWeb, titleVisibility: .visible) {
            Button("清除", role: .destructive) {
                Task { await clearWeb() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("仅清除该账号独立会话中的 Cookie 等数据，本地收益/流量不受影响。")
        }
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(String(account.nickname.prefix(1)))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.accentColor)
                    )
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(account.nickname)
                            .font(.title3.weight(.semibold))
                        if account.isSample { SampleBadge() }
                    }
                    HStack(spacing: 8) {
                        Text(account.groupName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text(account.status.label)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(statusColor(account.status))
                    }
                }
                Spacer()
                Button {
                    showWebSession = true
                } label: {
                    Label("登录", systemImage: "qrcode")
                        .font(.caption.weight(.semibold))
                }
                .liquidGlassButton()
            }
            if !account.note.isEmpty {
                Text(account.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let clearMessage {
                Text(clearMessage)
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var revenueChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("收益趋势")
                .font(.headline)
            Chart(trendPoints, id: \.date) { point in
                AreaMark(x: .value("日期", point.date), y: .value("收益", point.value))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.green.opacity(0.14))
                LineMark(x: .value("日期", point.date), y: .value("收益", point.value))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.green)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            .frame(height: 150)
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                    AxisValueLabel()
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel(format: .dateTime.month().day())
                }
            }
        }
        .glassCard()
    }

    private var templateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("该账号的模板")
                    .font(.headline)
                Spacer()
                Text("\(account.templates.count) 个")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if templateRows.isEmpty {
                Text("还没有模板，可在「模板」页添加并关联到此账号。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(templateRows.prefix(5).enumerated()), id: \.element.0.uuid) { index, item in
                    NavigationLink {
                        TemplateDetailView(template: item.0)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.0.name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text("播放 \(Formatters.count(item.2))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Formatters.money(item.1))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.green)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    if index < min(templateRows.count, 5) - 1 {
                        Divider().opacity(0.4)
                    }
                }
            }
        }
        .glassCard()
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近记录")
                .font(.headline)
            if revenues.isEmpty && traffics.isEmpty {
                Text("当前区间暂无记录。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(revenues.prefix(4), id: \.uuid) { r in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.type.label)
                                .font(.subheadline.weight(.medium))
                            Text("\(Formatters.fullDay.string(from: r.date))\(r.template.map { " · \($0.name)" } ?? "")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(Formatters.money(r.amount))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.green)
                    }
                    Divider().opacity(0.4)
                }
                ForEach(traffics.prefix(4), id: \.uuid) { t in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("播放 \(Formatters.count(t.plays))")
                                .font(.subheadline.weight(.medium))
                            Text("\(Formatters.fullDay.string(from: t.date))\(t.template.map { " · \($0.name)" } ?? "")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("赞 \(Formatters.count(t.likes))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Divider().opacity(0.4)
                }
            }
        }
        .glassCard()
    }

    private func statusColor(_ status: AccountStatus) -> Color {
        switch status {
        case .active: return .green
        case .paused: return .orange
        case .archived: return .secondary
        }
    }

    @MainActor
    private func clearWeb() async {
        await OfficialWebDataStore.clearAllData(for: account.uuid)
        clearMessage = "已清除登录态"
    }
}
