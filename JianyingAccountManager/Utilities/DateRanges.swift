import Foundation

enum DateRangePreset: String, CaseIterable, Identifiable {
    case today
    case week
    case month
    case thirtyDays
    case all

    var id: String { rawValue }

    var label: String {
        switch self {
        case .today: return "今日"
        case .week: return "本周"
        case .month: return "本月"
        case .thirtyDays: return "30天"
        case .all: return "全部"
        }
    }

    func interval(now: Date = Date(), calendar: Calendar = .current) -> DateInterval {
        switch self {
        case .today:
            let start = calendar.startOfDay(for: now)
            return DateInterval(start: start, end: now)
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start
                ?? calendar.startOfDay(for: now)
            return DateInterval(start: start, end: now)
        case .month:
            let start = calendar.dateInterval(of: .month, for: now)?.start
                ?? calendar.startOfDay(for: now)
            return DateInterval(start: start, end: now)
        case .thirtyDays:
            let start = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now))
                ?? calendar.startOfDay(for: now)
            return DateInterval(start: start, end: now)
        case .all:
            return DateInterval(start: Date.distantPast, end: now)
        }
    }
}
