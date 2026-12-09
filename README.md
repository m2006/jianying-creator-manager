# 剪映模板创作者管家

原生 iOS（SwiftUI + SwiftData）本地工具：聚合管理多个**剪映模板创作者**账号的收益与流量。

> 数据全部由你在剪映创作者后台查看后，**手动录入**或导出 CSV 备份。  
> **不会登录剪映，不会调用非官方接口，不保存平台密码。**

## 功能

- **账号**：添加 / 编辑 / 归档；昵称、分组、状态、备注
- **收益**：按账号与日期录入金额与类型（模板分成、创作激励、打赏、商单等）；汇总与按账号对比
- **流量**：按日记录播放 / 点赞 / 评论 / 分享 / 粉丝增减；趋势图
- **总览**：今日 / 本周 / 本月收益与流量、账号排行
- **导出**：设置页导出 CSV
- **示例数据**：首次打开自动写入【示例】数据，可在设置中清除

最低系统：**iOS 17+**

## 工程结构

```
jianying-account-manager/
  project.yml                 # XcodeGen 工程描述
  JianyingAccountManager/     # SwiftUI 源码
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

本仓库已带 workflow。把工程推到任意 GitHub 仓库后：

1. 打开仓库 **Actions → Build Unsigned IPA → Run workflow**
2. 等待 macOS runner 完成
3. 在该次运行页下载 artifact：`jianying-creator-manager-unsigned-ipa`
4. 用你手机上的**自签工具**对 IPA 签名后安装

要点：

- `CODE_SIGNING_ALLOWED=NO`，产出**未签名** IPA
- 公开仓库使用 GitHub 自带 macOS 分钟额度通常免费；私有仓会消耗额度
- Linux / 本环境无法本地编译 iOS，**当前并未附带现成 IPA**

### 手动等价命令（在 macOS + Xcode 上）

```bash
xcodegen generate
xcodebuild \
  -project JianyingAccountManager.xcodeproj \
  -scheme JianyingAccountManager \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build
mkdir -p build/Payload
cp -R build/DerivedData/Build/Products/Release-iphoneos/*.app build/Payload/
cd build && zip -r 剪映模板创作者管家-unsigned.ipa Payload
```

## 参考项目（仅信息架构 / 图表，无爬取逻辑）

- [hatimhtm/adpulse-ios](https://github.com/hatimhtm/adpulse-ios) — SwiftUI + Swift Charts + SwiftData 分析看板
- [algebra2boy/EasiCash](https://github.com/algebra2boy/EasiCash) — Tab 式收益 / 分析本地应用
- [Kolomaster68/mint-leaf](https://github.com/Kolomaster68/mint-leaf) — 多账号 + SwiftData + CSV
- [imflawlezz/purseful-ios](https://github.com/imflawlezz/purseful-ios) — 纯本地记账与导出

## 许可

供个人学习与自用。剪映为字节跳动产品商标，本工具为第三方本地管理辅助，与官方无关。
