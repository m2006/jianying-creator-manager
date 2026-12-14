import SwiftUI
import UIKit

enum AppTab: Hashable {
    case overview
    case accounts
    case templates
    case revenue
    case traffic
}

struct MainTabView: View {
    @State private var tab: AppTab = .overview

    var body: some View {
        TabView(selection: $tab) {
            OverviewView()
                .tabItem { Label("概览", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.overview)

            AccountsView()
                .tabItem { Label("账号", systemImage: "person.2.fill") }
                .tag(AppTab.accounts)

            TemplatesView()
                .tabItem { Label("模板", systemImage: "rectangle.stack.fill") }
                .tag(AppTab.templates)

            RevenueView()
                .tabItem { Label("收益", systemImage: "yensign.circle.fill") }
                .tag(AppTab.revenue)

            TrafficView()
                .tabItem { Label("流量", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.traffic)
        }
        .tint(.accentColor)
    }
}
