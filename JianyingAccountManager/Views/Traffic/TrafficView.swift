import SwiftUI
import SwiftData
import Charts

struct TrafficView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrafficRecord.date, order: .reverse) private var traffics: [TrafficRecord]
    @Query(sort: \Account.nickname) private var accounts: [Account]

    @State private var showingForm = false
    @State private var range: DateRangePreset = .month
    @State private var filterAccountID: UUID?
    @State private var editingRecord: TrafficRecord?

    private var interval: DateInterval { range.interval() }
    private var usableAccounts: [Account] { accounts.filter { $0.status != .archived } }

    private var filtered: [TrafficRecord] {
        traffics.filter { t in
            interval.contains(t.date)
                && (filterAccountID == nil || t.account?.uuid == filterAccountID)
        }
    }

    private var totalPlays: Int { filtered.reduce(0) { $0 + $1.plays } }
    private var totalLikes: Int { filtered.reduce(0) { $0 + $1.likes } }
    private var totalComments: Int { filtered.reduce(0) { $0 + $1.comments } }
    private var totalShares: Int { filtered.reduce(0) { $0 + $1.shares } }
    private var totalFollowers: Int { filtered.reduce(0) { $0 + $1.followersDelta } }

    private var playsByDay: [(date: Date, value: Int)] {
        let cal = Calendar.current
        var map: [Date: Int] = [:]
        for t in filtered { map[cal.startOfDay(for: t.date), default: 0] += t.plays }
        return map.keys.sorted().map { ($0, map[$0] ?? 0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        filters

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            StatCard(title: "播放量", value: Formatters.count(totalPlays), subtitle: range.label, systemImage: "play.circle.fill", tint: .accentColor)
                            StatCard(title: "点赞", value: Formatters.count(totalLikes), subtitle: "互动合计", systemImage: "heart.fill", tint: .pink)
                            StatCard(title: "评论", value: Formatters.count(totalComments), subtitle: "评论合计", systemImage: "bubble.right.fill", tint: .orange)
                            StatCard(title: "粉丝净增", value: totalFollowers >= 0 ? "+\(Formatters.count(totalFollowers))" : "-\(Formatters.count(abs(totalFollowers)))", subtitle: "分享 \(Formatters.count(totalShares))", systemImage: "person.badge.plus", tint: .purple)
                        }

                        if !playsByDay.isEmpty {
                            chartCard
                        }

                        detailSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("流量")
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingForm = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .disabled(accounts.isEmpty)
                }
            }
            .sheet(isPresented: $showingForm) {
                TrafficFormView()
            }
            .sheet(item: $editingRecord) { record in
                TrafficFormView(record: record)
            }
        }
    }

    private var filters: some View {
        VStack(spacing: 10) {
            Picker("时间范围", selection: $range) {
                ForEach(DateRangePreset.allCases) { preset in
                    Text(preset.label).tag(preset)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Label("账号筛选", systemImage: "person.2")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("账号", selection: $filterAccountID) {
                    Text("全部账号").tag(UUID?.none)
                    ForEach(usableAccounts, id: \.uuid) { account in
                        Text(account.nickname).tag(Optional(account.uuid))
                    }
                }
                .pickerStyle(.menu)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlassSurface(cornerRadius: 14)
        }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("每日播放")
                .font(.headline)
            Chart(playsByDay, id: \.date) { item in
                AreaMark(
                    x: .value("日期", item.date),
                    y: .value("播放", item.value)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Color.accentColor.opacity(0.16))
                LineMark(
                    x: .value("日期", item.date),
                    y: .value("播放", item.value)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Color.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            .frame(height: 160)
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

    private var detailSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("明细")
                .font(.headline)
            if filtered.isEmpty {
                Text("暂无流量记录。可在「扫码登录」自动识别，也可以点右上角手动补充。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(filtered, id: \.uuid) { record in
                        Button {
                            editingRecord = record
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(record.account?.nickname ?? "未关联账号")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    if record.isSample { SampleBadge() }
                                    Spacer()
                                    Text(Formatters.fullDay.string(from: record.date))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                if let template = record.template {
                                    Text(template.name)
                                        .font(.caption)
                                        .foregroundStyle(Color.accentColor)
                                }
                                HStack(spacing: 14) {
                                    Label(Formatters.count(record.plays), systemImage: "play.fill")
                                    Label(Formatters.count(record.likes), systemImage: "heart.fill")
                                    Label(Formatters.count(record.comments), systemImage: "bubble.right.fill")
                                    Label(Formatters.count(record.shares), systemImage: "square.and.arrow.up.fill")
                                    if record.followersDelta != 0 {
                                        Label(record.followersDelta > 0 ? "+\(record.followersDelta)" : "\(record.followersDelta)", systemImage: "person.badge.plus")
                                    }
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                if !record.note.isEmpty {
                                    Text(record.note)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(14)
                            .liquidGlassSurface(cornerRadius: 14)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                editingRecord = record
                            } label: {
                                Label("编辑", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                modelContext.delete(record)
                                try? modelContext.save()
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }
}
