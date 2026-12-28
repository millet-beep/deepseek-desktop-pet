# 小鲸 · 桌面宠物

一只住在 macOS 桌面上的蓝发鲸鱼少女。她会沿着屏幕边缘散步、偶尔小跑，也会浮到侧边和顶部游一圈；双击会吃一碗白米饭，单击会冒出随机的碎碎念。

![小鲸桌面宠物展示](assets/showcase.png)

## 直接用原图，不做二次绘制

角色的可见形象直接取自你提供的原图：

- 原图：`assets/claude-chan.jpg`
- 抠图：`assets/claude-chan-cutout.png`（用 macOS Vision 的前景实例蒙版提取，保留原图的蕾丝女仆头饰、蓝色蝴蝶结、鲸鱼鳍耳、女仆围裙和发丝）
- 程序中显示的始终是这张原图，不做重绘、换色或改比例，仅做透明抠底和轻量位移动画。

![对话预览](assets/previews/preview-talk.png)

![浮游预览](assets/previews/preview-float.png)

## 尺寸与缩放

标准（100%）大小仍是 **3cm × 3cm**：

- 当前抠图比例 `338 : 313`，最宽边固定为 `3cm`；
- 显示尺寸约 `3cm × 2.78cm`，高度小于 3cm；
- 可点击区域为 `2.9cm × 2.66cm`；
- 对话气泡是临时 UI，不占宠物图标的面积；
- 透明画布除角色本体外全部点击穿透，不会挡住桌面上的其他操作。

菜单栏或右键菜单 → **宠物大小** 可在 `80% / 100% / 120% / 150%` 之间切换，设置会记住。代码内置范围 **0.8～1.5 倍**（原生外壳、网页层和已保存的设置都会钳制到这个区间），缩放由 CSS 变量 `--pet-scale` 驱动：

```css
/* web/style.css */
:root {
  --pet-scale: 1;
  --pet-size: calc(3cm * var(--pet-scale));
  --pet-width: calc(3cm * var(--pet-scale));
  --pet-height: calc(2.78cm * var(--pet-scale));
}
```

## 已经做好的交互

| 操作 | 行为 |
| --- | --- |
| 单击角色 | 随机说一句台词（30+ 条，不连续重复） |
| 双击角色 | 喂一碗白米饭：饭碗弹出、连续四口、饭粒飞溅、最后碗空并开心跳两下；在任意位置都会原地开吃 |
| 按住并拖动 | 二维拖动，可以拖到屏幕的顶部和左右边缘；位置会记住；松手后若落在中央工作区，会自动移到最近的安全位置 |
| 右键角色 | 快捷菜单：说话、喂饭、AI 对话、开始/停止散步、自由漫游、宠物大小、回到右下角、隐藏、设置、退出 |
| 菜单栏的鲸鱼图标 | 说话、喂饭、AI 对话、自动散步、自由漫游、宠物大小、回到屏幕右下角、隐藏、音效、开机自启、设置、关于、退出 |
| 自动行为 | 底边散步/奔跑、侧边和顶部浮游；避开屏幕中央的工作区域，不在那里停留 |

## 设置与个性化

菜单栏或右键菜单 → **设置…**（和「关于小鲸」同级）会打开设置窗口。菜单位置只保留常用开关，设置窗口集中展示全部可配置项：

- **快捷操作**：说句话、喂白米饭、AI 对话、回到屏幕右下角；
- **DeepSeek API**：配置或更换 API Key，并显示当前是否已配置；
- **行为与显示**：自动散步、自由漫游、宠物大小、移动速度、音效、显示/隐藏小鲸、开机自启；
- **定制小鲸**：
  - **名字**：同步到气泡、菜单和聊天窗口；
  - **形象**：可以上传自己的图片；上传前会有几轮小鲸的挽留对话，确认后才打开图片选择器。默认的小鲸形象会一直保留，随时可以点「恢复默认小鲸」换回来。推荐使用透明背景的 PNG；
  - **生活提醒**：开关和作息时间（早安、上班、午休、下午上班、下班、睡觉），系统会据此生成上班前、午休前、下班前和下午犯困时的小提醒；
- **一键恢复默认设置**：名字、形象、大小、移动速度、所有开关和作息时间都会恢复默认，AI 对话次数和 DeepSeek API Key 不受影响。

设置会立即生效并保存在本机。

### 开机自启

开机自启是**本机系统状态**，不会随 Git 仓库分发。从仓库构建并启动 App 后，需要手动开启一次：

