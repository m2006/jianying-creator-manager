import Foundation

/// 从官方网页「已经显示出来的可见文字」（`document.body.innerText`）里，
/// 按中文标签找出收益金额和流量数字。只做纯文本解析，不访问网络、不读取 Cookie。
enum VisiblePageMetricParser {

    enum TrafficField: String, CaseIterable {
        case plays
        case uses
        case likes
        case comments
        case shares
        case followerGain
        case followerTotal
    }

    struct RevenueHit: Equatable {
        /// 页面上的原始标签，例如「累计收益」
        let label: String
        /// 归一后的指标名，用于同一天去重，例如「累计收益」
        let metricKey: String
        let type: RevenueType
        let amount: Double
        /// 昨日收益为 -1，其余为 0
        let dayOffset: Int
    }

    struct TrafficHit: Equatable {
        let label: String
        let field: TrafficField
        let value: Int
    }

    struct Result: Equatable {
        var revenues: [RevenueHit] = []
        var traffics: [TrafficHit] = []

        var isEmpty: Bool { revenues.isEmpty && traffics.isEmpty }
    }

    private enum Group {
        case revenue(type: RevenueType, key: String, dayOffset: Int)
        case traffic(TrafficField)
    }

    private struct LabelSpec {
        let text: String
        let group: Group
    }

    // 顺序无关：匹配时按标签长度从长到短，避免「收益」抢先匹配「累计收益」。
    private static let specs: [LabelSpec] = {
        let revenue: [(String, RevenueType, String, Int)] = [
            ("模板分成收益", .templateShare, "模板分成", 0),
            ("模板收益", .templateShare, "模板分成", 0),
            ("模板分成", .templateShare, "模板分成", 0),
            ("创作激励收益", .incentive, "创作激励", 0),
            ("创作激励", .incentive, "创作激励", 0),
            ("激励收益", .incentive, "创作激励", 0),
            ("打赏收益", .tip, "打赏", 0),
            ("打赏收入", .tip, "打赏", 0),
            ("打赏", .tip, "打赏", 0),
            ("商单收益", .brandDeal, "商单/合作", 0),
            ("合作收益", .brandDeal, "商单/合作", 0),
            ("商单", .brandDeal, "商单/合作", 0),
            ("本月收益", .other, "本月收益", 0),
            ("本月收入", .other, "本月收益", 0),
            ("近7日收益", .other, "近7日收益", 0),
            ("近七日收益", .other, "近7日收益", 0),
            ("7日收益", .other, "近7日收益", 0),
            ("昨日收益", .other, "昨日收益", -1),
            ("昨日收入", .other, "昨日收益", -1),
            ("今日收益", .other, "今日收益", 0),
            ("今日收入", .other, "今日收益", 0),
            ("预估收益", .other, "预估收益", 0),
            ("预计收益", .other, "预估收益", 0),
            ("累计收益", .other, "累计收益", 0),
            ("累计收入", .other, "累计收益", 0),
            ("总收益", .other, "累计收益", 0),
            ("总收入", .other, "累计收益", 0),
            ("收益金额", .other, "收益", 0),
            ("收入金额", .other, "收益", 0),
            ("收益", .other, "收益", 0),
            ("收入", .other, "收益", 0)
        ]
        let traffic: [(String, TrafficField)] = [
            ("总播放量", .plays), ("累计播放量", .plays), ("累计播放", .plays),
            ("播放量", .plays), ("播放次数", .plays), ("播放数", .plays), ("播放", .plays),
            ("模板使用量", .uses), ("使用量", .uses), ("使用次数", .uses),
            ("点赞量", .likes), ("点赞数", .likes), ("点赞", .likes),
            ("评论量", .comments), ("评论数", .comments), ("评论", .comments),
            ("分享量", .shares), ("分享数", .shares), ("分享次数", .shares), ("分享", .shares),
            ("新增粉丝", .followerGain), ("粉丝增长", .followerGain), ("净增粉丝", .followerGain),
            ("涨粉数", .followerGain), ("涨粉", .followerGain),
            ("粉丝数", .followerTotal), ("粉丝总量", .followerTotal), ("粉丝", .followerTotal)
        ]
        var all: [LabelSpec] = revenue.map {
            LabelSpec(text: $0.0, group: .revenue(type: $0.1, key: $0.2, dayOffset: $0.3))
        }
        all += traffic.map { LabelSpec(text: $0.0, group: .traffic($0.1)) }
        return all.sorted { $0.text.count > $1.text.count }
    }()

