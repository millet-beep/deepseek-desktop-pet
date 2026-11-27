# 仓库贡献指南

## 项目结构与模块划分

`Sources/` 是 macOS 的 AppKit 与 SwiftUI 原生外壳。其中 `main.swift` 负责透明窗口、拖动、屏幕坐标和网页桥接。`web/` 包含两端共用的宠物界面：`index.html`、`style.css` 和 `pet.js`。`windows/` 包含 Electron 主进程、渲染页面、打包脚本及独立的 `package.json`；构建时会复制 `web/`。`windows/tests/` 包含 Node 单元测试。图片和图标放在 `assets/`，音效放在 `sounds/`，图片处理工具放在 `tools/`，README 预览图放在 `assets/previews/`。

## 构建、测试与本地运行

- `./build.sh`：编译并组装 macOS 应用 `ClaudePet.app`；会替换已有应用包。
- `open ClaudePet.app`：运行构建好的 macOS 应用。
- `cd windows && npm ci && npm start`：准备共用网页资源并启动 Electron 开发版。
- `cd windows && npm run dist:win`：在受支持的 Windows 构建环境中生成应用及安装包。
- `cd windows && npm test`：运行点击命中与密钥迁移测试。
- `xcrun swiftc -typecheck -swift-version 5 -framework Cocoa -framework WebKit -framework SwiftUI Sources/*.swift`：检查 Swift 类型，不替换应用包。

## 代码风格与命名

遵循相邻代码：Swift 使用四空格缩进，JavaScript 和 CSS 使用两空格缩进；JavaScript 语句以分号结尾。函数和变量采用 `lowerCamelCase`，Swift 类型采用 `UpperCamelCase`。坐标转换函数应明确命名其坐标系，例如 `globalPoint` 和 `globalOrigin`。修改共用网页桥接时，核对 macOS 与 Windows 两端的行为。目前没有仓库统一的格式化或 lint 工具。

## 测试要求

CI 运行 Windows 侧 Node 测试和 macOS Swift 类型检查，目前没有覆盖率目标。修改 Swift 后先做类型检查，再运行受影响的平台，手动验证拖动、点击穿透和气泡位置。跨屏修改应测试两个拖动方向，以及工作区高度不同的屏幕。运行 `PET_TRACE_DRAG=1 ./ClaudePet.app/Contents/MacOS/ClaudePet` 可开启 macOS 拖动诊断日志。若新增可复用测试框架，请按被验证的行为命名测试。

## 提交与拉取请求

近期提交标题较短，例如 `feat: ai对话` 和 `feat: windows系统适配`。请使用简洁、明确的提交标题，必要时注明范围。拉取请求应说明用户可见的变化、受影响平台和验证步骤；视觉变化应附截图或短视频。不要提交应用包、构建产物或本地 API 凭据。

## 配置与密钥

`config.example.json` 仅是模板。请通过应用配置 DeepSeek API Key；macOS 存入权限为 600 的本机 `config.json`，Windows 使用 Electron `safeStorage` 加密。不要提交真实密钥、本地 `config.json` 或 `deepseek-key.bin`。
