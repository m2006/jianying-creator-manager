import SwiftUI
import SwiftData
import Charts

struct TemplateDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var template: TemplateItem
    @Query(sort: \RevenueRecord.date, order: .reverse) private var allRevenues: [RevenueRecord]
    @Query(sort: \TrafficRecord.date, order: .reverse) private var allTraffics: [TrafficRecord]

    @State private var range: DateRangePreset = .thirtyDays
    @State private var showingEdit = false
    @State private var confirmDelete = false
    @State private var metric: Metric = .revenue

    private enum Metric: String, CaseIterable, Identifiable {
        case revenue = "收益"
        case plays = "播放"
        var id: String { rawValue }
    }

    private var interval: DateInterval { range.interval() }

    private var revenues: [RevenueRecord] {
        allRevenues.filter { $0.template?.uuid == template.uuid && interval.contains($0.date) }
    }

    private var traffics: [TrafficRecord] {
        allTraffics.filter { $0.template?.uuid == template.uuid && interval.contains($0.date) }
    }

    private var totalRevenue: Double { revenues.reduce(0) { $0 + $1.amount } }
    private var totalPlays: Int { traffics.reduce(0) { $0 + $1.plays } }
    private var totalUses: Int { traffics.reduce(0) { $0 + $1.shares } }
    private var totalLikes: Int { traffics.reduce(0) { $0 + $1.likes } }
    private var totalComments: Int { traffics.reduce(0) { $0 + $1.comments } }
    private var totalFollowers: Int { traffics.reduce(0) { $0 + $1.followersDelta } }

    private var trendPoints: [(date: Date, value: Double)] {
        let cal = Calendar.current
        var map: [Date: Double] = [:]
        if metric == .revenue {
            for r in revenues { map[cal.startOfDay(for: r.date), default: 0] += r.amount }
        } else {
            for t in traffics { map[cal.startOfDay(for: t.date), default: 0] += Double(t.plays) }
        }
        return map.keys.sorted().map { ($0, map[$0] ?? 0) }
    }

    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                VStack(spacing: 16) {
                    headerCard
                    rangePicker
                    metricsGrid
                    chartCard
                    recentSection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
        .compatibleGlassToolbar()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingEdit = true
                    } label: {
                        Label("编辑模板", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("删除模板", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingEdit) {
            TemplateFormView(template: template)
        }
        .confirmationDialog("删除这个模板？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除模板", role: .destructive) {
                modelContext.delete(template)
                try? modelContext.save()
                dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只删除模板，已记录的收益和流量会保留。")
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.stack.fill")
                    .foregroundStyle(Color.accentColor)
                Text(template.account?.nickname ?? "未关联账号")
                    .font(.subheadline.weight(.medium))
                if template.isSample { SampleBadge() }
                Spacer()
            }
            if !template.note.isEmpty {
                Text(template.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("创建于 \(Formatters.fullDay.string(from: template.createdAt))")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var rangePicker: some View {
        Picker("时间范围", selection: $range) {
            ForEach(DateRangePreset.allCases) { preset in
                Text(preset.label).tag(preset)
            }
        }
        .pickerStyle(.segmented)
    }

    private var metricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatCard(title: "收益", value: Formatters.money(totalRevenue), subtitle: "\(revenues.count) 条", systemImage: "yensign.circle.fill", tint: .green)
            StatCard(title: "播放", value: Formatters.count(totalPlays), subtitle: "\(traffics.count) 条", systemImage: "play.circle.fill", tint: .accentColor)
            StatCard(title: "使用/分享", value: Formatters.count(totalUses), subtitle: "模板使用", systemImage: "square.and.arrow.up.fill", tint: .orange)
            StatCard(title: "点赞", value: Formatters.count(totalLikes), subtitle: "评论 \(Formatters.count(totalComments))", systemImage: "heart.fill", tint: .pink)
            StatCard(title: "粉丝净增", value: totalFollowers >= 0 ? "+\(Formatters.count(totalFollowers))" : "-\(Formatters.count(abs(totalFollowers)))", subtitle: range.label, systemImage: "person.badge.plus", tint: .purple)
        }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("模板趋势")
                    .font(.headline)
                Spacer()
                Picker("指标", selection: $metric) {
                    ForEach(Metric.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
            }

            if trendPoints.isEmpty {
                Text("当前区间暂无\(metric.rawValue)数据")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 140)
            } else {
                Chart(trendPoints, id: \.date) { point in
                    AreaMark(x: .value("日期", point.date), y: .value(metric.rawValue, point.value))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Color.accentColor.opacity(0.15))
                    LineMark(x: .value("日期", point.date), y: .value(metric.rawValue, point.value))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Color.accentColor)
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
        }
        .glassCard()
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近记录")
                .font(.headline)
            if revenues.isEmpty && traffics.isEmpty {
                Text("当前区间暂无记录。可在「收益」或「流量」页新增记录并选择这个模板。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(revenues.prefix(4), id: \.uuid) { r in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("收益 · \(r.type.label)")
                                .font(.subheadline.weight(.medium))
                            Text(Formatters.fullDay.string(from: r.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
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
                            Text("流量 · 播放 \(Formatters.count(t.plays))")
                                .font(.subheadline.weight(.medium))
                            Text(Formatters.fullDay.string(from: t.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("赞 \(Formatters.count(t.likes)) · 使用 \(Formatters.count(t.shares))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Divider().opacity(0.4)
                }
            }
        }
        .glassCard()
    }
}
