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

    private var interval: DateInterval { range.interval() }

    private var filtered: [RevenueRecord] {
        revenues.filter { r in
            interval.contains(r.date)
                && (filterAccountID == nil || r.account?.uuid == filterAccountID)
        }
    }

    private var total: Double {
        filtered.reduce(0) { $0 + $1.amount }
    }

    private var byType: [(RevenueType, Double)] {
        Dictionary(grouping: filtered, by: \.type)
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }

    private var byAccount: [(String, Double)] {
        Dictionary(grouping: filtered, by: { $0.account?.nickname ?? "未关联" })
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                List {
                    Section {
                        Picker("时间", selection: $range) {
                            ForEach(DateRangePreset.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Picker("账号", selection: $filterAccountID) {
                            Text("全部账号").tag(UUID?.none)
                            ForEach(accounts, id: \.uuid) { a in
                                Text(a.nickname).tag(Optional(a.uuid))
                            }
                        }
                        Text("包含「官方登录」页自动记下的官方网页可见数字，也可以手动补充。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(glassRow)

                    Section {
                        HStack {
                            Text("合计")
                            Spacer()
                            Text(Formatters.money(total))
                                .font(.title3.bold())
                                .foregroundStyle(.green)
                        }
                    }
                    .listRowBackground(glassRow)

                    if !byType.isEmpty {
                        Section("按类型") {
                            Chart(byType, id: \.0) { item in
                                SectorMark(
                                    angle: .value("金额", item.1),
                                    innerRadius: .ratio(0.5),
                                    angularInset: 1.5
                                )
                                .foregroundStyle(by: .value("类型", item.0.label))
                            }
                            .frame(height: 180)
                            ForEach(byType, id: \.0) { item in
                                HStack {
                                    Text(item.0.label)
                                    Spacer()
                                    Text(Formatters.money(item.1))
                                }
                            }
                        }
                        .listRowBackground(glassRow)
                    }

                    if !byAccount.isEmpty {
                        Section("按账号对比") {
                            Chart(byAccount, id: \.0) { item in
                                BarMark(
                                    x: .value("金额", item.1),
                                    y: .value("账号", item.0)
                                )
                                .foregroundStyle(.green.gradient)
                            }
                            .frame(height: CGFloat(max(120, byAccount.count * 36)))
                        }
                        .listRowBackground(glassRow)
                    }

                    Section("明细") {
                        if filtered.isEmpty {
                            Text("暂无收益。到「官方登录」打开官方网页，页面上显示的收益会自动记下；也可以点右上角手动补充。")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(filtered, id: \.uuid) { r in
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(r.type.label)
                                            if r.isSample { SampleBadge() }
                                        }
                                        Text("\(r.account?.nickname ?? "未关联") · \(Formatters.fullDay.string(from: r.date))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(Formatters.money(r.amount))
                                        .fontWeight(.semibold)
                                }
                                .swipeActions {
                                    Button(role: .destructive) {
                                        modelContext.delete(r)
                                        try? modelContext.save()
                                    } label: { Text("删除") }
                                }
                            }
                        }
                    }
                    .listRowBackground(glassRow)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("收益")
            .compatibleGlassToolbar()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingForm = true } label: {
                        Image(systemName: "plus")
                    }
                    .disabled(accounts.isEmpty)
                }
            }
            .sheet(isPresented: $showingForm) {
                RevenueFormView()
            }
        }
    }

    private var glassRow: some View {
        GlassRowBackground(cornerRadius: 12)
    }
}
