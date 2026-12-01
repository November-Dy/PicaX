# 使用 GitHub Actions 构建巨魔安装包

仓库提供独立工作流：`.github/workflows/build-trollstore.yml`。

它只在手动触发时运行，使用 GitHub 托管的 macOS Runner 编译 iOS App、运行测试（可关闭），并上传**未签名 IPA**。不会构建 Watch 或 macOS 版本，也不会创建 Release、发送 Telegram 消息或修改 Apple 签名设置。

## 前置条件

- 代码已经推送到 GitHub 仓库；本地未提交或未推送的改动不会出现在 CI 中。
- 仓库已启用 GitHub Actions。
- 私有仓库的 macOS 构建时间和 Artifact 存储按 GitHub 当前计费规则执行。
- 不需要 Apple 开发者账号、证书、描述文件或 Actions Secrets。

## 一键构建

1. 打开 GitHub 仓库的 **Actions** 页面。
2. 在左侧选择 **Build TrollStore IPA**。
3. 点击 **Run workflow**。
4. 选择包含目标代码的分支，保持 `Run unit tests before building` 为 `true`，点击 **Run workflow**。
5. 等待工作流完成。单元测试失败时不会生成 IPA；仅排查构建问题时可手动关闭测试。
6. 打开完成的运行记录，在 **Artifacts** 中下载 `PicaX-TrollStore-<构建编号>`。
7. 解压下载的 Artifact，得到 `PicaX-unsigned.ipa`，传入手机后使用巨魔安装。

Artifact 中还包含 `PicaX-unsigned.ipa.sha256`，可用于核对文件完整性。Artifact 默认保留 30 天。

## 本地准备命令

以下命令仅用于说明需要执行的 Git 操作，不会由工作流自动完成：

```bash
git status
git add .
git commit -m "feat: 添加按分集删除和巨魔 CI 构建"
git push origin main
```

如果不想直接推送到 `main`，也可以推送功能分支，然后在 **Run workflow** 中选择该分支：

```bash
git switch -c feature/trollstore-build
git add .
git commit -m "feat: 添加按分集删除和巨魔 CI 构建"
git push -u origin feature/trollstore-build
```

## 构建配置

- Runner：`macos-26`
- Xcode：26.6，与仓库现有 Release 构建要求一致
- 构建配置：`Release`
- 目标设备：iPhone、iPad
- 签名：`CODE_SIGNING_ALLOWED=NO`、`CODE_SIGNING_REQUIRED=NO`
- 产物：`PicaX-unsigned.ipa`
- 原有多平台工作流 `.github/workflows/build-unsigned.yml` 不受影响

如果工作流提示找不到 Xcode 26.6，说明 GitHub Runner 镜像尚未提供该版本或镜像名称发生变化，需要同步调整两个工作流中的 Xcode 选择步骤。