    private static let labelRegex: NSRegularExpression = {
        let alt = specs.map { NSRegularExpression.escapedPattern(for: $0.text) }.joined(separator: "|")
        return try! NSRegularExpression(pattern: alt)
    }()

    /// 数字 + 可选单位（万 / 亿 / w / W）
    private static let numberRegex = try! NSRegularExpression(
        pattern: #"([-+]?\d[\d,]*(?:\.\d+)?)\s*([万亿wW]?)"#
    )

    private struct Span {
        let start: Int
        let end: Int
    }

    private struct LabelHit {
        let span: Span
        let spec: LabelSpec
    }

    private struct NumberHit {
        /// 整个「数字+单位」
        let span: Span
        let value: Double
    }

    static func parse(_ rawText: String) -> Result {
        let text = normalize(rawText)
        var result = Result()
        var seenRevenue = Set<String>()
        var seenTraffic = Set<TrafficField>()

        let lines = text.components(separatedBy: "\n").map {
            $0.trimmingCharacters(in: .whitespaces)
        }

        func accept(label: LabelHit, number: NumberHit) {
            switch label.spec.group {
            case let .revenue(type, key, dayOffset):
                let dedupe = "\(type.rawValue)|\(key)"
                guard !seenRevenue.contains(dedupe) else { return }
                seenRevenue.insert(dedupe)
                result.revenues.append(RevenueHit(
                    label: label.spec.text,
                    metricKey: key,
                    type: type,
                    amount: number.value,
                    dayOffset: dayOffset
                ))
            case let .traffic(field):
                guard !seenTraffic.contains(field) else { return }
                seenTraffic.insert(field)
                let rounded = number.value.rounded()
                guard rounded.isFinite, abs(rounded) < 9.0e15 else { return }
                result.traffics.append(TrafficHit(
                    label: label.spec.text,
                    field: field,
                    value: Int(rounded)
                ))
            }
        }

        for (index, line) in lines.enumerated() {
            let ns = line as NSString
            let labels = labelHits(in: ns)
            guard !labels.isEmpty else { continue }
            let numbers = numberHits(in: ns)

            var usedNumbers = Set<Int>()
            var assignedLabels = Set<Int>()

            // 同一行里是「数字 标签 数字 标签」的排列时，优先把数字配给它后面的标签。
            let preferBefore = isNumberLabelAlternation(labels: labels, numbers: numbers)

            func afterPass() {
                for (j, label) in labels.enumerated() where !assignedLabels.contains(j) {
                    let limit = j + 1 < labels.count ? labels[j + 1].span.start : ns.length
                    for (k, number) in numbers.enumerated() where !usedNumbers.contains(k) {
                        if number.span.start >= label.span.end && number.span.start < limit {
                            accept(label: label, number: number)
                            usedNumbers.insert(k)
                            assignedLabels.insert(j)
                            break
                        }
                    }
                }
            }

            func beforePass() {
                for (j, label) in labels.enumerated() where !assignedLabels.contains(j) {
                    let prevEnd = j > 0 ? labels[j - 1].span.end : 0
                    var best: Int?
                    for (k, number) in numbers.enumerated() where !usedNumbers.contains(k) {
                        if number.span.end <= label.span.start && number.span.start >= prevEnd {
                            best = k
                        }
                    }
                    if let best {
                        accept(label: label, number: numbers[best])
                        usedNumbers.insert(best)
                        assignedLabels.insert(j)
                    }
                }
            }

            if preferBefore {
                beforePass()
                afterPass()
            } else {
                afterPass()
                beforePass()
            }

            func unassigned() -> [Int] {
                labels.indices.filter { !assignedLabels.contains($0) }
            }

            // 标签单独一行：下一行只有数字（中间没有空行）
            var pending = unassigned()
            if pending.count == 1, index + 1 < lines.count,
               let next = numberOnlyLine(lines[index + 1]) {
                accept(label: labels[pending[0]], number: next[0])
                assignedLabels.insert(pending[0])
            }

            // 标签单独一行：上一行只有数字（中间没有空行）
            pending = unassigned()
            if pending.count == 1, index > 0,
               let prev = numberOnlyLine(lines[index - 1]) {
                accept(label: labels[pending[0]], number: prev[prev.count - 1])
                assignedLabels.insert(pending[0])
            }

            // 表头行：一行全是标签，下一行是同样个数的数字
            pending = unassigned()
            if pending.count > 1, pending.count == labels.count, index + 1 < lines.count,
               let next = numberOnlyLine(lines[index + 1]), next.count == labels.count {
                for (j, number) in next.enumerated() {
                    accept(label: labels[j], number: number)
                }
            }
        }

        return result
    }

