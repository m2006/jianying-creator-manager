import SwiftUI
import SwiftData

@main
struct JianyingAccountManagerApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Account.self,
            TemplateItem.self,
            RevenueRecord.self,
            TrafficRecord.self
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("无法创建 SwiftData 容器: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
