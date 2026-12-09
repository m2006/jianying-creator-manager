# 如何打出未签名 IPA

源码已按「官方网页登录 + iOS 26 原生液态玻璃」更新。本机构建环境是 Linux，无法本地跑 Xcode；请用 GitHub Actions。

## 推荐：推到已有私有仓再跑 Actions

仓库：`https://github.com/m2006/jianying-creator-manager`

1. 把 `/workspace/jianying-account-manager` 内容推上去（不要用本执行器直接 push / 浏览器）
2. GitHub → Actions → **Build Unsigned IPA** → **Run workflow**
3. 下载 artifact `jianying-creator-manager-unsigned-ipa`
4. 用手机自签工具签名安装

Workflow：安装 XcodeGen → 生成 `.xcodeproj` → `xcodebuild`（`CODE_SIGNING_ALLOWED=NO`，`iphoneos`）→ IPA。

Xcode 选择：Select Xcode 步骤优先使用 `/Applications` 下最新的 `Xcode_26*.app` 或更新的 26+ 版本（macos-15 上例如 `/Applications/Xcode_26.3.app`，带 iOS 26 SDK），这样可以编译 `glassEffect`、`GlassEffectContainer` 和玻璃按钮样式。只有找不到 26+ 时才回退到 `/Applications/Xcode.app`（Xcode 16.4，iphoneos SDK 18.5），那种情况下原生液态玻璃 API 无法编译。

仍是未签名的 iphoneos 设备构建（`CODE_SIGNING_ALLOWED=NO`）。最低系统 iOS 17；在 iOS 26 上显示原生液态玻璃，在 iOS 17–25 上显示 Material 回退。