    // MARK: - Helpers

    private static func normalize(_ text: String) -> String {
        var t = text
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{3000}", with: " ")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let fullwidth = Array("０１２３４５６７８９，．％＋－")
        let halfwidth = Array("0123456789,.%+-")
        for (f, h) in zip(fullwidth, halfwidth) {
            t = t.replacingOccurrences(of: String(f), with: String(h))
        }
        return t
    }

    private static func labelHits(in ns: NSString) -> [LabelHit] {
        var hits: [LabelHit] = []
        let full = NSRange(location: 0, length: ns.length)
        for match in labelRegex.matches(in: ns as String, range: full) {
            let span = Span(start: match.range.location, end: match.range.location + match.range.length)
            if hits.contains(where: { !(span.end <= $0.span.start || span.start >= $0.span.end) }) {
                continue
            }
            let text = ns.substring(with: match.range)
            guard let spec = specs.first(where: { $0.text == text }) else { continue }
            hits.append(LabelHit(span: span, spec: spec))
        }
        return hits.sorted { $0.span.start < $1.span.start }
    }

    private static func numberHits(in ns: NSString) -> [NumberHit] {
        var hits: [NumberHit] = []
        let full = NSRange(location: 0, length: ns.length)
        for match in numberRegex.matches(in: ns as String, range: full) {
            let numberRange = match.range(at: 1)
            let unitRange = match.range(at: 2)
            let start = numberRange.location
            let end = unitRange.location != NSNotFound ? unitRange.location + unitRange.length : numberRange.location + numberRange.length

            // 日期 / 时间片段：2026-12-08、12:30
            let next = substring(ns, from: end, length: 2)
            if next.count == 2, let first = next.first, "-/".contains(first),
               let second = next.dropFirst().first, second.isNumber {
                continue
            }
            if let c = substring(ns, from: end, length: 1).first, "%:".contains(c) {
                continue
            }
            if start > 0, let prev = substring(ns, from: start - 1, length: 1).first {
                if "-/:.".contains(prev) || prev.isNumber { continue }
            }

            let numberText = ns.substring(with: numberRange).replacingOccurrences(of: ",", with: "")
            guard var value = Double(numberText) else { continue }
            if unitRange.location != NSNotFound, unitRange.length > 0 {
                switch ns.substring(with: unitRange) {
                case "万", "w", "W": value *= 10_000
                case "亿": value *= 100_000_000
                default: break
                }
            }
            hits.append(NumberHit(span: Span(start: start, end: end), value: value))
        }
        return hits
    }

    private static func substring(_ ns: NSString, from location: Int, length: Int) -> String {
        guard location >= 0, location < ns.length else { return "" }
        let len = min(length, ns.length - location)
        return ns.substring(with: NSRange(location: location, length: len))
    }

    /// 这一行没有任何标签、但有数字。空行返回 nil。
    private static func numberOnlyLine(_ line: String) -> [NumberHit]? {
        guard !line.isEmpty else { return nil }
        let ns = line as NSString
        guard labelHits(in: ns).isEmpty else { return nil }
        let numbers = numberHits(in: ns)
        return numbers.isEmpty ? nil : numbers
    }

    private static func isNumberLabelAlternation(labels: [LabelHit], numbers: [NumberHit]) -> Bool {
        enum Kind { case label, number }
        var tokens: [(Int, Kind)] = labels.map { ($0.span.start, .label) }
        tokens += numbers.map { ($0.span.start, .number) }
        tokens.sort { $0.0 < $1.0 }
        guard tokens.count >= 2 else { return false }
        for (idx, token) in tokens.enumerated() {
            let expected: Kind = idx % 2 == 0 ? .number : .label
            if token.1 != expected { return false }
        }
        return true
    }
}
