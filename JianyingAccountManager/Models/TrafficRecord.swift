import Foundation
import SwiftData

@Model
final class TrafficRecord {
    var uuid: UUID
    var plays: Int
    var likes: Int
    var comments: Int
    var shares: Int
    var followersDelta: Int
    var date: Date
    var note: String
    var createdAt: Date
    var isSample: Bool
    var account: Account?
    var template: TemplateItem?

    init(
        plays: Int,
        likes: Int = 0,
        comments: Int = 0,
        shares: Int = 0,
        followersDelta: Int = 0,
        date: Date,
        note: String = "",
        account: Account? = nil,
        isSample: Bool = false,
        template: TemplateItem? = nil
    ) {
        self.uuid = UUID()
        self.plays = plays
        self.likes = likes
        self.comments = comments
        self.shares = shares
        self.followersDelta = followersDelta
        self.date = date
        self.note = note
        self.createdAt = Date()
        self.isSample = isSample
        self.account = account
        self.template = template
    }
}
