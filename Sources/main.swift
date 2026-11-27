import Cocoa
import WebKit
import ServiceManagement

// MARK: - Constants

private enum PetConfig {
    /// Invisible canvas. It is deliberately larger than the character so the
    /// pet and its bubble can reach every screen edge.
    static let windowWidth: CGFloat = 560
    static let windowHeight: CGFloat = 440
    /// CSS `cm` is defined as 96 px per inch; these are the unscaled sizes of
    /// the 3cm x 2.78cm artwork in points (CSS px == points here).
    static let basePetWidth: CGFloat = 3.0 / 2.54 * 96.0
    static let basePetHeight: CGFloat = 2.78 / 2.54 * 96.0
    static let petBottomOverlap: CGFloat = 6
}

// MARK: - Panel

/// A borderless, non-activating panel so clicking the pet does not steal focus
/// from whatever the user is working on.
final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    private(set) var dragMouseDown: NSPoint?
    private(set) var dragPointer: NSPoint?
    var traceDragGeometry = false
    var traceRoamGeometry = false
    var roamExpectedOrigin: NSPoint?
    /// Last position chosen by the app. AppKit may later replay a stale
    /// window-server position while the canvas straddles two displays.
    var desiredOrigin: NSPoint?

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        var constrained = super.constrainFrameRect(frameRect, to: screen)
        // A delayed screen-layout adjustment can carry an old frame back from
        // the window server while the transparent canvas straddles displays.
        // The app's latest position is authoritative during both dragging
        // and autonomous movement.
        if let desired = desiredOrigin {
            constrained.origin = desired
        }
        if traceRoamGeometry {
            if let expected = roamExpectedOrigin,
               abs(frameRect.origin.x - expected.x) > 2 || abs(frameRect.origin.y - expected.y) > 2 {
                NSLog("ClaudePet roamTrace UNREQUESTED_CONSTRAIN input=\(frameRect.origin) expected=\(expected) screen=\(String(describing: screen?.localizedName)) stack=\(Thread.callStackSymbols.prefix(24))")
            }
        }
        if traceDragGeometry {
            NSLog("ClaudePet dragTrace CONSTRAIN input=\(frameRect) output=\(constrained) screen=\(String(describing: screen?.localizedName)) current=\(frame)")
        }
        return constrained
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            let point = convertPoint(toScreen: event.locationInWindow)
            dragMouseDown = point
            dragPointer = point
        case .leftMouseDragged, .leftMouseUp:
            dragPointer = convertPoint(toScreen: event.locationInWindow)
        default:
            break
        }
        super.sendEvent(event)
    }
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
    /// Target window origin in canonical screen space (see `canonicalPoint`).
    private var moveTarget: CGPoint?
    private var moveSpeed: CGFloat = 0
    private var lastMoveTime = CACurrentMediaTime()
    private var lastPosReport: CFTimeInterval = 0
    private var dragging = false
    private var dragStartMouse = NSPoint.zero
    private var dragStartOrigin = NSPoint.zero
    private var usesSyntheticDrag = false
    private var dragScreenTop: CGFloat = 0
    /// Visual top of the pet at drag start, in global desktop space. Near
    /// the top edge the pet slides inside the canvas, so the window moves more
    /// slowly than the pointer; tracking the visual position keeps them in sync.
    private var dragStartPetTop: CGFloat = 0
    private let traceDrag = ProcessInfo.processInfo.environment["PET_TRACE_DRAG"] == "1"
    private let traceRoam = ProcessInfo.processInfo.environment["PET_TRACE_ROAM"] == "1"
    private let roamProbeEdge = ProcessInfo.processInfo.environment["PET_PROBE_ROAM_EDGE"]
    private var dragTraceScreen: NSScreen?
    private var dragTraceRequest: NSPoint?
    private var dragTraceSequence = 0
    private var roamTraceRequest: NSPoint?
    /// Display the pet currently belongs to. Positions are global now, so
    /// this no longer picks a coordinate basis; it selects which screen's
    /// work area supplies the movement bounds, keep-out and bubble layout.
    private var activeScreen: NSScreen?
    private var motionScreen: NSScreen? {
        activeScreen ?? panel?.screen ?? NSScreen.main
    }

    /// Interactive region of the pet in window-local AppKit coordinates
    /// (bottom-left origin). It is converted to screen space on every poll so
    /// the hit area follows the window while it moves.
    private var hitboxLocal = NSRect.zero
    private var hitRect = NSRect.zero

    private var soundOn: Bool
    private var lifeReminders: Bool
    private var freeRoam: Bool
    private var petScale: CGFloat
    private var sizeMenuItems: [NSMenuItem] = []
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
    private var debugDrop = false
    private var debugDrag = false
    private var debugLayout = false
    private var debugEdge = false
    private var debugTopDrag = false
    private var debugLeftDrag = false
    private var debugMultiScreen = false
    private var debugCrossDrag = false
    private var debugRightLimit = false
    private var smokeStartX: CGFloat = 0
    private var smokeStartY: CGFloat = 0
    private var smokeMaxTravel: CGFloat = 0
    private var smokeMaxTravelY: CGFloat = 0
    private var smokeMotionSeen = false
    private var snapshotIndex = 0
    private var snapshotStates: [(String, Double)] = [
        ("idle", 0.7), ("walk", 0.9), ("run", 0.9), ("float", 1.0),
        ("eat", 1.8), ("talk", 1.0), ("life", 1.0), ("happy", 1.0)
    ]

    override init() {
        soundOn = UserDefaults.standard.object(forKey: "soundOn") as? Bool ?? true
        lifeReminders = UserDefaults.standard.object(forKey: "lifeReminders") as? Bool ?? true
        freeRoam = UserDefaults.standard.object(forKey: "freeRoam") as? Bool ?? true
        petScale = min(max(CGFloat(UserDefaults.standard.object(forKey: "petScale") as? Double ?? 1.0), 0.8), 1.5)
        chatQuota = max(0, UserDefaults.standard.integer(forKey: "chatQuota"))
        autoWander = UserDefaults.standard.object(forKey: "autoWander") as? Bool ?? true
        super.init()
    }

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        snapshotMode = ProcessInfo.processInfo.environment["PET_SNAPSHOT_DIR"] != nil
        smokeTest = ProcessInfo.processInfo.environment["PET_SMOKE_TEST"] == "1"
        debugDrop = ProcessInfo.processInfo.environment["PET_DEBUG_DROP"] == "1"
        debugDrag = ProcessInfo.processInfo.environment["PET_DEBUG_DRAG"] == "1"
        debugLayout = ProcessInfo.processInfo.environment["PET_DEBUG_LAYOUT"] == "1"
        debugEdge = ProcessInfo.processInfo.environment["PET_DEBUG_EDGE"] == "1"
        debugTopDrag = ProcessInfo.processInfo.environment["PET_DEBUG_TOPDRAG"] == "1"
        debugLeftDrag = ProcessInfo.processInfo.environment["PET_DEBUG_LEFTDRAG"] == "1"
        debugMultiScreen = ProcessInfo.processInfo.environment["PET_DEBUG_MULTISCREEN"] == "1"
        debugCrossDrag = ProcessInfo.processInfo.environment["PET_DEBUG_CROSSDRAG"] == "1"
        debugRightLimit = ProcessInfo.processInfo.environment["PET_DEBUG_RIGHTLIMIT"] == "1"
        buildPanel()
        panel.traceRoamGeometry = traceRoam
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
        if debugDrop {
            runDropTest()
        }
        if debugDrag {
            runDragTest()
        }
        if debugLayout {
            runLayoutTest()
        }
        if debugEdge {
            runEdgeProbe()
        }
        if debugTopDrag {
            runTopDragProbe()
        }
        if debugLeftDrag {
            runLeftDragProbe()
        }
        if debugMultiScreen {
            runMultiScreenProbe()
        }
        if debugCrossDrag {
            runCrossDragProbe()
        }
        if debugRightLimit {
            runRightLimitProbe()
        }
        if roamProbeEdge == "left" || roamProbeEdge == "right" {
            runRoamEdgeProbe()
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
        if traceRoam {
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeScreenNotification, object: panel, queue: .main
            ) { [weak self] _ in
                guard let self = self else { return }
                NSLog("ClaudePet roamTrace SCREEN_CHANGED actual=\(self.panel.frame.origin) requested=\(String(describing: self.roamTraceRequest)) screen=\(String(describing: self.panel.screen?.localizedName)) stack=\(Thread.callStackSymbols.prefix(24))")
            }
            NotificationCenter.default.addObserver(
                forName: NSWindow.didMoveNotification, object: panel, queue: .main
            ) { [weak self] _ in
                guard let self = self, let requested = self.roamTraceRequest else { return }
                let actual = self.panel.frame.origin
                if abs(actual.x - requested.x) > 2 || abs(actual.y - requested.y) > 2 {
                    NSLog("ClaudePet roamTrace UNREQUESTED_MOVE actual=\(actual) requested=\(requested) target=\(String(describing: self.moveTarget)) active=\(String(describing: self.activeScreen?.localizedName)) screen=\(String(describing: self.panel.screen?.localizedName)) stack=\(Thread.callStackSymbols.prefix(24))")
                }
            }
        }
        if traceDrag {
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeScreenNotification, object: panel, queue: .main
            ) { [weak self] _ in
                guard let self = self, self.dragging else { return }
                NSLog("ClaudePet dragTrace SCREEN_CHANGED frame=\(self.panel.frame) screen=\(String(describing: self.panel.screen?.localizedName)) lastRequest=\(String(describing: self.dragTraceRequest)) stack=\(Thread.callStackSymbols.prefix(12))")
            }
            NotificationCenter.default.addObserver(
                forName: NSWindow.didMoveNotification, object: panel, queue: .main
            ) { [weak self] _ in
                guard let self = self, self.dragging else { return }
                let actual = self.panel.frame.origin
                let requested = self.dragTraceRequest
                let mismatch = requested.map {
                    abs(actual.x - $0.x) > 1 || abs(actual.y - $0.y) > 1
                } ?? true
                NSLog("ClaudePet dragTrace DID_MOVE actual=\(actual) lastRequest=\(String(describing: requested)) mismatch=\(mismatch) sequence=\(self.dragTraceSequence) screen=\(String(describing: self.panel.screen?.localizedName))")
                if mismatch {
                    NSLog("ClaudePet dragTrace MOVE_STACK \(Thread.callStackSymbols.prefix(18))")
                }
            }
        }
        placeAtInitialPosition()
        panel.orderFrontRegardless()
        panel.ignoresMouseEvents = true
    }

    private func placeAtInitialPosition() {
        guard let mainScreen = NSScreen.main else { return }
        let canRestore = !smokeTest &&
            UserDefaults.standard.integer(forKey: "petLayoutVersion") == 2
        let savedX = canRestore ? UserDefaults.standard.object(forKey: "petX") as? Double : nil
        let savedY = canRestore ? UserDefaults.standard.object(forKey: "petY") as? Double : nil
        let mouseScreen = NSScreen.screens.first { screen in
            screen.frame.contains(NSEvent.mouseLocation)
        }
        // Find the screen that contains the saved horizontal position. With no
        // saved position, use the screen under the pointer so she appears
        // wherever the user is working.
        var targetScreen = mouseScreen ?? mainScreen
        if let savedX = savedX {
            let centerX = CGFloat(savedX) + PetConfig.windowWidth / 2
            if let matched = NSScreen.screens.first(where: { screen in
                centerX >= screen.frame.minX && centerX <= screen.frame.maxX
            }) {
                targetScreen = matched
            }
        }

        activeScreen = targetScreen
        let visible = targetScreen.visibleFrame
        let bounds = globalBounds(in: visible)
        var point = bottomRightPoint(in: visible)
        if let savedX = savedX, let savedY = savedY {
            let restored = globalPoint(
                NSPoint(x: CGFloat(savedX), y: CGFloat(savedY))
            )
            if restored.x >= bounds.minX && restored.x <= bounds.maxX &&
               restored.y >= bounds.minY && restored.y <= bounds.maxY {
                point = restored
            }
        }
        setPanelOrigin(globalOrigin(point))
        UserDefaults.standard.set(2, forKey: "petLayoutVersion")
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
        let roam = makeMenuItem("自由漫游", action: #selector(toggleFreeRoamAction))
        roam.tag = 107
        menu.addItem(roam)
        let size = NSMenuItem(title: "宠物大小", action: nil, keyEquivalent: "")
        size.submenu = makePetSizeMenu(track: true)
        menu.addItem(size)
        menu.addItem(makeMenuItem("回到屏幕右下角", action: #selector(bottomRightAction)))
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

    private static let petScalePresets: [(title: String, scale: CGFloat, tag: Int)] = [
        ("小 80%", 0.8, 201),
        ("标准 100%", 1.0, 202),
        ("大 120%", 1.2, 203),
        ("特大 150%", 1.5, 204)
    ]

    private func makePetSizeMenu(track: Bool) -> NSMenu {
        let submenu = NSMenu()
        var items: [NSMenuItem] = []
        for preset in Self.petScalePresets {
            let item = makeMenuItem(preset.title, action: #selector(changePetScaleAction(_:)))
            item.tag = preset.tag
            item.state = abs(petScale - preset.scale) < 0.01 ? .on : .off
            submenu.addItem(item)
            items.append(item)
        }
        if track {
            sizeMenuItems = items
        }
        return submenu
    }

    @objc private func changePetScaleAction(_ sender: NSMenuItem) {
        guard let preset = Self.petScalePresets.first(where: { $0.tag == sender.tag }) else { return }
        applyPetScale(preset.scale)
    }

    private func applyPetScale(_ value: CGFloat) {
        let clamped = min(max(value, 0.8), 1.5)
        petScale = clamped
        UserDefaults.standard.set(Double(clamped), forKey: "petScale")
        evaluate("window.PetAPI && window.PetAPI.setScale(\(clamped))")
        clampToVisibleScreen()
        updateMenuStates()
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
        if let item = menu.item(withTag: 107) {
            item.state = freeRoam ? .on : .off
        }
        for item in sizeMenuItems {
            guard let preset = Self.petScalePresets.first(where: { $0.tag == item.tag }) else { continue }
            item.state = abs(petScale - preset.scale) < 0.01 ? .on : .off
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

    @objc private func toggleFreeRoamAction() {
        freeRoam.toggle()
        UserDefaults.standard.set(freeRoam, forKey: "freeRoam")
        updateMenuStates()
        evaluate("window.PetAPI && window.PetAPI.setFreeRoam(\(freeRoam ? "true" : "false"))")
    }

    @objc private func bottomRightAction() {
        NSLog("ClaudePet: 回到屏幕右下角")
        ensureVisible()
        guard let screen = motionScreen else { return }
        // Lock the coordinate space to the screen we are about to use. Without
        // this a stale activeScreen could move the pet using another display's
        // visible frame, which looks like the menu item did nothing.
        activeScreen = screen
        let visible = screen.visibleFrame
        moveTarget = nil
        let origin = globalOrigin(bottomRightPoint(in: visible))
        setPanelOrigin(origin)
        savePosition(at: origin)
        reportPosition(force: true)
        sendMetrics()
        evaluate("window.PetAPI && window.PetAPI.onRecenter()")
    }

    @objc private func toggleVisibilityAction() {
        if isHiddenByUser {
            ensureVisible()
        } else {
            savePosition()
            isHiddenByUser = true
            moveTarget = nil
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
        let roam = makeMenuItem("自由漫游", action: #selector(toggleFreeRoamAction))
        roam.state = freeRoam ? .on : .off
        menu.addItem(roam)
        let size = NSMenuItem(title: "宠物大小", action: nil, keyEquivalent: "")
        size.submenu = makePetSizeMenu(track: false)
        menu.addItem(size)
        menu.addItem(makeMenuItem("回到屏幕右下角", action: #selector(bottomRightAction)))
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

    /// Canonical space shared with the web layer: origin at the visible
    /// frame's top-left, y grows downward, and the point is the window's
    /// top-left corner. Windows uses the same convention via Electron bounds.
    /// The pet is centred in the canvas, so the padding is derived from the
    /// current scale; the canvas may extend off-screen to let the pet reach
    /// every screen edge.
    /// Canonical point placing the pet near the bottom-right corner of the
    /// screen, with the same 28px inset used for the initial position.
    private func bottomRightPoint(in visible: NSRect) -> CGPoint {
        let petWidth = PetConfig.basePetWidth * petScale
        let rect = globalRect(of: visible)
        return CGPoint(
            x: rect.minX + rect.width - 28 - (PetConfig.windowWidth + petWidth) / 2,
            y: globalBounds(in: visible).maxY
        )
    }

    private func canonicalBounds(in visible: NSRect) -> CGRect {
        let petWidth = PetConfig.basePetWidth * petScale
        let petHeight = PetConfig.basePetHeight * petScale
        let padX = (PetConfig.windowWidth - petWidth) / 2
        let padY = (PetConfig.windowHeight - petHeight) / 2
        let minX = -padX
        let maxX = visible.width - PetConfig.windowWidth + padX
        // The window itself must stay on screen vertically; the web layer
        // slides the pet up inside the canvas when it reaches the top.
        let minY: CGFloat = 0
        let maxY = visible.height - PetConfig.windowHeight + padY + PetConfig.petBottomOverlap
        return CGRect(x: minX,
                      y: minY,
                      width: max(0, maxX - minX),
                      height: max(0, maxY - minY))
    }

    private func canonicalPoint(_ origin: NSPoint, in visible: NSRect) -> CGPoint {
        CGPoint(x: origin.x - visible.minX,
                y: visible.maxY - origin.y - PetConfig.windowHeight)
    }

    private func canonicalOrigin(_ point: CGPoint, in visible: NSRect) -> NSPoint {
        NSPoint(x: visible.minX + point.x,
                y: visible.maxY - point.y - PetConfig.windowHeight)
    }

    // MARK: Global coordinate space
    //
    // Canonical space above is screen-local: the same window origin maps to a
    // different point on each display. That is why the pet shook at a display
    // boundary — switching `activeScreen` changed the coordinate basis of the
    // position reported to the web layer even though the window never moved.
    // Global space is the union of all screens' visible frames, so a window
    // origin has exactly one point everywhere. Only the web bridge, wandering
    // clamping and dragging use it; the debug probes also use local space.

    /// AppKit origin of the global space (union of all visible frames).
    private var globalMinX: CGFloat {
        NSScreen.screens.map { $0.visibleFrame.minX }.min() ?? 0
    }
    private var globalMaxY: CGFloat {
        NSScreen.screens.map { $0.visibleFrame.maxY }.max() ?? 0
    }

    /// A screen's visible frame in global space (y grows downward).
    private func globalRect(of visible: NSRect) -> CGRect {
        CGRect(x: visible.minX - globalMinX,
               y: globalMaxY - visible.maxY,
               width: visible.width,
               height: visible.height)
    }

    /// Window origin (AppKit, bottom-left) -> global point (top-left, y down).
    private func globalPoint(_ origin: NSPoint) -> CGPoint {
        CGPoint(x: origin.x - globalMinX,
                y: globalMaxY - origin.y - PetConfig.windowHeight)
    }

    /// Global point -> window origin. Inverse of `globalPoint`.
    private func globalOrigin(_ point: CGPoint) -> NSPoint {
        NSPoint(x: globalMinX + point.x,
                y: globalMaxY - point.y - PetConfig.windowHeight)
    }

    /// Allowed window-origin range for one screen, expressed in global space.
    private func globalBounds(in visible: NSRect) -> CGRect {
        let rect = globalRect(of: visible)
        let petWidth = PetConfig.basePetWidth * petScale
        let petHeight = PetConfig.basePetHeight * petScale
        let padX = (PetConfig.windowWidth - petWidth) / 2
        let padY = (PetConfig.windowHeight - petHeight) / 2
        let minX = rect.minX - padX
        let maxX = rect.maxX - PetConfig.windowWidth + padX
        let minY = rect.minY
        let maxY = rect.maxY - PetConfig.windowHeight + padY + PetConfig.petBottomOverlap
        return CGRect(x: minX, y: minY,
                      width: max(0, maxX - minX),
                      height: max(0, maxY - minY))
    }

    /// The canvas padding above the character, scaled with the pet.
    private var petPadY: CGFloat {
        max(0, (PetConfig.windowHeight - PetConfig.basePetHeight * petScale) / 2)
    }

    /// Visual top of the character for a window origin. For `y < pad` the web
    /// layer lifts the character inside the canvas. Outside that band the
    /// visual top and the window move at the same speed.
    private func petVisualTop(_ y: CGFloat) -> CGFloat {
        let pad = petPadY
        return y + min(pad, max(0, y))
    }

    /// Inverse of `petVisualTop`, used while dragging so the character tracks
    /// the pointer even when the window has reached the top of the screen.
    private func windowY(forPetTop top: CGFloat) -> CGFloat {
        let pad = petPadY
        return top < 0 ? top : top <= pad * 2 ? top / 2 : top - pad
    }

    /// While dragging across displays the canvas may leave the current
    /// screen entirely, so horizontal clamping uses the union of all screens.
    /// Absolute window-origin limits across all displays. These are global
    /// screen coordinates; do not apply them to canonical (screen-relative)
    /// points.
    private var globalDragXBounds: (min: CGFloat, max: CGFloat) {
        let padX = max(0, (PetConfig.windowWidth - PetConfig.basePetWidth * petScale) / 2)
        let minX = NSScreen.screens.map { $0.visibleFrame.minX }.min() ?? 0
        let maxX = NSScreen.screens.map { $0.visibleFrame.maxX }.max() ?? 0
        return (minX - padX, maxX - PetConfig.windowWidth + padX)
    }

    /// AppKit snaps window origins to whole points. Rounding here avoids
    /// writing the same fractional origin on every movement tick, which made
    /// the pet shimmer when its target sat on the screen edge.
    private func setPanelOrigin(_ origin: NSPoint, source: StaticString = #function) {
        let rounded = NSPoint(x: round(origin.x), y: round(origin.y))
        panel.desiredOrigin = rounded
        if traceRoam {
            roamTraceRequest = rounded
            panel.roamExpectedOrigin = rounded
        }
        if panel.frame.origin != rounded {
            if traceDrag && dragging {
                dragTraceSequence += 1
                dragTraceRequest = rounded
                NSLog("ClaudePet dragTrace SET source=\(source) sequence=\(dragTraceSequence) from=\(panel.frame.origin) requested=\(rounded)")
            }
            panel.setFrameOrigin(rounded)
        }
    }

    private func screen(containingOrNearest point: NSPoint) -> NSScreen? {
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) {
            return screen
        }
        return NSScreen.screens.min { lhs, rhs in
            screenDistance(lhs.frame, point) < screenDistance(rhs.frame, point)
        }
    }

    private func screenDistance(_ rect: NSRect, _ point: NSPoint) -> CGFloat {
        let dx = max(max(rect.minX - point.x, 0), point.x - rect.maxX)
        let dy = max(max(rect.minY - point.y, 0), point.y - rect.maxY)
        return hypot(dx, dy)
    }

    private func tickMovement() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastMoveTime, 0.08)
        lastMoveTime = now
        guard !dragging, !isHiddenByUser, let target = moveTarget else { return }
        guard let screen = motionScreen else { return }
        let visible = screen.visibleFrame
        let bounds = globalBounds(in: visible)
        let clamped = CGPoint(x: min(max(target.x, bounds.minX), bounds.maxX),
                              y: min(max(target.y, bounds.minY), bounds.maxY))
        let destination = globalOrigin(clamped)
        let current = panel.frame.origin
        let dx = destination.x - current.x
        let dy = destination.y - current.y
        let distance = hypot(dx, dy)
        let step = max(1, moveSpeed) * CGFloat(dt)

        if distance <= max(1.5, step) {
            setPanelOrigin(destination)
            moveTarget = nil
            reportPosition(force: true)
            evaluate("window.PetAPI && window.PetAPI.onArrived()")
        } else {
            let factor = step / distance
            setPanelOrigin(NSPoint(x: current.x + dx * factor,
                                   y: current.y + dy * factor))
            // The bubble and the lift state are driven by onPosition. During
            // movement report every frame so the speech box never lingers in
            // the old spot near an edge.
            reportPosition(force: true)
        }

        if smokeTest {
            smokeMotionSeen = true
            smokeMaxTravel = max(smokeMaxTravel, abs(panel.frame.origin.x - smokeStartX))
            smokeMaxTravelY = max(smokeMaxTravelY, abs(panel.frame.origin.y - smokeStartY))
        }
    }

    private func runRoamEdgeProbe() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self = self, let edge = self.roamProbeEdge else { return }
            let screens = NSScreen.screens
            guard let screen = screens.first(where: { candidate in
                screens.contains(where: { neighbor in
                    edge == "right"
                        ? abs(candidate.frame.maxX - neighbor.frame.minX) < 2 && neighbor !== candidate
                        : abs(candidate.frame.minX - neighbor.frame.maxX) < 2 && neighbor !== candidate
                })
            }) else {
                NSLog("ClaudePet roamTrace PROBE no adjacent screen for edge=\(edge)")
                return
            }
            self.activeScreen = screen
            let bounds = self.globalBounds(in: screen.visibleFrame)
            let targetX = edge == "left" ? bounds.minX : bounds.maxX
            let startX = edge == "left" ? min(targetX + 180, bounds.maxX)
                                        : max(targetX - 180, bounds.minX)
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self = self else { return }
                self.moveTarget = nil
                self.setPanelOrigin(self.globalOrigin(CGPoint(x: startX, y: bounds.maxY)))
                self.reportPosition(force: true)
                self.moveTarget = CGPoint(x: targetX, y: bounds.maxY)
                self.moveSpeed = 56
                self.lastMoveTime = CACurrentMediaTime()
                NSLog("ClaudePet roamTrace PROBE edge=\(edge) start=\(startX) target=\(targetX) active=\(screen.localizedName) screens=\(NSScreen.screens.map { $0.localizedName })")
            }
        }
    }

    private func animateWindow(to origin: NSPoint) {
        if traceDrag {
            NSLog("ClaudePet dragTrace ANIMATE from=\(panel.frame.origin) target=\(origin) dragging=\(dragging)")
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.55
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrameOrigin(origin)
        }, completionHandler: { [weak self] in
            guard let self = self, !self.dragging else { return }
            self.savePosition(at: origin)
            self.reportPosition(force: true)
        })
    }

    private func clampToVisibleScreen() {
        guard hasPositioned, let screen = motionScreen else { return }
        let visible = screen.visibleFrame
        let bounds = globalBounds(in: visible)
        var point = globalPoint(panel.frame.origin)
        point.x = min(max(point.x, bounds.minX), bounds.maxX)
        point.y = min(max(point.y, bounds.minY), bounds.maxY)
        moveTarget = nil
        setPanelOrigin(globalOrigin(point))
        sendMetrics()
        reportPosition(force: true)
    }

    private func savePosition(at origin: NSPoint? = nil) {
        guard let point = origin ?? panel?.frame.origin else { return }
        UserDefaults.standard.set(Double(point.x), forKey: "petX")
        UserDefaults.standard.set(Double(point.y), forKey: "petY")
    }

    // MARK: Pet position bridge

    private func sendMetrics() {
        guard pageReady, let screen = motionScreen else { return }
        let visible = screen.visibleFrame
        let bounds = globalBounds(in: visible)
        let rect = globalRect(of: visible)
        // All values are in global space. `screenRect` locates the current
        // screen within that space so the web layer can still size the
        // keep-out and bubble against the display the pet is actually on.
        let payload: [String: Any] = [
            "screen": ["w": Double(visible.width), "h": Double(visible.height)],
            "screenRects": NSScreen.screens.map { screen in
                let area = globalRect(of: screen.visibleFrame)
                return ["x": Double(area.minX), "y": Double(area.minY),
                        "w": Double(area.width), "h": Double(area.height)]
            },
            "screenRect": [
                "x": Double(rect.minX), "y": Double(rect.minY),
                "w": Double(rect.width), "h": Double(rect.height)
            ],
            "bounds": [
                "minX": Double(bounds.minX),
                "minY": Double(bounds.minY),
                "maxX": Double(bounds.maxX),
                "maxY": Double(bounds.maxY)
            ],
            "groundY": Double(bounds.maxY)
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }
        let point = globalPoint(panel.frame.origin)
        evaluate("window.PetAPI && window.PetAPI.setMetrics(\(json), \(point.x), \(point.y))")
    }

    private func reportPosition(force: Bool = false) {
        guard pageReady else { return }
        let now = CACurrentMediaTime()
        if !force && now - lastPosReport < 0.15 { return }
        lastPosReport = now
        // Global point has a single value for a given window origin, so this
        // no longer depends on which screen `motionScreen` currently resolves
        // to. Crossing a display boundary cannot change the reported position.
        let point = globalPoint(panel.frame.origin)
        evaluate("window.PetAPI && window.PetAPI.onPosition(\(point.x), \(point.y))")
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
        refreshHitRect()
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
        // Web coordinates start at the top-left; AppKit window coordinates
        // start at the bottom-left. Keep the rect window-local so it follows
        // the window while it moves.
        hitboxLocal = NSRect(x: x,
                             y: PetConfig.windowHeight - y - h,
                             width: w, height: h)
        refreshHitRect()
    }

    private func refreshHitRect() {
        guard panel != nil else { return }
        let frame = panel.frame
        hitRect = NSRect(x: frame.minX + hitboxLocal.minX,
                         y: frame.minY + hitboxLocal.minY,
                         width: hitboxLocal.width,
                         height: hitboxLocal.height)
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
            smokeStartY = panel.frame.origin.y
            evaluate("window.PetAPI && window.PetAPI.setScale(\(petScale))")
            sendMetrics()
            reportPosition(force: true)
            evaluate("window.PetAPI && window.PetAPI.setWandering(\(autoWander ? "true" : "false"))")
            evaluate("window.PetAPI && window.PetAPI.setSound(\(soundOn ? "true" : "false"))")
            evaluate("window.PetAPI && window.PetAPI.setLifeReminders(\(lifeReminders ? "true" : "false"))")
            evaluate("window.PetAPI && window.PetAPI.setFreeRoam(\(freeRoam ? "true" : "false"))")
            if snapshotMode { runSnapshots() }

        case "moveTo":
            guard let x = number(body["x"]), let y = number(body["y"]) else { break }
            guard let screen = motionScreen else { break }
            // Web targets are global points; clamp against the current
            // screen's global bounds before feeding the movement loop.
            let bounds = globalBounds(in: screen.visibleFrame)
            moveTarget = CGPoint(
                x: min(max(x, bounds.minX), bounds.maxX),
                y: min(max(y, bounds.minY), bounds.maxY)
            )
            moveSpeed = max(1, number(body["speed"]) ?? 48)
            lastMoveTime = CACurrentMediaTime()

        case "stop":
            moveTarget = nil

        case "hitbox":
            updateHitRect(from: body)

        case "dragStart":
            usesSyntheticDrag = body["synthetic"] as? Bool == true
            if usesSyntheticDrag {
                guard let x = number(body["screenX"]), let y = number(body["screenY"]) else { break }
                dragStartMouse = NSPoint(x: x, y: -y)
            } else {
                guard let start = panel.dragMouseDown else { break }
                dragStartMouse = start
            }
            ensureVisible()
            dragging = true
            panel.traceDragGeometry = traceDrag
            moveTarget = nil
            dragStartOrigin = panel.frame.origin
            panel.desiredOrigin = dragStartOrigin
            dragTraceRequest = dragStartOrigin
            dragTraceSequence = 0
            dragScreenTop = motionScreen.map { globalRect(of: $0.visibleFrame).minY } ?? 0
            dragStartPetTop = dragScreenTop + petVisualTop(globalPoint(dragStartOrigin).y - dragScreenTop)
            if traceDrag {
                dragTraceScreen = screen(containingOrNearest: dragStartMouse)
                NSLog("ClaudePet dragTrace START pointer=\(dragStartMouse) origin=\(dragStartOrigin) active=\(String(describing: activeScreen?.localizedName)) screenTop=\(dragScreenTop) petTop=\(dragStartPetTop) screens=\(NSScreen.screens.map { "\($0.localizedName):\($0.frame):\($0.visibleFrame)" })")
                logLayout("dragStart")
            }
            panel.ignoresMouseEvents = false

        case "dragMove":
            guard dragging else { break }
            let pointer: NSPoint
            if usesSyntheticDrag {
                guard let x = number(body["screenX"]), let y = number(body["screenY"]) else { break }
                pointer = NSPoint(x: x, y: -y)
            } else {
                guard let current = panel.dragPointer else { break }
                pointer = current
            }
            let dx = pointer.x - dragStartMouse.x
            let dy = dragStartMouse.y - pointer.y
            let xLimits = globalDragXBounds
            let x = min(max(dragStartOrigin.x + dx, xLimits.min), xLimits.max)
            let petHeight = PetConfig.basePetHeight * petScale
            let maxTop = globalMaxY - (NSScreen.screens.map { $0.visibleFrame.minY }.min() ?? 0)
                - petHeight + PetConfig.petBottomOverlap
            let petTop = min(max(dragStartPetTop + dy, 0), maxTop)
            // Keep the same lift reference used by the web view until drop.
            let y = dragScreenTop + windowY(forPetTop: petTop - dragScreenTop)
            let before = panel.frame.origin
            if traceDrag, let last = dragTraceRequest,
               abs(before.x - last.x) > 1 || abs(before.y - last.y) > 1 {
                NSLog("ClaudePet dragTrace UNREQUESTED before=\(before) lastRequest=\(last) sequence=\(dragTraceSequence) screen=\(String(describing: panel.screen?.localizedName))")
            }
            setPanelOrigin(globalOrigin(CGPoint(x: x - globalMinX, y: y)))
            var crossedScreen = false
            if traceDrag {
                let cursor = NSEvent.mouseLocation
                let pointerScreen = screen(containingOrNearest: pointer)
                let petCenter = NSPoint(x: panel.frame.midX,
                                        y: globalMaxY - petTop - petHeight / 2)
                let petScreen = screen(containingOrNearest: petCenter)
                NSLog("ClaudePet dragTrace MOVE pointer=\(pointer) cursor=\(cursor) delta=(\(dx),\(dy)) window=\(before)->\(panel.frame.origin) requested=(\(x),\(y)) petTop=\(petTop) pointerScreen=\(String(describing: pointerScreen?.localizedName)) petScreen=\(String(describing: petScreen?.localizedName)) active=\(String(describing: activeScreen?.localizedName))")
                crossedScreen = petScreen !== dragTraceScreen
                if crossedScreen { dragTraceScreen = petScreen }
            }
            reportPosition(force: true)
            if crossedScreen { logLayout("dragCross") }

        case "dragEnd":
            guard dragging else { break }
            dragging = false
            panel.traceDragGeometry = false
            var point = globalPoint(panel.frame.origin)
            let petTop = dragScreenTop + petVisualTop(point.y - dragScreenTop)
            let center = NSPoint(x: panel.frame.midX,
                                 y: globalMaxY - petTop - PetConfig.basePetHeight * petScale / 2)
            if let destination = screen(containingOrNearest: center) {
                let top = globalRect(of: destination.visibleFrame).minY
                // Preserve the sprite position when the new lift reference takes over.
                point.y = top + windowY(forPetTop: petTop - top)
                setPanelOrigin(globalOrigin(point))
                activeScreen = destination
            }
            savePosition()
            moveTarget = nil
            sendMetrics()
            if traceDrag {
                NSLog("ClaudePet dragTrace END window=\(panel.frame.origin) destination=\(String(describing: activeScreen?.localizedName))")
                logLayout("dragEnd")
            }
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
            guard let self = self else { return }
            let center = NSPoint(x: self.panel.frame.minX + PetConfig.windowWidth / 2,
                                 y: self.panel.frame.minY + PetConfig.windowHeight / 2)
            self.activeScreen = self.screen(containingOrNearest: center)
            self.clampToVisibleScreen()
        }
    }

    // MARK: Smoke test (used for automated integration checks)

    private func runSmokeTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.evaluate("window.PetAPI && window.PetAPI.debugFloat()")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) { [weak self] in
            guard let self = self else { return }
            NSLog("ClaudePet smoke: pageReady=\(self.pageReady) visible=\(self.panel.isVisible) hit=\(self.hitRect) sounds=\(self.sounds.count) moving=\(self.smokeMotionSeen) travel=\(Int(self.smokeMaxTravel)) travelY=\(Int(self.smokeMaxTravelY))")
            self.webView.evaluateJavaScript("window.PetAPI && window.PetAPI.debugState()") { result, _ in
                NSLog("ClaudePet smoke state: \(String(describing: result))")
            }
            self.webView.evaluateJavaScript("window.PetAPI && window.PetAPI.debugSafeTargetTest()") { result, _ in
                NSLog("ClaudePet smoke safeTargets: \(String(describing: result))")
            }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.8) { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("document.getElementById('petWrap').className + ' | ' + (window.PetAPI && window.PetAPI.debugState())") { result, _ in
                NSLog("ClaudePet smoke eat class: \(String(describing: result))")
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.2) { [weak self] in
            self?.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'addChatQuota', amount:2}); 0")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.6) { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("(document.getElementById('bubbleText').textContent || '') + ' | ' + (window.PetAPI && window.PetAPI.debugState())") { result, _ in
                NSLog("ClaudePet smoke quota=\(self.chatQuota) bubble=\(String(describing: result))")
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: Drop test (simulates dragging the pet into the keep-out area)

    private func runDropTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            guard let self = self, let screen = self.motionScreen else { return }
            let visible = screen.visibleFrame
            let center = CGPoint(x: (visible.width - PetConfig.windowWidth) / 2,
                                 y: visible.height / 2)
            self.moveTarget = nil
            self.setPanelOrigin(self.canonicalOrigin(center, in: visible))
            self.reportPosition(force: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self.evaluate("window.PetAPI && window.PetAPI.debugDrop()")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                self.webView.evaluateJavaScript("window.PetAPI && window.PetAPI.debugState()") { result, _ in
                    NSLog("ClaudePet drop test: \(String(describing: result))")
                    NSApp.terminate(nil)
                }
            }
        }
    }

    // MARK: Drag direction test (simulates a downward pointer drag)

    private func runDragTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            guard let self = self, let screen = self.motionScreen else { return }
            let visible = screen.visibleFrame
            let bounds = self.canonicalBounds(in: visible)
            let center = CGPoint(x: (bounds.minX + bounds.maxX) / 2,
                                 y: (bounds.minY + bounds.maxY) / 2)
            self.moveTarget = nil
            self.setPanelOrigin(self.canonicalOrigin(center, in: visible))
            let before = self.panel.frame.origin
            self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragStart', synthetic:true, screenX: 1000, screenY: 500}); 0")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: 1000, screenY: 600}); 0")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    let after = self.panel.frame.origin
                    NSLog("ClaudePet drag test: deltaY=\(after.y - before.y) deltaX=\(after.x - before.x) beforeY=\(before.y) afterY=\(after.y)")
                    self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: 1000, screenY: -600}); 0")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                        self.logLayout("dragTop")
                        self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragEnd'}); 0")
                        self.after(0.3) { NSApp.terminate(nil) }
                    }
                }
            }
        }
    }

    // MARK: Edge probe (frame sampling while moving/dragging at an edge)

    private func runEdgeProbe() {
        after(2.2) { [weak self] in
            guard let self = self,
                  let screen = self.motionScreen else { return }
            let visible = screen.visibleFrame
            let bounds = self.canonicalBounds(in: visible)
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            self.after(0.3) {
                self.moveTarget = CGPoint(x: bounds.minX, y: bounds.maxY)
                self.moveSpeed = 1200
            }
            var samples: [CGFloat] = []
            var ticks = 0
            let probe = Timer(timeInterval: 1.0 / 60.0, repeats: true) { timer in
                samples.append(self.panel.frame.origin.x)
                ticks += 1
                if ticks >= 240 {
                    timer.invalidate()
                    let min = samples.min() ?? 0
                    let max = samples.max() ?? 0
                    let tail = samples.suffix(30)
                    let tailMin = tail.min() ?? 0
                    let tailMax = tail.max() ?? 0
                    NSLog("ClaudePet edge probe: visible.minX=\(visible.minX) bounds.minX=\(bounds.minX) targetX=\(visible.minX + bounds.minX) min=\(min) max=\(max) tailRange=\(tailMax - tailMin) tailFirst=\(tail.first ?? 0) tailLast=\(tail.last ?? 0)")
                    NSApp.terminate(nil)
                }
            }
            RunLoop.main.add(probe, forMode: .common)
        }
    }

    // MARK: Top-edge drag probe: a 80px pointer drag should move the visible
    // character by 80px even while the window is lifted inside the canvas.

    private func runTopDragProbe() {
        after(2.2) { [weak self] in
            guard let self = self,
                  let screen = self.motionScreen else { return }
            let visible = screen.visibleFrame
            let bounds = self.canonicalBounds(in: visible)
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            let startY = min(max(self.petPadY, bounds.minY), bounds.maxY)
            let expectedTop = self.petVisualTop(startY) - 80
            self.after(0.3) {
                self.moveTarget = nil
                self.setPanelOrigin(self.canonicalOrigin(
                    CGPoint(x: (bounds.minX + bounds.maxX) / 2, y: startY),
                    in: visible))
                self.reportPosition(force: true)
                self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragStart', synthetic:true, screenX: 1000, screenY: 500}); 0")
                self.after(0.2) {
                    self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: 1000, screenY: 420}); 0")
                    self.after(0.3) {
                        let windowY = self.canonicalPoint(self.panel.frame.origin, in: visible).y
                        NSLog("ClaudePet topDrag probe: expectedPetTop=\(expectedTop) windowY=\(windowY)")
                        self.logLayout("topDrag")
                        self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragEnd'}); 0")
                        self.after(0.3) { NSApp.terminate(nil) }
                    }
                }
            }
        }
    }

    // MARK: Cross-display drag probe

    private func runCrossDragProbe() {
        after(2.2) { [weak self] in
            guard let self = self,
                  let left = NSScreen.screens.min(by: { $0.frame.minX < $1.frame.minX }),
                  let right = NSScreen.screens.max(by: { $0.frame.minX < $1.frame.minX }) else { return }
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            self.after(0.3) {
                self.activeScreen = left
                let visible = left.visibleFrame
                let bounds = self.canonicalBounds(in: visible)
                self.moveTarget = nil
                self.setPanelOrigin(self.canonicalOrigin(
                    CGPoint(x: bounds.maxX - 260, y: visible.height * 0.35),
                    in: visible))
                self.sendMetrics()
                self.reportPosition(force: true)
                let center = NSPoint(x: self.panel.frame.minX + PetConfig.windowWidth / 2,
                                     y: self.panel.frame.minY + PetConfig.windowHeight / 2)
                let startJS = NSPoint(x: center.x, y: center.y)
                let endJS = NSPoint(x: startJS.x + 520, y: startJS.y)
                NSLog("ClaudePet crossDrag probe: left.minX=\(left.frame.minX) right.minX=\(right.frame.minX)")
                self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragStart', synthetic:true, screenX: \(startJS.x), screenY: \(startJS.y)}); 0")
                self.after(0.2) {
                    self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: \(endJS.x), screenY: \(endJS.y)}); 0")
                    self.after(0.4) {
                        NSLog("ClaudePet crossDrag before drop: windowX=\(self.panel.frame.origin.x) activeWidth=\(self.activeScreen?.visibleFrame.width ?? 0)")
                        self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragEnd'}); 0")
                        self.after(0.2) {
                            NSLog("ClaudePet crossDrag after drop: windowX=\(self.panel.frame.origin.x) activeWidth=\(self.activeScreen?.visibleFrame.width ?? 0)")
                            self.logLayout("crossDrag")
                            self.after(0.3) { NSApp.terminate(nil) }
                        }
                    }
                }
            }
        }
    }

    // MARK: Rightmost drag limit probe

    private func runRightLimitProbe() {
        after(2.2) { [weak self] in
            guard let self = self,
                  let right = NSScreen.screens.max(by: { $0.frame.minX < $1.frame.minX }) else { return }
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            self.after(0.3) {
                self.activeScreen = right
                let visible = right.visibleFrame
                let bounds = self.canonicalBounds(in: visible)
                self.moveTarget = nil
                self.setPanelOrigin(self.canonicalOrigin(
                    CGPoint(x: bounds.maxX, y: visible.height * 0.4), in: visible))
                self.sendMetrics()
                self.reportPosition(force: true)
                let center = NSPoint(x: self.panel.frame.minX + PetConfig.windowWidth / 2,
                                     y: self.panel.frame.minY + PetConfig.windowHeight / 2)
                let startJS = NSPoint(x: center.x, y: center.y)
                let endJS = NSPoint(x: startJS.x + 900, y: startJS.y)
                let padX = (PetConfig.windowWidth - PetConfig.basePetWidth * self.petScale) / 2
                let limit = visible.maxX - PetConfig.windowWidth + padX
                self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragStart', synthetic:true, screenX: \(startJS.x), screenY: \(startJS.y)}); 0")
                self.after(0.2) {
                    self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: \(endJS.x), screenY: \(endJS.y)}); 0")
                    self.after(0.3) {
                        NSLog("ClaudePet rightLimit probe: windowX=\(self.panel.frame.origin.x) limit=\(limit) petRight=\(self.panel.frame.origin.x + PetConfig.windowWidth - padX) screenMaxX=\(visible.maxX)")
                        self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragEnd'}); 0")
                        self.after(0.3) { NSApp.terminate(nil) }
                    }
                }
            }
        }
    }

    // MARK: Leftmost display, upper-middle bubble probe

    private func runMultiScreenProbe() {
        after(2.2) { [weak self] in
            guard let self = self,
                  let screen = NSScreen.screens.min(by: { $0.frame.minX < $1.frame.minX }) else { return }
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            self.after(0.3) {
                self.activeScreen = screen
                let visible = screen.visibleFrame
                let bounds = self.canonicalBounds(in: visible)
                let x = bounds.minX + 220
                let y = visible.height * 0.34
                self.moveTarget = nil
                self.setPanelOrigin(self.canonicalOrigin(CGPoint(x: x, y: y), in: visible))
                self.sendMetrics()
                self.reportPosition(force: true)
                self.evaluate("window.PetAPI && window.PetAPI.say('测试气泡位置')")
                self.after(0.4) {
                    self.logLayout("leftScreenUpper")
                    self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragStart', synthetic:true, screenX: 1000, screenY: 500}); 0")
                    self.after(0.15) {
                        self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: 1040, screenY: 460}); 0")
                        self.after(0.35) {
                            self.logLayout("leftScreenUpperDrag")
                            self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragEnd'}); 0")
                            self.after(0.3) { NSApp.terminate(nil) }
                        }
                    }
                }
            }
        }
    }

    // MARK: Left-edge drag probe: dragging far past the edge must clamp on the
    // display where the drag started instead of jumping to a neighbouring one.

    private func runLeftDragProbe() {
        after(2.2) { [weak self] in
            guard let self = self,
                  let screen = self.motionScreen else { return }
            let visible = screen.visibleFrame
            let bounds = self.canonicalBounds(in: visible)
            self.evaluate("window.PetAPI && window.PetAPI.setWandering(false)")
            self.after(0.3) {
                let startX = bounds.minX + 300
                self.moveTarget = nil
                self.setPanelOrigin(self.canonicalOrigin(
                    CGPoint(x: startX, y: bounds.maxY), in: visible))
                self.reportPosition(force: true)
                self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragStart', synthetic:true, screenX: 1000, screenY: 500}); 0")
                self.after(0.2) {
                    self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragMove', screenX: -2000, screenY: 500}); 0")
                    var samples: [CGFloat] = []
                    var ticks = 0
                    let probe = Timer(timeInterval: 1.0 / 60.0, repeats: true) { timer in
                        samples.append(self.panel.frame.origin.x)
                        ticks += 1
                        if ticks >= 60 {
                            timer.invalidate()
                            let unique = Set(samples.map { Int($0) })
                            NSLog("ClaudePet leftDrag probe: visible.minX=\(visible.minX) expectedX=\(visible.minX + bounds.minX) range=\((samples.min() ?? 0)...(samples.max() ?? 0)) distinct=\(unique.sorted())")
                            self.evaluate("window.webkit.messageHandlers.pet.postMessage({type:'dragEnd'}); 0")
                            self.after(0.3) { NSApp.terminate(nil) }
                        }
                    }
                    RunLoop.main.add(probe, forMode: .common)
                }
            }
        }
    }

    // MARK: Edge + scale layout test

    private enum DebugEdge { case left, top, right }

    private func runLayoutTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            guard let self = self else { return }
            self.applyPetScale(1.5)
            self.after(0.7) {
                self.logLayout("scale150")
                self.debugPlaceToEdge(.left)
                self.after(0.6) {
                    self.logLayout("left")
                    self.debugPlaceToEdge(.top)
                    self.after(0.6) {
                        self.logLayout("top")
                        self.debugPlaceToEdge(.right)
                        self.after(0.6) {
                            self.logLayout("right")
                            self.applyPetScale(1.0)
                            self.after(0.6) {
                                self.logLayout("scale100")
                                self.after(0.3) { NSApp.terminate(nil) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func after(_ seconds: Double, _ block: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: block)
    }

    private func debugPlaceToEdge(_ edge: DebugEdge) {
        guard let screen = motionScreen else { return }
        let visible = screen.visibleFrame
        let bounds = canonicalBounds(in: visible)
        let x: CGFloat
        let y: CGFloat
        switch edge {
        case .left:
            x = bounds.minX
            y = bounds.maxY
        case .top:
            x = (bounds.minX + bounds.maxX) / 2
            y = bounds.minY
        case .right:
            x = bounds.maxX
            y = bounds.maxY
        }
        moveTarget = nil
        setPanelOrigin(canonicalOrigin(CGPoint(x: x, y: y), in: visible))
        reportPosition(force: true)
    }

    private func logLayout(_ label: String) {
        webView.evaluateJavaScript("window.PetAPI && window.PetAPI.debugState()") { result, _ in
            NSLog("ClaudePet layout \(label): \(String(describing: result))")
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