- 菜单栏鲸鱼图标 → **开机自启**；
- 注册成功后，菜单项会显示勾选；
- 如果系统要求批准，请到 `系统设置 → 通用 → 登录项与扩展` 中允许 ClaudePet；
- 如果之后移动了 `ClaudePet.app`，打开 App 后把“开机自启”关掉再打开一次，刷新登录项路径。

也可以用命令行查看或切换：

```bash
./ClaudePet.app/Contents/MacOS/ClaudePet --login-status
./ClaudePet.app/Contents/MacOS/ClaudePet --login-item-enable
./ClaudePet.app/Contents/MacOS/ClaudePet --login-item-disable
```

`login-item:status=enabled` 表示已生效。以上命令需要在 `./build.sh` 构建出 App 之后执行。

## DeepSeek AI 对话

右键小鲸或点菜单栏鲸鱼图标，选择 **AI 对话（剩余 N 次）**，会打开一个独立的聊天窗口。可以自由输入问题，回答来自 DeepSeek 官方 API 的 `deepseek-flash` 模型（DeepSeek-V4.1-Flash）。

![AI 对话窗口](assets/previews/preview-chat.png)

### 对话次数规则

- 初始可用次数为 **0**，必须先喂白米饭；
- 每完成一次喂饭，会根据小鲸的“心情”随机增加 **0～2 次**；
- 每成功回答一个问题消耗 **1 次**；
- 接口报错、网络失败不会扣次数；
- 剩余次数直接显示在菜单项 **AI 对话（剩余 N 次）** 的文字后面，也显示在聊天窗口右上角；
- 次数保存在本机 `UserDefaults`，重启 App 不会清零。
- 聊天窗口保持打开时也可以继续喂饭，次数会实时刷新。

### 配置 DeepSeek API Key

不需要改代码。两种方式任选：

**方式一：界面配置（推荐）**

菜单栏或右键菜单 → **设置… → 配置 DeepSeek API → 配置 API Key** → 粘贴 `sk-...` → 保存。

也可以直接打开 **AI 对话** 窗口，点「配置 API Key」进入同一个配置界面。

**方式二：直接编辑配置文件**

真机路径：

```text
~/Library/Application Support/ClaudePet/config.json
```

文件内容：

```json
{
  "api_key": "sk-你的-DEEPSEEK-KEY",
  "base_url": "https://api.deepseek.com",
  "model": "deepseek-flash"
}
```

macOS 直接在 `config.json` 中读取和保存 API Key，不再读取系统钥匙串，因此不会弹出钥匙串密码框。第一次打开设置或 AI 对话时，如果检测到本机已有配置文件，会先询问是否允许读取；选择「手动填写」则不会读取该文件。

也可以参考仓库里的 [config.example.json](config.example.json)。文件权限会设为 `600`，只保存在本机，不会进入 Git 仓库。

可选：设置环境变量 `DEEPSEEK_API_KEY` 可覆盖配置文件中的 Key，适合开发调试。

> API Key 只在这台 Mac 上使用，应用会直接从本机连接 `https://api.deepseek.com/chat/completions`，没有中转服务器。提问内容和最近几轮对话会发送给 DeepSeek；API 调用产生的费用由你的 DeepSeek 账户承担。

## 打工人作息提醒

小鲸会按 `Asia/Shanghai` 时区，在你设定的作息节点主动冒出来说话。所有提醒每天只触发一次，重启 App 不会重复刷屏；如果当时窗口被隐藏，恢复显示时若还在提醒有效期内，会补上这一句。

| 时间 | 提醒内容 |
| --- | --- |
| 08:30 | 早安打工人：离下班又近了一天 |
| 09:45 | 上班前准备：咖啡续上，摸鱼额度即将刷新 |
| 10:00 | 上班加油：工位封印启动 |
| 11:45 | 饭点预警：再撑 15 分钟 |
| 12:00 | 下班干饭：工作暂停，米饭启动 |
| 13:45 | 午休余额不足，准备返场 |
| 14:00 | 下午班开始，继续营业 |
| 15:30 | 省电模式：摸鱼 5 分钟算设备散热 |
| 18:45 | 下班倒计时：请停止接新需求 |
| 19:00 | 下班：把怨气留在工位，把胃口带回家 |
| 22:30 | 收工睡觉：梦里没有 KPI |

![19:00 下班提醒](assets/previews/preview-life.png)

- 菜单栏 → **设置… → 生活提醒** 可以随时关闭/开启，也可以改成自己的作息时间；
- 单击小鲸时也会随机说打工人语录，并按当前时间自动计算距上班/下班/饭点还有多久；
- 部分语录：“上班的意义，就是等下班吃白米饭。” “这个 bug 不归我管，它自己跑到我碗里的。” “不要跟我谈理想，我的理想是 19 点下班。”

