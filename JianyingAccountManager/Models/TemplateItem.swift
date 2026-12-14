import Foundation
import SwiftData

@Model
final class TemplateItem {
    var uuid: UUID
    var name: String
    var note: String
    var createdAt: Date
    var updatedAt: Date
    var isSample: Bool
    var account: Account?

    @Relationship(deleteRule: .nullify, inverse: \RevenueRecord.template)
    var revenues: [RevenueRecord] = []

    @Relationship(deleteRule: .nullify, inverse: \TrafficRecord.template)
    var traffics: [TrafficRecord] = []

    init(
        name: String,
        note: String = "",
        account: Account? = nil,
        isSample: Bool = false
    ) {
        self.uuid = UUID()
        self.name = name
        self.note = note
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isSample = isSample
        self.account = account
    }
}
