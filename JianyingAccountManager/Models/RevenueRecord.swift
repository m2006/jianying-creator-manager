import Foundation
import SwiftData

enum RevenueType: String, Codable, CaseIterable, Identifiable {
    case templateShare = "template_share"
    case incentive = "incentive"
    case tip = "tip"
    case brandDeal = "brand_deal"
    case other = "other"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .templateShare: return "模板分成"
        case .incentive: return "创作激励"
        case .tip: return "打赏"
        case .brandDeal: return "商单/合作"
        case .other: return "其他"
        }
    }
}

@Model
final class RevenueRecord {
    var uuid: UUID
    var amount: Double
    var typeRaw: String
    var date: Date
    var note: String
    var createdAt: Date
    var isSample: Bool
    var account: Account?
    var template: TemplateItem?

    var type: RevenueType {
        get { RevenueType(rawValue: typeRaw) ?? .other }
        set { typeRaw = newValue.rawValue }
    }

    init(
        amount: Double,
        type: RevenueType,
        date: Date,
        note: String = "",
        account: Account? = nil,
        isSample: Bool = false,
        template: TemplateItem? = nil
    ) {
        self.uuid = UUID()
        self.amount = amount
        self.typeRaw = type.rawValue
        self.date = date
        self.note = note
        self.createdAt = Date()
        self.isSample = isSample
        self.account = account
        self.template = template
    }
}