其它细节：

- 透明、无边框、始终置顶、不抢当前应用焦点；
- 无 Dock 图标，只在菜单栏常驻；
- 散步时使用整张原图的轻微摇摆 + 窗口位移，奔跑时速度更快并带速度线和扬尘；
- 音效为本地合成的轻量提示音，可在菜单栏一键静音；
- 生活提醒在本地计算时间，不联网，也不需要通知权限；
- 不申请屏幕录制权限、不读取剪贴板；
- 角色位置、名字、形象、自动散步开关、音效开关、移动速度、生活提醒开关和作息时间会保存在本机；开机自启由系统登录项管理。

## macOS：从 Git 仓库获取并运行

仓库**不提交** `ClaudePet.app` 和 `ClaudePet.zip`。这两个文件是由源码构建的产物，已经写入 `.gitignore`，因此从 Git 下载项目后不能直接双击运行，需要先在本机构建一次。

### 1. 获取代码

```bash
git clone <仓库地址> desktopPet
cd desktopPet
```

如果是通过网页下载 ZIP，解压后进入 `desktopPet` 目录即可。

### 2. 安装构建环境

- macOS 13 或更高版本；
- Xcode Command Line Tools：

```bash
xcode-select --install
```

已安装会提示 `command line tools are already installed`，跳过即可。

不需要 Node.js，不需要安装任何第三方库。运行 App 本身不需要 macOS 14；只有重新生成原图抠图时，才需要 macOS 14+ 的 Vision 前景蒙版。

### 3. 构建

```bash
chmod +x build.sh
./build.sh
```

构建会编译 Swift 原生外壳，并把 `web/`、`assets/`、`sounds/` 组装进 `ClaudePet.app`。脚本按当前机器架构构建（Apple Silicon 为 arm64，Intel 为 x86_64），全程无需联网。中间文件生成在被忽略的 `build/` 目录。

### 4. 启动

```bash
open ClaudePet.app
```

也可以在 Finder 中双击 `ClaudePet.app`。首次启动后，小鲸会出现在当前鼠标所在屏幕的底边，并弹出一句欢迎台词。

如果 macOS 阻止打开（通常只发生在通过浏览器下载 ZIP 而不是 `git clone` 的情况），可以右键 App → 打开，或执行：

```bash
xattr -dr com.apple.quarantine ClaudePet.app
```

退出方式：菜单栏鲸鱼图标 → 退出，或右键小鲸 → 退出。

### 5. 更新代码后重新构建

```bash
# 先从菜单栏退出正在运行的“小鲸桌面宠物”
git pull
./build.sh
open ClaudePet.app
```

如果更新后开机自启失效，在菜单栏把“开机自启”关闭再开启一次即可。

### 构建产物

```text
ClaudePet.app                 # 构建后生成，可运行；已被 .gitignore 忽略
├── Contents/MacOS/ClaudePet  # Swift + AppKit + WKWebView 外壳
└── Contents/Resources/
    ├── web/                  # 透明 UI、动画、对话逻辑
    ├── sounds/               # 本地 wav 音效
    └── AppIcon.icns
```

## Windows：从 Git 仓库获取并运行

Windows 版使用 Electron，源码位于 `windows/`，共用根目录的 `web/`、`assets/` 和 `sounds/`。请先安装 Git 和 Node.js（含 npm），然后在 PowerShell 中执行：

```powershell
git clone <仓库地址> desktopPet
cd desktopPet\windows
npm ci
npm start
```

`npm ci` 按 `windows/package-lock.json` 安装依赖；`npm start` 会先复制共用资源到 `windows/runtime/`，再启动桌面宠物。每次修改根目录的网页或资源后，重新运行 `npm start` 即可使用新内容。

