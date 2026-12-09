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

    private var interval: DateInterval { range.interval() }

    private var filtered: [TrafficRecord] {
        traffics.filter { t in
            interval.contains(t.date)
                && (filterAccountID == nil || t.account?.uuid == filterAccountID)
        }
    }

    private var totalPlays: Int { filtered.reduce(0) { $0 + $1.plays } }
    private var totalLikes: Int { filtered.reduce(0) { $0 + $1.likes } }
    private var totalFollowers: Int { filtered.reduce(0) { $0 + $1.followersDelta } }

    private var playsByDay: [(Date, Int)] {
        let cal = Calendar.current
        var map: [Date: Int] = [:]
        for t in filtered {
            let day = cal.startOfDay(for: t.date)
            map[day, default: 0] += t.plays
        }
        return map.keys.sorted().map { ($0, map[$0] ?? 0) }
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

                    Section("汇总") {
                        LabeledContent("播放", value: Formatters.count(totalPlays))
                        LabeledContent("点赞", value: Formatters.count(totalLikes))
                        LabeledContent("粉丝净增", value: "\(totalFollowers)")
                    }
                    .listRowBackground(glassRow)

                    if !playsByDay.isEmpty {
                        Section("播放趋势") {
                            Chart(playsByDay, id: \.0) { item in
                                BarMark(
                                    x: .value("日期", item.0, unit: .day),
                                    y: .value("播放", item.1)
                                )
                                .foregroundStyle(Color.cyan.gradient)
                            }
                            .frame(height: 180)
                            .chartXAxis {
                                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                                    AxisValueLabel(format: .dateTime.month().day())
                                }
                            }
                        }
                        .listRowBackground(glassRow)
                    }

                    Section("明细") {
                        if filtered.isEmpty {
                            Text("暂无流量。到「官方登录」打开官方网页，页面上显示的流量会自动记下；也可以点右上角手动补充。")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(filtered, id: \.uuid) { t in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(t.account?.nickname ?? "未关联")
                                            .fontWeight(.medium)
                                        if t.isSample { SampleBadge() }
                                        Spacer()
                                        Text(Formatters.fullDay.string(from: t.date))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    HStack(spacing: 12) {
                                        Label(Formatters.count(t.plays), systemImage: "play.fill")
                                        Label(Formatters.count(t.likes), systemImage: "heart.fill")
                                        Label("\(t.comments)", systemImage: "bubble.right.fill")
                                        Label(t.followersDelta >= 0 ? "+\(t.followersDelta)" : "\(t.followersDelta)",
                                              systemImage: "person.badge.plus")
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                .swipeActions {
                                    Button(role: .destructive) {
                                        modelContext.delete(t)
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
            .navigationTitle("流量")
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
                TrafficFormView()
            }
        }
    }

    private var glassRow: some View {
        GlassRowBackground(cornerRadius: 12)
    }
}
