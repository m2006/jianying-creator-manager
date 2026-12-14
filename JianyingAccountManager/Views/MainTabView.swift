import SwiftUI
import UIKit

enum AppTab: Hashable {
    case overview
    case accounts
    case login
    case revenue
    case traffic
}

struct MainTabView: View {
    @State private var tab: AppTab = .overview

    var body: some View {
        TabView(selection: $tab) {
            OverviewView()
                .tabItem { Label("总览", systemImage: "chart.pie.fill") }
                .tag(AppTab.overview)

            AccountsView()
                .tabItem { Label("账号", systemImage: "person.2.fill") }
                .tag(AppTab.accounts)

            AccountWebSessionView()
                .tabItem { Label("扫码登录", systemImage: "qrcode") }
                .tag(AppTab.login)

            RevenueView()
                .tabItem { Label("收益", systemImage: "yensign.circle.fill") }
                .tag(AppTab.revenue)

            TrafficView()
                .tabItem { Label("流量", systemImage: "waveform.path.ecg") }
                .tag(AppTab.traffic)
        }
        .tint(.cyan)
        .onAppear {
            configureLegacyTabBarIfNeeded()
        }
    }

    /// iOS 26 的系统 Tab 栏本身就是液态玻璃。
    /// 自定义 `UITabBarAppearance` 会盖住系统玻璃（Apple：去掉栏背景自定义）。
    /// 仅在 iOS 17–25 使用超薄材质近似。
    private func configureLegacyTabBarIfNeeded() {
        if #available(iOS 26.0, *) {
            return
        }
        let appearance = UITabBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        appearance.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.15)

        let normal = appearance.stackedLayoutAppearance.normal
        normal.iconColor = UIColor.secondaryLabel
        normal.titleTextAttributes = [.foregroundColor: UIColor.secondaryLabel]

        let selected = appearance.stackedLayoutAppearance.selected
        selected.iconColor = UIColor.systemCyan
        selected.titleTextAttributes = [.foregroundColor: UIColor.systemCyan]

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
        UITabBar.appearance().isTranslucent = true
    }
}