需要生成免安装应用目录时，在 `windows/` 中运行 `npm run pack:win`，产物位于 `windows/dist/ClaudePet-win32-x64/`。需要安装程序时，先安装 [NSIS](https://nsis.sourceforge.io/Download)，确保 `makensis.exe` 可在 `PATH` 中找到，再运行 `npm run dist:win`；安装包输出为 `windows/dist/ClaudePet-Setup-1.1.0.exe`。构建产物和本地依赖均已被 `.gitignore` 忽略。

## 项目结构

```text
.gitignore                    # 忽略构建产物、App Bundle 与本机缓存
Sources/main.swift            # 原生窗口、菜单栏、拖拽、移动、点击穿透、音效、JS 桥
Sources/AppConfig.swift       # 本地 API Key / 模型配置
Sources/DeepSeekClient.swift  # DeepSeek Chat Completions 客户端
Sources/ChatView.swift        # SwiftUI 对话窗口与对话状态
Sources/SettingsWindow.swift  # 设置窗口（WKWebView + 原生消息桥）
Sources/PetPreferences.swift  # 名字、形象、移动速度、作息时间的本机持久化
web/index.html                # 对话气泡、原图角色、饭碗、交互层
web/style.css                 # 3cm 尺寸、动画、气泡、粒子
web/pet.js                    # 随机对话、走/跑状态机、喂饭流程、拖拽、粒子
web/settings.html             # 设置页（macOS 与 Windows 共用）
web/settings.css              # 设置页样式
web/settings.js               # 设置页交互与消息桥
assets/claude-chan.jpg        # 你提供的原图
assets/claude-chan-cutout.png # 原图抠底结果（透明 PNG）
assets/avatar.png             # 原图脸部头像（透明 PNG）
config.example.json           # DeepSeek 配置模板，不含真实 Key
assets/AppIcon.icns           # 用原图生成的应用图标
windows/preferences.js        # Windows 侧名字/速度/作息纯函数
windows/preload-settings.js   # 设置页 preload
tools/makecutout.swift        # Vision 抠图脚本
tools/makeicon.swift          # 应用图标生成脚本
build.sh                      # 编译 & 组装 App（Sources/*.swift）
assets/previews/               # README 状态预览图
assets/showcase.png            # README 展示拼图
.gitignore                    # 构建产物、App Bundle、本地 Key 配置等
```

## 实现要点

- **原生外壳**：`NSPanel` 无边框、非激活、透明、始终置顶；`WKWebView` 绘制角色和 UI。
- **点击穿透**：Swift 以 45ms 的定时器检查光标是否落在角色的 `hitRect` 内，只在角色本体内接收鼠标事件；命中区按窗口相对坐标保存，并随窗口移动实时重算，因此角色浮到任意位置都能准确点击。
- **移动**：JS 负责状态、动画和目标选择，原生外壳以 60fps 朝目标位置移动窗口；目标在屏幕边缘的安全带内随机产生，中央工作区被设为禁停区。拖动会暂时离开禁停区，松手后由 JS 自动归位。
- **四边贴边**：透明画布固定为 `560 × 440`，角色居中。左右方向允许画布出屏，角色可以真正贴到屏幕左/右边缘；顶部受系统限制窗口不能高过工作区，因此靠近顶部时角色会在画布内继续上移（`--pet-lift`），同时气泡自动翻到角色下方并左右内移，保证气泡完整可见。
- **缩放**：菜单切换 `--pet-scale`，角色、命中区、阴影和饭碗按比例变化；窗口画布尺寸不变，原生边界按缩放后的角色尺寸重新计算。
- **边缘拖动修正**：窗口原点统一取整到像素，避免贴边时反复写入小数坐标导致的频闪；使用稳定的“当前显示器”基准（`activeScreen` / `activeDisplay`），窗口跨屏时不会在两套坐标系之间跳变。
- **跨屏拖动**：拖动时以起始指针位置加位移判断当前所在显示器，跨越边界时原地重设拖动基准（窗口不瞬移）并同步该屏的尺寸；横向钳制范围扩展为所有显示器的并集，所以可以把小鲸从主屏一路拖到外接屏。松手后按最终位置切换显示器并重新计算气泡与命中区。
- **气泡跟随**：顶部上移带内按角色的实际视觉位置换算窗口位置，鼠标与角色始终保持同步；移动和拖动时每帧上报位置，气泡的横向修正改用 `left` 即时生效（不再走带弹性的 transform 过渡），并对上下翻转加迟滞，避免气泡停留在旧位置或来回抖动。
- **中央工作区避让**：禁停区默认取可见区中间 `52% × 40%`，并向宠物包围盒外扩 14px；自动选点会拒绝与禁停区相交的位置。底边不属于禁停区，保留“在桌面上走动”的观感。
- **抠图**：使用 `VNGenerateForegroundInstanceMaskRequest` 提取前景蒙版，再对蒙版做轻微高斯柔化和腐蚀，避免原图浅蓝色背景留下边缘色晕。
- **喂饭**：饭碗是独立 SVG 前景道具；米饭堆按四口逐级缩小，同时生成饭粒、爱心、星星粒子并播放咀嚼音。
- **处理原图底部裁切**：原图在膝盖处结束。角色底边会压进屏幕底边/Dock 边缘约 6px，遮住截断线，看起来像从 Dock 后面探出身子；饭碗会相应上移，保持完整可见。

## 清理

```bash
defaults delete local.claudepet.xiaojing
rm -rf ClaudePet.app build
```

角色原图来自你提供的图片；程序代码可直接修改、二次分发。
