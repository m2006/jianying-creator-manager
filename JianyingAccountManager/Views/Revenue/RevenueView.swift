import SwiftUI
import SwiftData
import Charts

struct RevenueView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RevenueRecord.date, order: .reverse) private var revenues: [RevenueRecord]
    @Query(sort: \Account.nickname) private var accounts: [Account]

    @State private var showingForm = false
    @State private var range: DateRangePreset = .month
    @State private var filterAccountID: UUID?
    @State private var editingRecord: RevenueRecord?

    private var interval: DateInterval { range.interval() }
    private var usableAccounts: [Account] { accounts.filter { $0.status != .archived } }

    private var filtered: [RevenueRecord] {
        revenues.filter { r in
            interval.contains(r.date)
                && (filterAccountID == nil || r.account?.uuid == filterAccountID)
        }
    }

    private var total: Double { filtered.reduce(0) { $0 + $1.amount } }

    private var byDay: [(date: Date, value: Double)] {
        let cal = Calendar.current
        var map: [Date: Double] = [:]
        for r in filtered { map[cal.startOfDay(for: r.date), default: 0] += r.amount }
        return map.keys.sorted().map { ($0, map[$0] ?? 0) }
    }

    private var byType: [(RevenueType, Double)] {
        Dictionary(grouping: filtered, by: \.type)
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        filters

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            StatCard(title: "收益合计", value: Formatters.money(total), subtitle: range.label, systemImage: "yensign.circle.fill", tint: .green)
                            StatCard(title: "记录数", value: "\(filtered.count)", subtitle: "\(byType.count) 种类型", systemImage: "list.bullet.rectangle", tint: .accentColor)
                        }

                        if !byDay.isEmpty {
                            chartCard
                        }

                        if !byType.isEmpty {
                            typeCard
                        }

                        detailSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("收益")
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
                RevenueFormView()
            }
            .sheet(item: $editingRecord) { record in
                RevenueFormView(record: record)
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
            Text("每日收益")
                .font(.headline)
            Chart(byDay, id: \.date) { item in
                BarMark(
                    x: .value("日期", item.date, unit: .day),
                    y: .value("收益", item.value)
                )
                .foregroundStyle(Color.green.gradient)
                .cornerRadius(4)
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

    private var typeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("按收益类型")
                .font(.headline)
            ForEach(byType, id: \.0) { item in
                HStack {
                    Circle()
                        .fill(color(for: item.0))
                        .frame(width: 8, height: 8)
                    Text(item.0.label)
                        .font(.subheadline)
                    Spacer()
                    Text(Formatters.money(item.1))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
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
                Text("暂无收益记录。可在「扫码登录」自动识别，也可以点右上角手动补充。")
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
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(record.type.label)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.primary)
                                        if record.isSample { SampleBadge() }
                                    }
                                    Text(detailSubtitle(record))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(Formatters.money(record.amount))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.green)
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

    private func detailSubtitle(_ record: RevenueRecord) -> String {
        var parts = [record.account?.nickname ?? "未关联账号", Formatters.fullDay.string(from: record.date)]
        if let template = record.template { parts.append(template.name) }
        if !record.note.isEmpty { parts.append(record.note) }
        return parts.joined(separator: " · ")
    }

    private func color(for type: RevenueType) -> Color {
        switch type {
        case .templateShare: return .green
        case .incentive: return .accentColor
        case .tip: return .orange
        case .brandDeal: return .purple
        case .other: return .secondary
        }
    }
}
