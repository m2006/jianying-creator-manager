import Foundation
import SwiftData

enum SampleDataSeeder {
    static let markerNicknamePrefix = "【示例】"

    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<Account>(
            predicate: #Predicate { $0.isSample == true }
        )
        let existing = (try? context.fetch(descriptor)) ?? []
        guard existing.isEmpty else { return }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        let a1 = Account(
            nickname: "【示例】竖屏转场模板",
            groupName: "转场模板",
            status: .active,
            note: "示例账号，可在设置中清除",
            isSample: true
        )
        let a2 = Account(
            nickname: "【示例】婚礼模板铺",
            groupName: "婚礼模板",
            status: .active,
            note: "示例账号",
            isSample: true
        )
        let a3 = Account(
            nickname: "【示例】暂停中的模板号",
            groupName: "备用",
            status: .paused,
            note: "示例：暂停状态",
            isSample: true
        )
        context.insert(a1)
        context.insert(a2)
        context.insert(a3)

        let revenueSpecs: [(Account, Int, Double, RevenueType)] = [
            (a1, 0, 128.5, .templateShare),
            (a1, 1, 86.0, .incentive),
            (a1, 3, 320.0, .brandDeal),
            (a1, 5, 54.2, .templateShare),
            (a1, 8, 210.0, .tip),
            (a2, 0, 45.0, .templateShare),
            (a2, 2, 67.8, .incentive),
            (a2, 4, 150.0, .brandDeal),
            (a2, 7, 33.0, .templateShare),
            (a2, 10, 90.0, .other),
        ]
        for (account, daysAgo, amount, type) in revenueSpecs {
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            context.insert(RevenueRecord(
                amount: amount,
                type: type,
                date: date,
                note: "示例数据",
                account: account,
                isSample: true
            ))
        }

        for account in [a1, a2] {
            for daysAgo in 0..<14 {
                let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
                let base = account.uuid == a1.uuid ? 12000 : 6000
                let plays = base + Int.random(in: 0...8000) - daysAgo * 200
                context.insert(TrafficRecord(
                    plays: max(plays, 500),
                    likes: Int(Double(plays) * Double.random(in: 0.03...0.08)),
                    comments: Int(Double(plays) * Double.random(in: 0.002...0.01)),
                    shares: Int(Double(plays) * Double.random(in: 0.001...0.005)),
                    followersDelta: Int.random(in: -5...40),
                    date: date,
                    note: "示例数据",
                    account: account,
                    isSample: true
                ))
            }
        }

        try? context.save()
    }

    @MainActor
    static func clearSamples(context: ModelContext) {
        let accounts = (try? context.fetch(FetchDescriptor<Account>(
            predicate: #Predicate { $0.isSample == true }
        ))) ?? []
        for a in accounts { context.delete(a) }

        let revenues = (try? context.fetch(FetchDescriptor<RevenueRecord>(
            predicate: #Predicate { $0.isSample == true }
        ))) ?? []
        for r in revenues { context.delete(r) }

        let traffics = (try? context.fetch(FetchDescriptor<TrafficRecord>(
            predicate: #Predicate { $0.isSample == true }
        ))) ?? []
        for t in traffics { context.delete(t) }

        try? context.save()
    }
}
