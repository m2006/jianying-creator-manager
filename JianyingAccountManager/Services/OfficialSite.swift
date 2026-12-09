import Foundation

/// 仅使用剪映 / CapCut 中国官方站点，不使用非官方镜像。
enum OfficialSite {
    /// 剪映官方主站（`lv.ulikecam.com` 会跳转到此）
    static let homeURL = URL(string: "https://www.capcut.cn/")!

    /// 官方登录入口（仍是官方页面，由用户在网页内自行登录）
    static let loginURL = URL(string: "https://www.capcut.cn/login")!

    static let displayName = "剪映官方网页"
    static let hostAllowlist: Set<String> = [
        "www.capcut.cn",
        "capcut.cn",
        "lv.ulikecam.com",
        "www.ulikecam.com",
        "ulikecam.com"
    ]

    static func isAllowedHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        if hostAllowlist.contains(host) { return true }
        return hostAllowlist.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}
