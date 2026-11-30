# AGENTS.md

本仓库由多个 AI agent（Claude Code、Codex、Antigravity）协作开发，所有 agent 都必须遵守以下规则。

## 协作规则

1. **进度表 `PROGRESS.md`**：放在主工作区根目录（`git worktree list` 的第一行），已加入 gitignore，不提交。所有 agent 共用这一份，不要在 worktree 里另建副本；文件不存在时按下面的格式创建。
   - 动工前：先读表。如果同一功能或同一文件/模块已有「进行中」的条目，不要开工，先告知用户；否则加一行，状态写「进行中」。
   - 结束时：把状态改成「已合并」或「已放弃」，备注写一句结果。只保留最近 10 条已结束的条目。
   - 表头：`| 功能 | 分支 | Agent | 状态 | 涉及文件/模块 | 开始日期 | 备注 |`
2. **分支与 worktree**：每个功能或修复都从 main 拉新分支（`feat/xxx`、`fix/xxx`），并签出到 `.worktrees/<分支名>`（已 gitignore）：
   `git worktree add .worktrees/feat-xxx -b feat/xxx main`
   在 worktree 里构建通过、用户确认后，再到主工作区合并进 main，然后删除 worktree 和分支。push main 会触发 Xcode Cloud 构建，push 前必须经过用户确认。
3. **提交信息**：`类型: 动词开头的简短英文描述`，例如 `feat: add team leaderboard`。类型用 `feat` `fix` `refactor` `perf` `style` `docs` `chore` `test`。
4. **模型分工**：高价模型负责调研和写计划，低价模型按计划执行并验收（构建、自测）。同一任务连续失败 3 次后，才交回高价模型处理。Claude 的具体做法见 CLAUDE.md。
5. **隐私**：本机绝对路径、用户名、本地或内网 IP、账号、token 等不得写进任何入库的文档或提交信息，路径一律写仓库内的相对路径。本机相关的操作指南和步骤（如 push 方式、环境配置）写在主工作区的 `LOCAL.md`（已 gitignore），需要时去读。
   - `.md` 文档的改动正常提交；Xcode Cloud 设置为只改了 `.md` 时不构建。
6. **精简**：本文件和 CLAUDE.md 每轮都会载入上下文，只写从代码中难以推导的信息，新增内容要尽量短。

## 项目

查分器：SwiftUI 编写的 iOS 应用，面向国服 CHUNITHM（中二节奏）和 maimai DX（舞萌DX），提供 Rating/B30/B50、曲目、谱面预览、排行榜、评论和传分功能，界面为中文。项目是普通 Xcode 工程，依赖用 SPM 管理，没有 linter；测试只有模板占位。

```sh
xcodebuild -project chafenqi.xcodeproj -scheme chafenqi -destination 'generic/platform=iOS Simulator' build
xcodebuild -project chafenqi.xcodeproj -scheme chafenqi -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test [-only-testing:chafenqiTests/<Class>/<method>]
```

## Target

- `updater`：NetworkExtension packet tunnel（`UpdaterTunnelProvider`），把微信成绩页流量转发到查分器代理服务器，由服务器抓取并上传分数。主 App 通过 `TunnelManagerService` 和 `StartProxyIntent`/`StopProxyIntent` 控制它。`updater/LocalServer`、`updater/Server`、`ChafenqiTunnelProvider.swift` 不参与编译。
- `chafenqiMini`：Siri Intents，为「一键传分」快捷指令生成上传 URL。
- `chafenqiNotifier`：OneSignal 推送扩展。
- `infoWidgetExtension`：小组件，数据通过 App Group `group.com.nltv.chafenqi.shared` 和 `WidgetData`（由 `CFQNUser.makeWidgetData()` 生成）传递。
- 部分文件属于多个 target（如 `CFQSharedValue.swift`、`WidgetData.swift`）。扩展需要用到的新类型，要在 pbxproj 里加上对应的 target membership。

## 主 App 架构

- 入口 `App/chafenqiApp.swift` → `View/v2/RootView.swift`（TabView）。深链接：`chafenqi://<home|recent|list|tool|upload|refresh>`。
- 服务器地址和端口只在 `App/CFQSharedValue.swift`（`SharedValues`）里修改。
- `Struct/CFQServer.swift`：后端客户端，按嵌套 struct 分组（`User`/`Image`/`Stats`/`Comment`/`Maimai`/`Chunithm`），都是 `static async throws` 函数，统一经过 `fetchFromServer`，用 JWT `authToken` 鉴权。团队相关功能在 `CFQTeamServer.swift`。
- `Struct/CFQNUser.swift`：核心 `ObservableObject`，负责登录状态、原始数据（`Struct/Server/`）与计算数据（`Custom`：Rating、B30/B50 等），以及刷新、缓存和小组件数据。
- `Struct/CFQPersistentData.swift`：曲目/版本/流派数据的本地缓存，按 `checkSongListVersion` 返回的版本刷新。
- `CoreData/CacheController`：图片缓存。`Helper/ChartImageGrabber`：获取谱面预览。
- 视图只改 `View/v2/`。`View/v1/`、`Old.zip`、`*_BACKUP_*.swift` 是遗留文件，不要改。
