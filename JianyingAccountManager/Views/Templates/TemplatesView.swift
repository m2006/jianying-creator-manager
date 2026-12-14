import SwiftUI
import SwiftData

struct TemplatesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TemplateItem.name) private var templates: [TemplateItem]
    @Query(sort: \Account.nickname) private var accounts: [Account]
    @Query(sort: \RevenueRecord.date, order: .reverse) private var revenues: [RevenueRecord]
    @Query(sort: \TrafficRecord.date, order: .reverse) private var traffics: [TrafficRecord]

    @State private var range: DateRangePreset = .thirtyDays
    @State private var filterAccountID: UUID?
    @State private var showingForm = false
    @State private var editingTemplate: TemplateItem?

    private var interval: DateInterval { range.interval() }
    private var usableAccounts: [Account] { accounts.filter { $0.status != .archived } }

    private struct TemplateRowStat: Identifiable {
        let template: TemplateItem
        let revenue: Double
        let plays: Int
        let likes: Int
        let uses: Int
        var id: UUID { template.uuid }
    }

    private var rows: [TemplateRowStat] {
        templates
            .filter { template in
                template.account?.status != .archived
                    && (filterAccountID == nil || template.account?.uuid == filterAccountID)
            }
            .map { template in
                let revs = revenues.filter {
                    $0.template?.uuid == template.uuid && interval.contains($0.date)
                }
                let trf = traffics.filter {
                    $0.template?.uuid == template.uuid && interval.contains($0.date)
                }
                return TemplateRowStat(
                    template: template,
                    revenue: revs.reduce(0) { $0 + $1.amount },
                    plays: trf.reduce(0) { $0 + $1.plays },
                    likes: trf.reduce(0) { $0 + $1.likes },
                    uses: trf.reduce(0) { $0 + $1.shares }
                )
            }
            .sorted { lhs, rhs in
                if lhs.revenue == rhs.revenue { return lhs.plays > rhs.plays }
                return lhs.revenue > rhs.revenue
            }
    }

    private var totalRevenue: Double { rows.reduce(0) { $0 + $1.revenue } }
    private var totalPlays: Int { rows.reduce(0) { $0 + $1.plays } }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        filters

                        HStack(spacing: 12) {
                            StatCard(
                                title: "模板收益",
                                value: Formatters.money(totalRevenue),
                                subtitle: "\(range.label) · \(rows.count) 个模板",
                                systemImage: "yensign.circle.fill",
                                tint: .green
                            )
                            StatCard(
                                title: "模板播放",
                                value: Formatters.count(totalPlays),
                                subtitle: range.label,
                                systemImage: "play.circle.fill",
                                tint: .accentColor
                            )
                        }

                        if rows.isEmpty {
                            EmptyStateView(
                                title: "还没有模板",
                                systemImage: "rectangle.stack.badge.plus",
                                message: "添加模板并关联到账号后，即可查看每个模板的收益和流量表现。",
                                actionTitle: "添加模板",
                                action: { showingForm = true }
                            )
                            .frame(minHeight: 220)
                            .glassCard()
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                    NavigationLink {
                                        TemplateDetailView(template: row.template)
                                    } label: {
                                        templateCard(rank: index + 1, row: row)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button {
                                            editingTemplate = row.template
                                        } label: {
                                            Label("编辑", systemImage: "pencil")
                                        }
                                        Button(role: .destructive) {
                                            delete(row.template)
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("模板")
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingForm = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .disabled(usableAccounts.isEmpty)
                }
            }
            .sheet(isPresented: $showingForm) {
                TemplateFormView()
            }
            .sheet(item: $editingTemplate) { template in
                TemplateFormView(template: template)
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

    private func templateCard(rank: Int, row: TemplateRowStat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("\(rank)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(rank <= 3 ? Color.accentColor : Color.secondary)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(rank <= 3 ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.05))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(row.template.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if row.template.isSample { SampleBadge() }
                    }
                    Text(row.template.account?.nickname ?? "未关联账号")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: 0) {
                metricCell(title: "收益", value: Formatters.money(row.revenue), color: .green)
                Divider().frame(height: 28)
                metricCell(title: "播放", value: Formatters.count(row.plays), color: .accentColor)
                Divider().frame(height: 28)
                metricCell(title: "使用", value: Formatters.count(row.uses), color: .orange)
                Divider().frame(height: 28)
                metricCell(title: "点赞", value: Formatters.count(row.likes), color: .pink)
            }
        }
        .padding(14)
        .liquidGlassSurface(cornerRadius: 16)
    }

    private func metricCell(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func delete(_ template: TemplateItem) {
        modelContext.delete(template)
        try? modelContext.save()
    }
}
