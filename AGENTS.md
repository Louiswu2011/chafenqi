# AGENTS.md

本仓库是查分器的 iOS 端。**协作规则（进度表、分支与 worktree、提交信息、模型分工、隐私、精简）、跨端约定和整体架构以总工作区的上级目录文档为准**：`../AGENTS.md`、`../docs/ARCHITECTURE.md`，本机操作见 `../LOCAL.md`。动工前先读 `../AGENTS.md`。下面只写 iOS 特有的内容。

## iOS 特有规则

- 进度统一登记在 `../PROGRESS.md`（含只涉及 iOS 的工作）。worktree 放 `.worktrees/<分支名>`（已 gitignore）。
- push `main` 会触发 Xcode Cloud 构建（只改 `.md` 不构建），push 前必须经过用户确认。

## 构建

普通 Xcode 工程，依赖用 SPM 管理，没有 linter；测试只有模板占位。

```sh
xcodebuild -project chafenqi.xcodeproj -scheme chafenqi -destination 'generic/platform=iOS Simulator' build
xcodebuild -project chafenqi.xcodeproj -scheme chafenqi -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test [-only-testing:chafenqiTests/<Class>/<method>]
```

## Target

- `updater`：NetworkExtension packet tunnel（`UpdaterTunnelProvider`），只对 `tgk-wcaime.wahlap.com` 设置系统 HTTP 代理（`matchDomains`）指向代理服务器，不接管其他流量。主 App 通过 `TunnelManagerService` 和 `StartProxyIntent`/`StopProxyIntent` 控制它。
- `chafenqiMini`：Siri Intents，为「一键传分」快捷指令生成上传 URL。
- `chafenqiNotifier`：OneSignal 推送扩展。
- `infoWidgetExtension`：小组件，数据通过 App Group `group.com.nltv.chafenqi.shared` 和 `WidgetData`（由 `CFQNUser.syncWidget()` 生成并写入，登出或换号后不会写入）传递；小组件每次读取都从数据库生成完整快照（`UserInfoFetcher.loadSnapshot`）。
- 部分文件属于多个 target（如 `CFQSharedValue.swift`、`WidgetData.swift`）。扩展要用到的新类型，要在 pbxproj 里加上对应的 target membership。

## 主 App 架构

- 入口 `App/chafenqiApp.swift` → `View/v2/RootView.swift`（TabView）。深链接：`chafenqi://<home|recent|list|tool|upload|refresh>`。
- 服务器地址和端口只在 `App/CFQSharedValue.swift`（`SharedValues`）里修改。
- `Struct/CFQServer.swift`：后端客户端，按嵌套 struct 分组（`User`/`Image`/`Stats`/`Comment`/`Maimai`/`Chunithm`），都是 `static async throws` 函数，统一经过 `fetchFromServer`，用 JWT `authToken` 鉴权。团队相关功能在 `CFQTeamServer.swift`。改动需与 Android 的 `networking/CFQServer.kt` 保持一致。
- `Struct/CFQNUser.swift`：核心 `ObservableObject`，负责登录状态、原始数据（`Struct/Server/`）与计算数据（`Custom`：Rating、B30/B50 等），以及刷新、缓存和小组件数据。
- `Struct/CFQPersistentData.swift`：曲目/版本/流派数据的本地缓存，按 `checkSongListVersion` 返回的版本刷新。
- `CoreData/CacheController`：图片缓存。`Helper/ChartImageGrabber`：获取谱面预览。
- 视图只改 `View/v2/`。`View/v1/`、`Old.zip`、`*_BACKUP_*.swift` 是遗留文件，不要改。
