# 如何打出未签名 IPA

当前仓库**尚未**包含 IPA（本机构建环境是 Linux，无法运行 Xcode）。

## 推荐：GitHub Actions

1. 新建一个空的 GitHub 仓库（可用公开仓以节省 macOS 分钟额度）
2. 把本目录内容推上去：
   ```bash
   cd /workspace/jianying-account-manager
   git init
   git add .
   git commit -m "剪映模板创作者管家初始工程"
   git remote add origin <你的仓库 URL>
   git push -u origin main
   ```
3. 打开 GitHub → Actions → **Build Unsigned IPA** → **Run workflow**
4. 跑完后下载 artifact `jianying-creator-manager-unsigned-ipa`
5. 用手机自签工具签名安装

Workflow 会：安装 XcodeGen → 生成 `.xcodeproj` → `xcodebuild`（`CODE_SIGNING_ALLOWED=NO`，`iphoneos`）→ 把 `.app` 放进 `Payload` 再 zip 成 `.ipa`。

## 有 Mac 时本地打

见 `README.md` 中的手动命令。
