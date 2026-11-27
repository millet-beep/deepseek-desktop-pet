# 架构边界

`web/` 是 macOS 与 Windows 共用的宠物界面。它只负责宠物行为、动画、气泡布局和输入事件，不直接操作系统窗口或读取 API Key。

`Sources/` 的 AppKit 外壳和 `windows/` 的 Electron 主进程分别负责窗口位置、跨屏坐标、点击穿透、系统菜单、配置及聊天网络请求。网页通过消息请求这些能力；原生层应检查消息来源和参数。Windows 的纯坐标计算集中在 `windows/geometry.js`，Windows 侧的设置归一化集中在 `windows/preferences.js`，都可以在没有 Electron 的测试进程中验证。

设置窗口使用共用页面 `web/settings.html`：macOS 由 `Sources/SettingsWindow.swift` 用 WKWebView 承载，Windows 由 `windows/main.js` 创建 BrowserWindow。页面通过 `settings-state` / `settings-avatar` 接收当前状态，通过 `settings:message`（Windows）或 `window.SettingsNative.send`（macOS）发送 `set` / `action`。名字、形象、移动速度、作息时间等持久化在原生层，宠物页只接收 `PetAPI` 下发的最终值。设置页的 DeepSeek API 入口复用原生已有的配置流程：macOS 打开钥匙串输入框，Windows 打开 AI 对话窗口的配置弹窗；菜单本身不展示该入口。

## 宠物消息

`web/pet.js` 调用 `post(message)`。macOS 使用 `window.webkit.messageHandlers.pet`，Windows 使用 preload 暴露的 `window.electronAPI.petMessage`。两端目前使用以下消息类型：

| 类型 | 网页提供的字段 | 原生层动作 |
| --- | --- | --- |
| `ready` | 无 | 下发设置、名字、形象、移动速度和屏幕数据 |
| `hitbox` | `x`, `y`, `w`, `h` | 更新可点击区域 |
| `moveTo` | `x`, `y`, `speed` | 移动窗口 |
| `stop` | 无 | 停止自动移动 |
| `dragStart`, `dragMove` | `screenX`, `screenY` | 按屏幕坐标拖动 |
| `dragEnd` | 无 | 保存位置 |
| `sound` | `name` | 播放音效 |
| `addChatQuota` | `amount` | 增加对话次数 |
| `contextMenu` | 无 | 打开原生菜单 |
| `settings` | `wandering`, `soundOn` | 保存偏好并刷新设置窗口 |
| `log` | `text` | 输出诊断信息 |

修改此协议时应同步检查 `Sources/main.swift` 中的 `userContentController`、`windows/main.js` 中的 `handlePetMessage`，以及两端向 `window.PetAPI` 下发数据的路径。设置窗口的协议与宠物消息分开维护，但修改名字、形象、移动速度或作息字段时，需要同时核对 `web/pet.js` 的 `setName` / `setAvatar` / `setMoveSpeed` / `setLifeSchedule` 和两端的状态快照。坐标约定为全局桌面工作区左上角为原点，`y` 向下增长；平台窗口坐标应只在原生边界转换。
