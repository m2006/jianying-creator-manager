import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            OverviewView()
                .tabItem { Label("总览", systemImage: "chart.pie.fill") }
            AccountsView()
                .tabItem { Label("账号", systemImage: "person.2.fill") }
            RevenueView()
                .tabItem { Label("收益", systemImage: "yensign.circle.fill") }
            TrafficView()
                .tabItem { Label("流量", systemImage: "waveform.path.ecg") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
    }
}
