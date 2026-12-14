# 剪映模板创作者管家

原生 iOS（SwiftUI + SwiftData + WKWebView）本地工具：管理多个**剪映模板创作者**账号，前台用原生二维码界面扫码登录，后台通过不可见的官方会话读取官方页面上已经显示出来的收益与流量并记到本地图表（也可以手动补充）。

> - **原生扫码登录**：前台只显示原生 SwiftUI 二维码卡片；后台用不可见的 WKWebView 打开 [剪映官方站](https://www.capcut.cn/) 并提取官方登录二维码，用另一台手机上的剪映 / 抖音 App 扫码确认。  
> - **分账号会话**：每个本地账号使用独立的 `WKWebsiteDataStore(forIdentifier:)`（iOS 17+），Cookie 互不共享。  
> - **自动记下可见数字**：页面加载完成后，读取当前文档的可见文字（document.body.innerText），识别收益和流量并写入本地 SwiftData。不调用非官方接口，不拦截网络请求，不读取 Cookie / token，不保存平台密码。网页版如果本身不显示这些数字，就读不到。

## 功能

- **扫码登录**：总览页左上角、账号页右上角及账号详情页入口；前台是原生 SwiftUI 二维码界面，后台不可见地加载官方登录页并提取官方二维码，用另一台手机上的剪映 / 抖音 App 扫码确认。可刷新二维码、清除登录态；账号切换器切换独立会话
- **账号**：添加 / 编辑 / 归档；昵称、分组、状态、备注；账号详情展示收益、流量、模板与趋势
- **模板**：管理每个账号下的模板，查看单个模板的收益、播放、使用/分享、点赞趋势和记录
- **数据分析**：总览展示收益、播放、点赞、粉丝净增、账号表现排行和模板表现排行；支持时间范围筛选
- **收益**：按账号与日期录入金额与类型；汇总与对比（本地）
- **流量**：按日记录播放 / 点赞 / 评论 / 分享 / 粉丝增减；趋势图（本地）
- **总览**：区间汇总与排行
- **导出**：设置页导出 CSV
- **界面**：iOS 26 原生液态玻璃。卡片、列表行、账号切换条使用 SwiftUI `glassEffect`，总览统计卡片包在 `GlassEffectContainer` 里，空状态按钮使用 `.glassProminent`。系统 Tab 栏 / 导航栏不再被自定义材质背景覆盖。iOS 17–25 运行时用 `#available(iOS 26, *)` 回退到 Material 近似。打包工作流优先选择 macos-15 上最新的 **Xcode 26+**（例如 `/Applications/Xcode_26.3.app`，iOS 26 SDK），没有 26+ 时才回退 `/Applications/Xcode.app`（Xcode 16.4 / iOS 18.5 SDK，无法编译 `glassEffect`）。

最低系统：**iOS 17+**

## 工程结构

```
jianying-account-manager/
  project.yml
  JianyingAccountManager/
    Theme/GlassStyle.swift
    Views/Web/OfficialWebView.swift
    Views/Web/AccountWebSessionView.swift
    ...
  .github/workflows/build-ipa.yml
```

## 本机（Mac）打开

```bash
brew install xcodegen
cd jianying-account-manager
xcodegen generate
open JianyingAccountManager.xcodeproj
```

## 用 GitHub Actions 打未签名 IPA

私有仓库示例：`https://github.com/m2006/jianying-creator-manager`

1. 将本目录源码推到该仓库（或任意 GitHub 仓库）
2. **Actions → Build Unsigned IPA → Run workflow**
3. 下载 artifact：`jianying-creator-manager-unsigned-ipa`
4. 用手机自签工具签名安装

## 说明

剪映为字节跳动产品商标，本工具为第三方本地管理辅助，与官方无关。

## 参考的开源实现

二维码提取/候选框筛选、登录按钮自动点击、二维码过期刷新、登录后自动查找并记住数据页等思路参考了以下公开项目的实现方式（按各自许可证使用，本项目为独立 Swift 实现）：

- [xiaopu-ai/dsh-plugin-media](https://github.com/xiaopu-ai/dsh-plugin-media)：无头浏览器扫码登录、二维码区域筛选与轮询、平台数据读取
- [yuan71058/Tiktok-QR-code-login](https://github.com/yuan71058/Tiktok-QR-code-login)：抖音网页版二维码登录流程与状态机
- [yijianguanzhu/douyin-qrcode-login](https://github.com/yijianguanzhu/douyin-qrcode-login)：抖音二维码登录接口流程
