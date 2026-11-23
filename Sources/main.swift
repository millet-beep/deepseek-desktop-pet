import Cocoa
import WebKit
import ServiceManagement

// MARK: - Constants

private enum PetConfig {
    static let windowWidth: CGFloat = 340
    static let windowHeight: CGFloat = 240
    static let edgeSlack: CGFloat = 20
    static let screenBottomOverlap: CGFloat = 8
}

// MARK: - Panel

/// A borderless, non-activating panel so clicking the pet does not steal focus
/// from whatever the user is working on.
final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// MARK: - App delegate

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler,
                         WKNavigationDelegate, NSMenuDelegate {

    private var panel: PetPanel!
    private var webView: WKWebView!
    private var statusItem: NSStatusItem!
    private var launchAtLoginItem: NSMenuItem?
    private var contextMenu: NSMenu?
    private var chatWindowController: ChatWindowController?

    private var moveTimer: Timer?
    private var cursorTimer: Timer?
    private var velocity: CGFloat = 0
    private var lastMoveTime = CACurrentMediaTime()
    private var dragging = false
    private var dragStartMouse = NSPoint.zero
    private var dragStartOrigin = NSPoint.zero
    private var lastBounceTime: CFTimeInterval = 0

    /// Interactive region of the pet in screen coordinates. Everything outside
    /// it is click-through, so the transparent part of the window never blocks
    /// the desktop.
    private var hitRect = NSRect.zero

    private var soundOn: Bool
    private var lifeReminders: Bool
    private var chatQuota: Int
    private var autoWander: Bool {
        didSet {
            UserDefaults.standard.set(autoWander, forKey: "autoWander")
            updateMenuStates()
        }
    }
    private var isHiddenByUser = false
    private var sounds: [String: NSSound] = [:]
    private var hasPositioned = false
    private var pageReady = false
    private var snapshotMode = false
    private var smokeTest = false
    private var smokeStartX: CGFloat = 0
    private var smokeMaxTravel: CGFloat = 0
    private var smokeMotionSeen = false
    private var snapshotIndex = 0
    private var snapshotStates: [(String, Double)] = [
        ("idle", 0.7), ("walk", 0.9), ("run", 0.9), ("eat", 1.8),
        ("talk", 1.0), ("life", 1.0), ("happy", 1.0)
    ]

    override init() {
        soundOn = UserDefaults.standard.object(forKey: "soundOn") as? Bool ?? true
        lifeReminders = UserDefaults.standard.object(forKey: "lifeReminders") as? Bool ?? true
        chatQuota = max(0, UserDefaults.standard.integer(forKey: "chatQuota"))
        autoWander = UserDefaults.standard.object(forKey: "autoWander") as? Bool ?? true
        super.init()
    }

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        snapshotMode = ProcessInfo.processInfo.environment["PET_SNAPSHOT_DIR"] != nil
        smokeTest = ProcessInfo.processInfo.environment["PET_SMOKE_TEST"] == "1"
        buildPanel()
        buildStatusItem()
        loadSounds()
        registerScreenNotifications()
        startCursorTracking()
        startMoveLoop()
        startLifeHeartbeat()
        loadPetPage()

        if !snapshotMode && !smokeTest {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                guard let self = self, self.pageReady else { return }
                self.evaluate("window.PetAPI && window.PetAPI.welcome()")
            }
        }
        if smokeTest {
            runSmokeTest()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        savePosition()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: UI construction

    private func buildPanel() {
        let rect = NSRect(x: 0, y: 0, width: PetConfig.windowWidth, height: PetConfig.windowHeight)
        panel = PetPanel(contentRect: rect,
                         styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered,
                         defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.animationBehavior = .none

        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        let controller = WKUserContentController()
        controller.add(self, name: "pet")
        config.userContentController = controller

        webView = WKWebView(frame: rect, configuration: config)
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
        webView.underPageBackgroundColor = .clear
        webView.wantsLayer = true
        webView.layer?.backgroundColor = NSColor.clear.cgColor
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false
        webView.menu = NSMenu()

        panel.contentView = webView
        placeAtInitialPosition()
        panel.orderFrontRegardless()
        panel.ignoresMouseEvents = true
    }

    private func placeAtInitialPosition() {
        guard let mainScreen = NSScreen.main else { return }
        let savedX = UserDefaults.standard.object(forKey: "petX") as? Double
        let mouseScreen = NSScreen.screens.first { screen in
            screen.frame.contains(NSEvent.mouseLocation)
        }

        // Find the screen that contains the saved horizontal position. The pet
        // must always stand on that screen's bottom edge, even if the mouse is
        // currently on another display. With no saved position, use the screen
        // under the pointer so she appears wherever the user is working.
        var targetScreen = mouseScreen ?? mainScreen
        if let savedX = savedX {
            let centerX = CGFloat(savedX) + PetConfig.windowWidth / 2
            if let matched = NSScreen.screens.first(where: { screen in
                centerX >= screen.frame.minX && centerX <= screen.frame.maxX
            }) {
                targetScreen = matched
            }
        }

        let visible = targetScreen.visibleFrame
        let defaultX = visible.maxX - PetConfig.windowWidth - 28
        var x = CGFloat(savedX ?? Double(defaultX))
        let minX = visible.minX - PetConfig.edgeSlack
        let maxX = visible.maxX - PetConfig.windowWidth + PetConfig.edgeSlack
        if savedX == nil || x < minX || x > maxX {
            x = defaultX
        }
        let y = visible.minY - PetConfig.screenBottomOverlap
        panel.setFrameOrigin(NSPoint(x: x, y: y))
        hasPositioned = true
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "fish.fill", accessibilityDescription: "小鲸桌面宠物")
            image?.isTemplate = true
            if let image = image {
                button.image = image
            } else {
                button.title = "🐋"
            }
            button.toolTip = "小鲸 · 桌面宠物"
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        menu.addItem(makeMenuItem("让小鲸说句话", action: #selector(speakAction)))
        menu.addItem(makeMenuItem("喂一碗白米饭", action: #selector(feedAction)))
        let chat = makeMenuItem(chatMenuTitle, action: #selector(openChatAction))
        chat.tag = 106
        menu.addItem(chat)
        menu.addItem(makeMenuItem("配置 DeepSeek API…", action: #selector(configureDeepSeekAction)))
        menu.addItem(NSMenuItem.separator())
        let wander = makeMenuItem("自动散步", action: #selector(toggleWanderAction))
        wander.tag = 101
        menu.addItem(wander)
        menu.addItem(makeMenuItem("回到屏幕中央", action: #selector(recenterAction)))
        let hide = makeMenuItem("隐藏小鲸", action: #selector(toggleVisibilityAction), key: "h")
        hide.tag = 102
        menu.addItem(hide)
        menu.addItem(NSMenuItem.separator())
        let sound = makeMenuItem("音效", action: #selector(toggleSoundAction))
        sound.tag = 103
        menu.addItem(sound)
        let life = makeMenuItem("生活提醒", action: #selector(toggleLifeRemindersAction))
        life.tag = 105
        menu.addItem(life)
        let login = makeMenuItem("开机自启", action: #selector(toggleLaunchAtLoginAction))
        login.tag = 104
        menu.addItem(login)
        launchAtLoginItem = login
        menu.addItem(makeMenuItem("关于小鲸", action: #selector(aboutAction)))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(makeMenuItem("退出", action: #selector(quitAction), key: "q"))
        statusItem.menu = menu
        updateMenuStates()
    }

    private func makeMenuItem(_ title: String, action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func loadPetPage() {
        guard let resourceURL = Bundle.main.resourceURL else {
            NSLog("ClaudePet: missing resource bundle")
            return
        }
        let webURL = resourceURL.appendingPathComponent("web", isDirectory: true)
        let indexURL = webURL.appendingPathComponent("index.html")
        webView.loadFileURL(indexURL, allowingReadAccessTo: resourceURL)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        updateMenuStates()
    }

    private func updateMenuStates() {
        guard let menu = statusItem?.menu else { return }
        if let item = menu.item(withTag: 101) {
            item.state = autoWander ? .on : .off
        }
        if let item = menu.item(withTag: 102) {
            item.title = isHiddenByUser ? "显示小鲸" : "隐藏小鲸"
        }
        if let item = menu.item(withTag: 103) {
            item.state = soundOn ? .on : .off
        }
        if let item = menu.item(withTag: 105) {
            item.state = lifeReminders ? .on : .off
        }
        if let item = menu.item(withTag: 106) {
            item.title = chatMenuTitle
        }
        updateLaunchAtLoginMenu()
    }

    private func updateLaunchAtLoginMenu() {
        guard #available(macOS 13.0, *) else {
            launchAtLoginItem?.title = "开机自启（需要 macOS 13+）"
            launchAtLoginItem?.state = .off
            return
        }
        let status = SMAppService.mainApp.status
        switch status {
        case .enabled:
            launchAtLoginItem?.title = "开机自启"
            launchAtLoginItem?.state = .on
        case .requiresApproval:
            launchAtLoginItem?.title = "开机自启（等待系统批准）"
            launchAtLoginItem?.state = .off
        default:
            launchAtLoginItem?.title = "开机自启"
            launchAtLoginItem?.state = .off
        }
    }

    private func ensureVisible() {
        if isHiddenByUser {
            isHiddenByUser = false
            panel.orderFrontRegardless()
            updateMenuStates()
            evaluate("window.PetAPI && window.PetAPI.setHidden(false)")
            evaluate("window.PetAPI && window.PetAPI.onShown()")
        }
    }

    @objc private func speakAction() {
        ensureVisible()
        evaluate("window.PetAPI && window.PetAPI.sayRandom()")
    }

    @objc private func feedAction() {
        ensureVisible()
        evaluate("window.PetAPI && window.PetAPI.feed()")
    }

    @objc private func toggleWanderAction() {
        autoWander.toggle()
        evaluate("window.PetAPI && window.PetAPI.setWandering(\(autoWander ? "true" : "false"))")
    }

    @objc private func recenterAction() {
        ensureVisible()
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let x = visible.midX - PetConfig.windowWidth / 2
        let y = visible.minY - PetConfig.screenBottomOverlap
        animateWindow(to: NSPoint(x: x, y: y))
        velocity = 0
        evaluate("window.PetAPI && window.PetAPI.onRecenter()")
    }

    @objc private func toggleVisibilityAction() {
        if isHiddenByUser {
            ensureVisible()
        } else {
            savePosition()
            isHiddenByUser = true
            evaluate("window.PetAPI && window.PetAPI.setHidden(true)")
            panel.orderOut(nil)
            updateMenuStates()
        }
    }

    @objc private func toggleLifeRemindersAction() {
        lifeReminders.toggle()
        UserDefaults.standard.set(lifeReminders, forKey: "lifeReminders")
        updateMenuStates()
        evaluate("window.PetAPI && window.PetAPI.setLifeReminders(\(lifeReminders ? "true" : "false"))")
        if lifeReminders {
            evaluate("window.PetAPI && window.PetAPI.checkLifeSchedule()")
        }
    }

    // MARK: DeepSeek chat & quota

    private var chatMenuTitle: String {
        "AI 对话（剩余 \(chatQuota) 次）"
    }

    private func hasDeepSeekKey() -> Bool {
        DeepSeekConfigStore.hasAPIKey()
    }

    @objc private func openChatAction() {
        if chatWindowController == nil {
            let controller = ChatWindowController(
                remaining: chatQuota,
                hasAPIKey: hasDeepSeekKey(),
                onConsumeQuota: { [weak self] in self?.consumeChatQuota() ?? false },
                onRequestFeed: { [weak self] in self?.feedAction() },
                onConfigureKey: { [weak self] in self?.configureDeepSeekAction() }
            )
            chatWindowController = controller
        }
        chatWindowController?.update(remaining: chatQuota, hasAPIKey: hasDeepSeekKey())
        chatWindowController?.present()
    }

    private func addChatQuota(_ amount: Int) {
        guard amount > 0 else { return }
        chatQuota = min(999, chatQuota + min(2, amount))
        UserDefaults.standard.set(chatQuota, forKey: "chatQuota")
        updateMenuStates()
        chatWindowController?.update(remaining: chatQuota, hasAPIKey: hasDeepSeekKey())
    }

    private func consumeChatQuota() -> Bool {
        guard chatQuota > 0 else { return false }
        chatQuota -= 1
        UserDefaults.standard.set(chatQuota, forKey: "chatQuota")
        updateMenuStates()
        chatWindowController?.update(remaining: chatQuota, hasAPIKey: hasDeepSeekKey())
        return true
    }

    @objc private func configureDeepSeekAction() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "配置 DeepSeek API"
        alert.informativeText = """
        模型：deepseek-flash（DeepSeek-V4.1-Flash）
        接口：https://api.deepseek.com/chat/completions

        API Key 只保存在本机，不会写入 Git：
        \(DeepSeekConfigStore.displayPath)
        """
        alert.alertStyle = .informational

        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 430, height: 26))
        field.placeholderString = "sk-..."
        field.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        alert.accessoryView = field
        alert.addButton(withTitle: "保存")
        alert.addButton(withTitle: "打开配置文件")
        alert.addButton(withTitle: "取消")
        alert.window.makeFirstResponder(field)

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            let key = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            do {
                try DeepSeekConfigStore.saveAPIKey(key)
                chatWindowController?.update(remaining: chatQuota, hasAPIKey: hasDeepSeekKey())
                if chatWindowController == nil && !key.isEmpty {
                    openChatAction()
                }
            } catch {
                let errorAlert = NSAlert()
                errorAlert.messageText = "保存 API Key 失败"
                errorAlert.informativeText = error.localizedDescription
                errorAlert.alertStyle = .warning
                errorAlert.runModal()
            }
        } else if response == .alertSecondButtonReturn {
            do {
                let url = try DeepSeekConfigStore.ensureTemplate()
                NSWorkspace.shared.open(url)
            } catch {
                let errorAlert = NSAlert()
                errorAlert.messageText = "无法打开配置文件"
                errorAlert.informativeText = error.localizedDescription
                errorAlert.alertStyle = .warning
                errorAlert.runModal()
            }
        }
    }

    @objc private func toggleSoundAction() {
        soundOn.toggle()
        UserDefaults.standard.set(soundOn, forKey: "soundOn")
        updateMenuStates()
        if soundOn { playSound("boop") }
        evaluate("window.PetAPI && window.PetAPI.setSound(\(soundOn ? "true" : "false"))")
    }

    @objc private func toggleLaunchAtLoginAction() {
        guard #available(macOS 13.0, *) else {
            let alert = NSAlert()
            alert.messageText = "需要 macOS 13 或更高版本"
            alert.informativeText = "系统登录项接口需要 macOS 13+。"
            alert.runModal()
            return
        }

        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
                updateLaunchAtLoginMenu()
                return
            default:
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法修改开机自启"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.runModal()
        }

        updateLaunchAtLoginMenu()
        if service.status == .requiresApproval {
            let alert = NSAlert()
            alert.messageText = "请在系统设置中允许小鲸开机自启"
            alert.informativeText = "打开「系统设置 → 通用 → 登录项与扩展」，在“允许在后台”中启用 ClaudePet。"
            alert.addButton(withTitle: "打开系统设置")
            alert.addButton(withTitle: "稍后")
            if alert.runModal() == .alertFirstButtonReturn {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
    }

    @objc private func aboutAction() {
        ensureVisible()
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "小鲸 · 桌面宠物"
        alert.informativeText = """
        一只爱吃白米饭的蓝鲸少女，会在你的桌面上散步、奔跑。

        · 单击她：听一句随机台词
        · 双击她：喂一碗白米饭
        · 右键她：打开快捷菜单，也可以找她聊 DeepSeek
        · 每喂一碗白米饭，按心情随机增加 0～2 次 AI 对话次数
        · 按「AI 对话」右边的剩余次数，消耗次数提问

        生活提醒默认按 10:00 上班、12:00 下班、14:00 上班、19:00 下班
        的作息推送，可在菜单栏「生活提醒」中关闭。

        形象直接取自你提供的蓝发鲸鱼少女原图，仅做背景抠图；
        可见大小限制在 3cm × 3cm 以内。
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "好呀")
        if let iconURL = Bundle.main.resourceURL?.appendingPathComponent("appicon.png"),
           let icon = NSImage(contentsOf: iconURL) {
            alert.icon = icon
        }
        alert.runModal()
    }

    @objc private func quitAction() {
        savePosition()
        NSApp.terminate(nil)
    }

    @objc private func showContextMenu() {
        ensureVisible()
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(makeMenuItem("说句话", action: #selector(speakAction)))
        menu.addItem(makeMenuItem("喂白米饭", action: #selector(feedAction)))
        let chat = makeMenuItem(chatMenuTitle, action: #selector(openChatAction))
        chat.tag = 106
        menu.addItem(chat)
        menu.addItem(makeMenuItem("配置 DeepSeek API…", action: #selector(configureDeepSeekAction)))
        menu.addItem(NSMenuItem.separator())
        let wander = makeMenuItem(autoWander ? "停止散步" : "开始散步",
                                  action: #selector(toggleWanderAction))
        menu.addItem(wander)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(makeMenuItem(isHiddenByUser ? "显示小鲸" : "隐藏小鲸",
                                  action: #selector(toggleVisibilityAction)))
        menu.addItem(makeMenuItem("开机自启", action: #selector(toggleLaunchAtLoginAction)))
        menu.addItem(makeMenuItem("退出", action: #selector(quitAction)))
        contextMenu = menu
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        contextMenu = nil
    }

    // MARK: Life reminders heartbeat

    private func startLifeHeartbeat() {
        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            self?.evaluate("window.PetAPI && window.PetAPI.checkLifeSchedule()")
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: Window movement

    private func startMoveLoop() {
        moveTimer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tickMovement()
        }
        RunLoop.main.add(moveTimer!, forMode: .common)
        lastMoveTime = CACurrentMediaTime()
    }

    private func tickMovement() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastMoveTime, 0.08)
        lastMoveTime = now
        guard !dragging, !isHiddenByUser, abs(velocity) > 0.5 else { return }
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = panel.frame
        var x = frame.origin.x + velocity * CGFloat(dt)

        let leftLimit = visible.minX - PetConfig.edgeSlack
        let rightLimit = visible.maxX - PetConfig.windowWidth + PetConfig.edgeSlack

        if x <= leftLimit {
            x = leftLimit
            velocity = abs(velocity)
            bounce()
        } else if x >= rightLimit {
            x = rightLimit
            velocity = -abs(velocity)
            bounce()
        }

        panel.setFrameOrigin(NSPoint(x: x, y: frame.origin.y))
        if smokeTest {
            smokeMotionSeen = true
            smokeMaxTravel = max(smokeMaxTravel, abs(x - smokeStartX))
        }
    }

    private func bounce() {
        let now = CACurrentMediaTime()
        guard now - lastBounceTime > 0.35 else { return }
        lastBounceTime = now
        evaluate("window.PetAPI && window.PetAPI.onBounce()")
    }

    private func animateWindow(to origin: NSPoint) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.55
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrameOrigin(origin)
        }
        savePosition(at: origin)
    }

    private func clampToVisibleScreen() {
        guard hasPositioned, let screen = panel.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = panel.frame
        var x = frame.origin.x
        let y = visible.minY - PetConfig.screenBottomOverlap
        x = min(max(x, visible.minX - PetConfig.edgeSlack),
                visible.maxX - PetConfig.windowWidth + PetConfig.edgeSlack)
        if x != frame.origin.x || y != frame.origin.y {
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    private func savePosition(at origin: NSPoint? = nil) {
        guard let point = origin ?? panel?.frame.origin else { return }
        UserDefaults.standard.set(Double(point.x), forKey: "petX")
        UserDefaults.standard.set(Double(point.y), forKey: "petY")
    }

    // MARK: Click-through hit testing

    private func startCursorTracking() {
        cursorTimer = Timer(timeInterval: 0.045, repeats: true) { [weak self] _ in
            self?.tickCursor()
        }
        RunLoop.main.add(cursorTimer!, forMode: .common)
    }

    private func tickCursor() {
        guard panel != nil, !dragging, !isHiddenByUser else {
            panel?.ignoresMouseEvents = false
            return
        }
        let point = NSEvent.mouseLocation
        let inside = hitRect.width > 1 && hitRect.height > 1 &&
                     hitRect.insetBy(dx: -8, dy: -8).contains(point)
        if panel.ignoresMouseEvents != !inside {
            panel.ignoresMouseEvents = !inside
        }
    }

    private func updateHitRect(from body: [String: Any]) {
        guard let x = number(body["x"]), let y = number(body["y"]),
              let w = number(body["w"]), let h = number(body["h"]) else { return }
        let frame = panel.frame
        // Web coordinates start at the top-left; AppKit screen coordinates start
        // at the bottom-left.
        hitRect = NSRect(x: frame.minX + x,
                         y: frame.minY + PetConfig.windowHeight - y - h,
                         width: w, height: h)
    }

    private func number(_ value: Any?) -> CGFloat? {
        if let n = value as? NSNumber { return CGFloat(truncating: n) }
        if let d = value as? Double { return CGFloat(d) }
        return nil
    }

    // MARK: Web bridge

    private func evaluate(_ js: String) {
        guard pageReady else { return }
        webView.evaluateJavaScript(js) { _, error in
            if let error = error {
                NSLog("ClaudePet JS error: \(error.localizedDescription)")
            }
        }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }

        switch type {
        case "ready":
            pageReady = true
            smokeStartX = panel.frame.origin.x
            evaluate("window.PetAPI && window.PetAPI.setWandering(\(autoWander ? "true" : "false"))")
            evaluate("window.PetAPI && window.PetAPI.setSound(\(soundOn ? "true" : "false"))")
            evaluate("window.PetAPI && window.PetAPI.setLifeReminders(\(lifeReminders ? "true" : "false"))")
            if snapshotMode { runSnapshots() }

        case "setMotion":
            velocity = CGFloat(number(body["vx"]) ?? 0)
            lastMoveTime = CACurrentMediaTime()

        case "hitbox":
            updateHitRect(from: body)

        case "dragStart":
            ensureVisible()
            dragging = true
            dragStartMouse = NSPoint(x: number(body["screenX"]) ?? 0,
                                     y: number(body["screenY"]) ?? 0)
            dragStartOrigin = panel.frame.origin
            velocity = 0
            panel.ignoresMouseEvents = false

        case "dragMove":
            guard dragging else { return }
            let mouse = NSPoint(x: number(body["screenX"]) ?? 0,
                                y: number(body["screenY"]) ?? 0)
            let dx = mouse.x - dragStartMouse.x
            let groundY = (panel.screen ?? NSScreen.main)?.visibleFrame.minY ?? 0
            panel.setFrameOrigin(NSPoint(x: dragStartOrigin.x + dx,
                                         y: groundY - PetConfig.screenBottomOverlap))

        case "dragEnd":
            dragging = false
            savePosition()
            panel.ignoresMouseEvents = true

        case "sound":
            if let name = body["name"] as? String { playSound(name) }

        case "addChatQuota":
            let amount = Int(number(body["amount"]) ?? 0)
            addChatQuota(amount)

        case "contextMenu":
            showContextMenu()

        case "settings":
            if let wandering = body["wandering"] as? Bool {
                autoWander = wandering
            }
            if let enabled = body["soundOn"] as? Bool {
                soundOn = enabled
                UserDefaults.standard.set(soundOn, forKey: "soundOn")
            }
            updateMenuStates()

        case "log":
            if let text = body["text"] as? String { NSLog("ClaudePet: \(text)") }

        default:
            break
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        NSLog("ClaudePet: pet page loaded")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        NSLog("ClaudePet: navigation failed: \(error.localizedDescription)")
    }

    // MARK: Sound

    private func loadSounds() {
        guard let resourceURL = Bundle.main.resourceURL else { return }
        for name in ["boop", "munch", "happy", "pop"] {
            let url = resourceURL.appendingPathComponent("sounds/\(name).wav")
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            if let sound = NSSound(contentsOf: url, byReference: true) {
                sound.volume = 0.24
                sounds[name] = sound
            }
        }
    }

    private func playSound(_ name: String) {
        guard soundOn, let sound = sounds[name] else { return }
        if sound.isPlaying { sound.stop() }
        sound.play()
    }

    // MARK: Screen changes

    private func registerScreenNotifications() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.clampToVisibleScreen()
        }
    }

    // MARK: Smoke test (used for automated integration checks)

    private func runSmokeTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.evaluate("window.PetAPI && window.PetAPI.debugWalk()")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) { [weak self] in
            guard let self = self else { return }
            NSLog("ClaudePet smoke: pageReady=\(self.pageReady) visible=\(self.panel.isVisible) hit=\(self.hitRect) sounds=\(self.sounds.count) moving=\(self.smokeMotionSeen) travel=\(Int(self.smokeMaxTravel))")
            // Fake a 19:00 Shanghai timestamp so the time-aware reminder path runs
            // without waiting for the real clock. 2030 keeps it away from today's key.
            self.evaluate("try { localStorage.clear(); } catch (e) {}; window.PetAPI && window.PetAPI.checkLifeSchedule(new Date('2030-01-01T19:00:00+08:00'))")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("(document.getElementById('bubbleText').textContent || '') + ' | ' + document.getElementById('bubble').className") { result, _ in
                NSLog("ClaudePet smoke life bubble: \(String(describing: result))")
            }
            self.evaluate("document.getElementById('hitArea').dispatchEvent(new MouseEvent('click', {bubbles:true, detail:1}))")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.1) { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("(document.getElementById('bubbleText').textContent || '') + ' | ' + document.getElementById('bubble').className") { result, _ in
                NSLog("ClaudePet smoke click bubble: \(String(describing: result))")
            }
            self.evaluate("window.PetAPI && window.PetAPI.feed()")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 7.6) { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("document.getElementById('petWrap').className") { result, _ in
                NSLog("ClaudePet smoke eat class: \(String(describing: result))")
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.2) { [weak self] in
            self?.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'addChatQuota', amount:2})")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.6) { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("document.getElementById('bubbleText').textContent || ''") { result, _ in
                NSLog("ClaudePet smoke quota=\(self.chatQuota) bubble=\(String(describing: result))")
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: Snapshot mode (used for automated visual review)

    private func runSnapshots() {
        guard let dir = ProcessInfo.processInfo.environment["PET_SNAPSHOT_DIR"] else { return }
        let fm = FileManager.default
        try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        captureNextSnapshot(into: dir)
    }

    private func captureNextSnapshot(into dir: String) {
        guard snapshotIndex < snapshotStates.count else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                NSApp.terminate(nil)
            }
            return
        }
        let state = snapshotStates[snapshotIndex]
        let js: String
        switch state.0 {
        case "eat":
            js = "window.PetAPI.preview('eat')"
        case "talk":
            js = "window.PetAPI.preview('talk')"
        default:
            js = "window.PetAPI.preview('\(state.0)')"
        }
        evaluate(js)
        DispatchQueue.main.asyncAfter(deadline: .now() + state.1) { [weak self] in
            guard let self = self else { return }
            let config = WKSnapshotConfiguration()
            config.rect = CGRect(x: 0, y: 0,
                                 width: PetConfig.windowWidth,
                                 height: PetConfig.windowHeight)
            config.afterScreenUpdates = true
            self.webView.takeSnapshot(with: config) { image, error in
                if let error = error {
                    NSLog("ClaudePet snapshot error: \(error.localizedDescription)")
                }
                if let image = image,
                   let tiff = image.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    let path = "\(dir)/preview-\(state.0).png"
                    try? png.write(to: URL(fileURLWithPath: path))
                    NSLog("ClaudePet snapshot: \(path)")
                }
                self.snapshotIndex += 1
                self.captureNextSnapshot(into: dir)
            }
        }
    }
}

// MARK: - CLI helpers for login item setup

private func performLoginItemCLIIfRequested() -> Bool {
    let args = CommandLine.arguments
    guard let flag = args.first(where: { $0.hasPrefix("--login-item") || $0 == "--login-status" }) else {
        return false
    }

    guard #available(macOS 13.0, *) else {
        print("login-item:unsupported")
        exit(2)
    }

    let service = SMAppService.mainApp
    do {
        if flag == "--login-status" {
            print("login-item:status=\(statusName(service.status))")
            exit(0)
        } else if flag == "--login-item-enable" {
            if service.status != .enabled {
                try service.register()
            }
            print("login-item:status=\(statusName(service.status))")
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
            exit(service.status == .enabled ? 0 : 3)
        } else if flag == "--login-item-disable" {
            if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
            print("login-item:status=\(statusName(service.status))")
            exit(0)
        }
    } catch {
        print("login-item:error=\(error.localizedDescription)")
        exit(1)
    }
    return false
}

@available(macOS 13.0, *)
private func statusName(_ status: SMAppService.Status) -> String {
    switch status {
    case .notRegistered: return "notRegistered"
    case .enabled: return "enabled"
    case .requiresApproval: return "requiresApproval"
    case .notFound: return "notFound"
    @unknown default: return "unknown(\(status.rawValue))"
    }
}

// MARK: - Entry point

_ = performLoginItemCLIIfRequested()

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
