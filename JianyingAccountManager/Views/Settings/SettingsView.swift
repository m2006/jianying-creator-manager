import SwiftUI
import UIKit
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var accounts: [Account]
    @Query private var revenues: [RevenueRecord]
    @Query private var traffics: [TrafficRecord]

    @State private var shareItem: ShareCSV?
    @State private var confirmClearSamples = false
    @State private var toast: String?

    private var sampleCount: Int {
        accounts.filter(\.isSample).count
            + revenues.filter(\.isSample).count
            + traffics.filter(\.isSample).count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                List {
                    Section("数据") {
                        LabeledContent("账号", value: "\(accounts.count)")
                        LabeledContent("收益记录", value: "\(revenues.count)")
                        LabeledContent("流量记录", value: "\(traffics.count)")
                        Button {
                            prepareExport()
                        } label: {
                            Label("导出 CSV", systemImage: "square.and.arrow.up")
                        }
                    }
                    .listRowBackground(GlassRowBackground(cornerRadius: 12))

                    Section("官方网页") {
                        LabeledContent("站点", value: OfficialSite.displayName)
                        Text(OfficialSite.homeURL.absoluteString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("「官方登录」使用 WKWebView 加载官方页面；每个本地账号对应独立的 WKWebsiteDataStore（iOS 17+）。不会注入脚本读取收益/流量，也不会调用非官方接口。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(GlassRowBackground(cornerRadius: 12))

                    Section("界面") {
                        Text("iOS 26 使用系统原生液态玻璃：卡片、列表行和账号切换条调用 glassEffect，总览统计卡片放在 GlassEffectContainer 中，按钮使用 glass / glassProminent。系统 Tab 栏和导航栏在用 iOS 26 SDK 打包时也是液态玻璃，因此不再覆盖它们的背景。iOS 17–25 运行时回退为 Material 近似。部署目标仍为 iOS 17。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(GlassRowBackground(cornerRadius: 12))

                    Section("示例数据") {
                        LabeledContent("示例条目", value: "\(sampleCount)")
                        Button(role: .destructive) {
                            confirmClearSamples = true
                        } label: {
                            Label("清除全部示例数据", systemImage: "trash")
                        }
                        .disabled(sampleCount == 0)
                    }
                    .listRowBackground(GlassRowBackground(cornerRadius: 12))

                    Section("关于") {
                        LabeledContent("应用", value: "剪映模板创作者管家")
                        LabeledContent("版本", value: "1.1.0")
                        Text("本地工具：多账号管理剪映模板创作者。可在官方网页中自行登录并保持分账号会话；收益与流量由你手动录入。与字节跳动 / 剪映官方无关。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(GlassRowBackground(cornerRadius: 12))

                    if let toast {
                        Section {
                            Text(toast).foregroundStyle(.green)
                        }
                        .listRowBackground(GlassRowBackground(cornerRadius: 12))
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("设置")
            .compatibleGlassToolbar()
            .confirmationDialog("清除示例数据？", isPresented: $confirmClearSamples, titleVisibility: .visible) {
                Button("清除", role: .destructive) {
                    SampleDataSeeder.clearSamples(context: modelContext)
                    toast = "已清除示例数据"
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只会删除标记为「示例」的账号与记录，你自己录入的数据会保留。")
            }
            .sheet(item: $shareItem) { item in
                ActivityShareView(items: [item.url])
            }
        }
    }

    private func prepareExport() {
        let text = CSVExporter.exportAll(
            accounts: accounts,
            revenues: revenues,
            traffics: traffics
        )
        let name = "剪映模板创作者数据-\(Formatters.fullDay.string(from: Date())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            shareItem = ShareCSV(url: url)
            toast = nil
        } catch {
            toast = "导出失败：\(error.localizedDescription)"
        }
    }
}

struct ShareCSV: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityShareView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
