import Foundation
import SwiftData

enum CSVExporter {
    static func exportAll(
        accounts: [Account],
        revenues: [RevenueRecord],
        traffics: [TrafficRecord]
    ) -> String {
        var lines: [String] = []
        lines.append("# 剪映模板创作者管家导出")
        lines.append("# 导出时间," + Formatters.fullDay.string(from: Date()))
        lines.append("")
        lines.append("## 账号")
        lines.append("昵称,分组,状态,备注,是否示例,创建时间")
        for a in accounts.sorted(by: { $0.nickname < $1.nickname }) {
            lines.append([
                csv(a.nickname),
                csv(a.groupName),
                csv(a.status.label),
                csv(a.note),
                a.isSample ? "是" : "否",
                Formatters.fullDay.string(from: a.createdAt)
            ].joined(separator: ","))
        }
        lines.append("")
        lines.append("")
        lines.append("## 模板")
        lines.append("模板,所属账号,备注,是否示例")
        let templates = accounts.flatMap { $0.templates }.sorted { $0.name < $1.name }
        for t in templates {
            lines.append([
                csv(t.name),
                csv(t.account?.nickname ?? ""),
                csv(t.note),
                t.isSample ? "是" : "否"
            ].joined(separator: ","))
        }
        lines.append("")
        lines.append("## 收益")
        lines.append("账号,模板,日期,类型,金额,备注,是否示例")
        for r in revenues.sorted(by: { $0.date > $1.date }) {
            lines.append([
                csv(r.account?.nickname ?? ""),
                csv(r.template?.name ?? ""),
                Formatters.fullDay.string(from: r.date),
                csv(r.type.label),
                String(format: "%.2f", r.amount),
                csv(r.note),
                r.isSample ? "是" : "否"
            ].joined(separator: ","))
        }
        lines.append("")
        lines.append("## 流量")
        lines.append("账号,模板,日期,播放,点赞,评论,分享,粉丝增减,备注,是否示例")
        for t in traffics.sorted(by: { $0.date > $1.date }) {
            lines.append([
                csv(t.account?.nickname ?? ""),
                csv(t.template?.name ?? ""),
                Formatters.fullDay.string(from: t.date),
                "\(t.plays)",
                "\(t.likes)",
                "\(t.comments)",
                "\(t.shares)",
                "\(t.followersDelta)",
                csv(t.note),
                t.isSample ? "是" : "否"
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    private static func csv(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
