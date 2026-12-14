import Foundation
import SwiftData

enum AccountStatus: String, Codable, CaseIterable, Identifiable {
    case active = "active"
    case paused = "paused"
    case archived = "archived"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .active: return "运营中"
        case .paused: return "暂停"
        case .archived: return "已归档"
        }
    }
}

@Model
final class Account {
    var uuid: UUID
    var nickname: String
    var groupName: String
    var statusRaw: String
    var note: String
    var createdAt: Date
    var updatedAt: Date
    var isSample: Bool

    @Relationship(deleteRule: .cascade, inverse: \RevenueRecord.account)
    var revenues: [RevenueRecord] = []

    @Relationship(deleteRule: .cascade, inverse: \TrafficRecord.account)
    var traffics: [TrafficRecord] = []

    @Relationship(deleteRule: .cascade, inverse: \TemplateItem.account)
    var templates: [TemplateItem] = []

    var status: AccountStatus {
        get { AccountStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    init(
        nickname: String,
        groupName: String = "默认",
        status: AccountStatus = .active,
        note: String = "",
        isSample: Bool = false
    ) {
        self.uuid = UUID()
        self.nickname = nickname
        self.groupName = groupName
        self.statusRaw = status.rawValue
        self.note = note
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isSample = isSample
    }
}
