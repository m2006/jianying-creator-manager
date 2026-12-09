import Foundation
import SwiftData

/// 把从官方网页可见文字里识别出的数字，写入某个本地账号的 SwiftData 记录。
/// 同一账号、同一天、同一类指标只保留一条：再次识别到就更新，不重复新增。
enum PageMetricRecorder {
    /// 自动记下的记录在备注里带这个前缀，后面跟指标名，例如「【官方网页】累计收益」。
    static let autoNotePrefix = "【官方网页】"

    struct Outcome {
        /// 给界面显示的条目，例如「累计收益 ¥1,234.56」
        var savedDescriptions: [String] = []
        var saveFailed = false

        var isEmpty: Bool { savedDescriptions.isEmpty }
    }

    @MainActor
    static func record(
        _ parsed: VisiblePageMetricParser.Result,
        for account: Account,
        context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Outcome {
        var outcome = Outcome()
        guard !parsed.isEmpty else { return outcome }

        let today = calendar.startOfDay(for: now)
        var revenues = (try? context.fetch(FetchDescriptor<RevenueRecord>())) ?? []
        let traffics = (try? context.fetch(FetchDescriptor<TrafficRecord>())) ?? []

        // MARK: 收益
        for hit in parsed.revenues {
            let day = calendar.date(byAdding: .day, value: hit.dayOffset, to: today) ?? today
            let sameDay = revenues.filter {
                !$0.isSample
                    && $0.account?.uuid == account.uuid
                    && $0.type == hit.type
                    && calendar.isDate($0.date, inSameDayAs: day)
            }
            let autoTag = autoNotePrefix + hit.metricKey

            if let existing = sameDay
                .filter({ $0.note.contains(autoTag) })
                .max(by: { $0.createdAt < $1.createdAt }) {
                // 之前已经记下过的同一指标：更新金额
                existing.amount = hit.amount
            } else if let untagged = sameDay
                .filter({ !$0.note.contains(autoNotePrefix) })
                .max(by: { $0.createdAt < $1.createdAt }) {
                // 同一天同一类型有一条还没对应到具体指标的记录（例如手动录入）：更新它并标上指标名
                untagged.amount = hit.amount
                untagged.note = untagged.note.isEmpty ? autoTag : "\(untagged.note) \(autoTag)"
            } else {
                let created = RevenueRecord(
                    amount: hit.amount,
                    type: hit.type,
                    date: day,
                    note: autoTag,
                    account: account
                )
                context.insert(created)
                revenues.append(created)
            }
            outcome.savedDescriptions.append("\(hit.label) \(Formatters.money(hit.amount))")
        }

        // MARK: 流量
        var fields: [VisiblePageMetricParser.TrafficField: VisiblePageMetricParser.TrafficHit] = [:]
        for hit in parsed.traffics where fields[hit.field] == nil {
            fields[hit.field] = hit
        }

        // 分享/使用共用一个字段：优先「使用量」（模板使用），没有时用「分享」。
        let shareOrUse = fields[.uses] ?? fields[.shares]
        // 粉丝增减：优先「新增粉丝 / 涨粉」；页面只显示粉丝总数时，记下总数并在状态里标明。
        let follower = fields[.followerGain] ?? fields[.followerTotal]

        let hasTraffic = fields[.plays] != nil || fields[.likes] != nil || fields[.comments] != nil
            || shareOrUse != nil || follower != nil

        if hasTraffic {
            let sameDay = traffics.filter {
                !$0.isSample
                    && $0.account?.uuid == account.uuid
                    && calendar.isDate($0.date, inSameDayAs: today)
            }
            let target: TrafficRecord
            if let existing = sameDay.max(by: { $0.createdAt < $1.createdAt }) {
                target = existing
            } else {
                target = TrafficRecord(plays: 0, date: today, note: autoNotePrefix + "流量", account: account)
                context.insert(target)
            }
            // 只更新这一页识别到的指标，没识别到的字段保持原值，不写 0 覆盖。
            if let hit = fields[.plays] { target.plays = hit.value }
            if let hit = fields[.likes] { target.likes = hit.value }
            if let hit = fields[.comments] { target.comments = hit.value }
            if let hit = shareOrUse { target.shares = hit.value }
            if let hit = follower { target.followersDelta = hit.value }

            for field in [VisiblePageMetricParser.TrafficField.plays, .likes, .comments] {
                if let hit = fields[field] {
                    outcome.savedDescriptions.append("\(hit.label) \(Formatters.count(hit.value))")
                }
            }
            if let hit = shareOrUse {
                outcome.savedDescriptions.append("\(hit.label) \(Formatters.count(hit.value))")
            }
            if let hit = follower {
                let suffix = hit.field == .followerTotal ? "（粉丝总数）" : ""
                outcome.savedDescriptions.append("\(hit.label) \(Formatters.count(hit.value))\(suffix)")
            }
            if let uses = fields[.uses], let shares = fields[.shares] {
                outcome.savedDescriptions.append("\(shares.label) \(Formatters.count(shares.value))（与\(uses.label)共用一栏，已记\(uses.label)）")
            }
        }

        do {
            try context.save()
        } catch {
            outcome.saveFailed = true
        }
        return outcome
    }
}
