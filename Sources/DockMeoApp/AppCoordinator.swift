import AppKit
import Combine
import DockMeoCore
import Foundation
import ServiceManagement

@MainActor
final class AppCoordinator: ObservableObject {
    private let defaults: UserDefaults

    @Published var breed: CatBreed {
        didSet {
            defaults.set(breed.rawValue, forKey: Keys.breed)
            renderAllPanels()
        }
    }
    @Published var catSize: CatSize {
        didSet {
            defaults.set(catSize.rawValue, forKey: Keys.size)
            stateMachine.setCatSize(catSize)
            pollPerchesAndStep()
        }
    }
    @Published var previewMode: AnimationPreviewMode = .auto {
        didSet {
            stateMachine.setPreviewMode(previewMode, snapshot: lastPerchSnapshot)
            if statusCaption != stateMachine.statusCaption {
            statusCaption = stateMachine.statusCaption
        }
            rescheduleTimers()
            renderAllPanels()
        }
    }
    @Published var showDebugOverlay: Bool {
        didSet {
            defaults.set(showDebugOverlay, forKey: Keys.debugOverlay)
            renderAllPanels()
        }
    }
    @Published var isPaused: Bool {
        didSet {
            defaults.set(isPaused, forKey: Keys.paused)
            rescheduleTimers()
            renderAllPanels()
        }
    }
    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginError: String?
    @Published var statusCaption: String = "Đang khởi động DockMèo..."
    @Published var perchSummary: String = ""
    let menuBarIcon: NSImage = MochiSpriteAtlas.makeMenuBarTemplateImage(pointSize: 18)

    let dockDetector = DockDetector()
    let stateMachine: CatStateMachine
    private var hotKeyManager: HotKeyManager?
    private var panels: [UInt32: DesktopOverlayPanel] = [:]
    private var settingsController: SettingsWindowController?
    private var pollTimer: Timer?
    private var animTimer: Timer?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var screenObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var accessibilityObserver: NSObjectProtocol?

    private var lastRawWindows: [RawWindowDictionary] = []
    private var lastAppWindows: [WindowInfo] = []
    private var lastPerchSnapshot = PerchSnapshot(displays: [], dockState: nil, dockPerches: [], windowPerches: [], blockedSpans: [], trafficLights: [])
    private var cachedDisplays: [DisplayMetrics] = []
    private var cachedDockPrefs: DockPreferencesSnapshot = DockDetector.readDockPreferences()
    private var cachedRunningBundleIDs: [String?] = []
    private var lastDockMetaRefresh: CFAbsoluteTime = 0
    private var lastPrimaryScreenHeight: CGFloat = 982
    private var lastAnimTimestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
    private var currentAnimHz: Double = 30
    private var currentPollHz: Double = 1.5
    private var isExternalDragActive = false
    private var wasMousePressed = false
    private var hasStarted = false

    private enum Keys {
        static let breed = "breed"
        static let size = "catSize"
        static let debugOverlay = "showDebugOverlay"
        static let paused = "isPaused"
    }

    init() {
        let suite = UserDefaults.standard
        self.defaults = suite
        let initialBreed = CatBreed(rawValue: suite.string(forKey: Keys.breed) ?? "") ?? .calico
        let initialSize = CatSize(rawValue: suite.string(forKey: Keys.size) ?? "") ?? .medium
        self.breed = initialBreed
        self.catSize = initialSize
        self.showDebugOverlay = suite.bool(forKey: Keys.debugOverlay)
        self.isPaused = suite.bool(forKey: Keys.paused)
        self.stateMachine = CatStateMachine(catSize: initialSize)
        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    func startIfNeeded() {
        guard !hasStarted else { return }
        hasStarted = true
        NSApp.setActivationPolicy(.accessory)

        refreshAccessibilityPreferences()
        refreshSystemState()
        stateMachine.snapToInitialPerch(snapshot: lastPerchSnapshot)
        syncPanels(with: lastPerchSnapshot.displays)
        if statusCaption != stateMachine.statusCaption {
            statusCaption = stateMachine.statusCaption
        }

        installNotifications()
        installHotKeys()
        rescheduleTimers()
        installMouseEventMonitors()
        renderAllPanels()
    }

    func shutdown() {
        pollTimer?.invalidate(); pollTimer = nil
        animTimer?.invalidate(); animTimer = nil
        removeMouseEventMonitors()
        hotKeyManager?.unregister()
        let wsCenter = NSWorkspace.shared.notificationCenter
        for obs in workspaceObservers { wsCenter.removeObserver(obs) }
        workspaceObservers.removeAll()
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver); self.screenObserver = nil }
        if let terminateObserver { NotificationCenter.default.removeObserver(terminateObserver); self.terminateObserver = nil }
        if let accessibilityObserver { NSWorkspace.shared.notificationCenter.removeObserver(accessibilityObserver); self.accessibilityObserver = nil }
        for panel in panels.values {
            panel.orderOut(nil)
            panel.close()
        }
        panels.removeAll()
    }

    func returnToDock() {
        previewMode = .auto
        _ = stateMachine.returnToDock(snapshot: lastPerchSnapshot)
        if statusCaption != stateMachine.statusCaption {
            statusCaption = stateMachine.statusCaption
        }
        rescheduleTimers()
        renderAllPanels()
    }

    func jumpToWindowSleepSpot() {
        previewMode = .auto
        _ = stateMachine.jumpToWindowSleepSpot(snapshot: lastPerchSnapshot)
        if statusCaption != stateMachine.statusCaption {
            statusCaption = stateMachine.statusCaption
        }
        rescheduleTimers()
        renderAllPanels()
    }

    func jumpToMenuBarPocket() {
        previewMode = .auto
        _ = stateMachine.jumpToMenuBarPocket(snapshot: lastPerchSnapshot)
        if statusCaption != stateMachine.statusCaption {
            statusCaption = stateMachine.statusCaption
        }
        rescheduleTimers()
        renderAllPanels()
    }

    func putToSleepForTapWake() {
        previewMode = .sleepLoaf
    }

    func toggleDebugOverlay() {
        showDebugOverlay.toggle()
    }

    func togglePauseHide() {
        isPaused.toggle()
    }

    func openSettings() {
        if settingsController == nil {
            settingsController = SettingsWindowController(coordinator: self)
        }
        settingsController?.showWindow(nil)
        settingsController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            launchAtLoginError = "Không thể cập nhật đăng nhập cùng macOS: \(error.localizedDescription)"
        }
    }

    func buildContextMenu() -> NSMenu {
        let menu = NSMenu(title: "DockMèo")

        let petItem = NSMenuItem(title: "Nựng mèo", action: #selector(handlePetMenuAction), keyEquivalent: "")
        petItem.target = self
        menu.addItem(petItem)

        let animRoot = NSMenuItem(title: "Thử động tác", action: nil, keyEquivalent: "")
        let animMenu = NSMenu(title: "Thử động tác")
        for mode in AnimationPreviewMode.allCases {
            let item = NSMenuItem(title: mode.displayName, action: #selector(handleSelectAnimMode(_:)), keyEquivalent: "")
            item.representedObject = mode.rawValue
            item.state = (previewMode == mode) ? .on : .off
            item.target = self
            animMenu.addItem(item)
        }
        animRoot.submenu = animMenu
        menu.addItem(animRoot)

        let returnItem = NSMenuItem(title: "Gọi về Dock", action: #selector(handleReturnDockAction), keyEquivalent: "")
        returnItem.target = self
        menu.addItem(returnItem)

        let breedRoot = NSMenuItem(title: "Đổi giống mèo", action: nil, keyEquivalent: "")
        let breedMenu = NSMenu(title: "Đổi giống mèo")
        for b in CatBreed.allCases {
            let item = NSMenuItem(title: b.displayName, action: #selector(handleSelectBreed(_:)), keyEquivalent: "")
            item.representedObject = b.rawValue
            item.state = (breed == b) ? .on : .off
            item.target = self
            breedMenu.addItem(item)
        }
        breedRoot.submenu = breedMenu
        menu.addItem(breedRoot)

        menu.addItem(.separator())

        let pauseTitle = isPaused ? "Hiện lại mèo" : "Tạm nghỉ / Ẩn mèo"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(handleTogglePauseAction), keyEquivalent: "p")
        pauseItem.keyEquivalentModifierMask = [.command, .shift]
        pauseItem.target = self
        menu.addItem(pauseItem)

        let settingsItem = NSMenuItem(title: "Cài đặt…", action: #selector(handleOpenSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        return menu
    }

    @objc private func handlePetMenuAction() { stateMachine.onTapCat(); renderAllPanels() }
    @objc private func handleReturnDockAction() { returnToDock() }
    @objc private func handleTogglePauseAction() { togglePauseHide() }
    @objc private func handleOpenSettingsAction() { openSettings() }

    @objc private func handleSelectAnimMode(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = AnimationPreviewMode(rawValue: raw) {
            previewMode = mode
        }
    }

    @objc private func handleSelectBreed(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let b = CatBreed(rawValue: raw) {
            breed = b
        }
    }

    private func installHotKeys() {
        let manager = HotKeyManager { [weak self] action in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch action {
                case .toggleDebugOverlay:
                    self.toggleDebugOverlay()
                case .togglePauseHide:
                    self.togglePauseHide()
                }
            }
        }
        manager.register()
        self.hotKeyManager = manager
    }

    private func installNotifications() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ]
        for name in names {
            let obs = wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshSystemState(forceMetadata: true)
                    self?.syncPanels(with: self?.lastPerchSnapshot.displays ?? [])
                    self?.rescheduleTimers()
                }
            }
            workspaceObservers.append(obs)
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshSystemState(forceMetadata: true)
                self?.syncPanels(with: self?.lastPerchSnapshot.displays ?? [])
                self?.renderAllPanels()
            }
        }

        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.shutdown()
            }
        }

        accessibilityObserver = wsCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAccessibilityPreferences()
                self?.renderAllPanels()
            }
        }
    }

    private func refreshAccessibilityPreferences() {
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        stateMachine.setReduceMotion(reduce)
    }

    private func refreshSystemState(forceMetadata: Bool = false) {
        let now = CFAbsoluteTimeGetCurrent()
        let raw = WindowDiscovery.readSystemRawWindows()
        let needMeta = forceMetadata || cachedDisplays.isEmpty || (now - lastDockMetaRefresh) >= 30.0
        if needMeta {
            let screens = DockDetector.rawScreensFromSystem()
            cachedDisplays = DockDetector.resolveDisplays(screens: screens, rawWindows: raw)
            cachedDockPrefs = DockDetector.readDockPreferences()
            cachedRunningBundleIDs = DockDetector.runningRegularBundleIDsFromSystem()
            lastDockMetaRefresh = now
            let primary = cachedDisplays.first(where: { $0.isPrimary }) ?? cachedDisplays.first
            lastPrimaryScreenHeight = primary?.appKitFrame.height ?? 982
        }

        let dockState: DockState?
        if let override = dockDetector.overrideDockState {
            dockState = override
        } else {
            dockState = DockDetector.estimateDockState(
                displays: cachedDisplays,
                prefs: cachedDockPrefs,
                runningRegularBundleIDs: cachedRunningBundleIDs,
                rawWindows: raw
            )
        }

        lastRawWindows = raw
        lastAppWindows = WindowDiscovery.filterAppWindows(from: raw, displays: cachedDisplays)
        let nextSnapshot = PerchSolver.solve(
            displays: cachedDisplays,
            dockState: dockState,
            windows: lastAppWindows,
            catSize: catSize,
            rawWindows: raw,
            frontmostAppName: DockDetector.frontmostApplicationName()
        )
        if nextSnapshot != lastPerchSnapshot {
            lastPerchSnapshot = nextSnapshot
            let dockLabel: String
            if let dock = dockState {
                dockLabel = dock.isCollapsedOffscreen ? "Dock ẩn" : "Dock \(dock.orientation.rawValue)"
            } else {
                dockLabel = "Không có Dock"
            }
            perchSummary = "\(dockLabel) · \(nextSnapshot.dockPerches.count) rìa Dock · \(nextSnapshot.windowPerches.count) rìa Window"
        }
    }

    private func syncPanels(with displays: [DisplayMetrics]) {
        let activeIDs = Set(displays.map(\.id))
        for (id, panel) in panels where !activeIDs.contains(id) {
            panel.orderOut(nil)
            panel.close()
            panels.removeValue(forKey: id)
        }
        for display in displays {
            if let existing = panels[display.id] {
                existing.updateDisplay(display, primaryScreenHeight: lastPrimaryScreenHeight)
            } else {
                let panel = DesktopOverlayPanel(display: display, primaryScreenHeight: lastPrimaryScreenHeight)
                panel.overlayView.onTapCat = { [weak self] in
                    self?.stateMachine.onTapCat()
                    self?.statusCaption = self?.stateMachine.statusCaption ?? ""
                    self?.rescheduleTimers()
                    self?.renderAllPanels()
                }
                panel.overlayView.onStrokeCat = { [weak self] in
                    self?.stateMachine.onStrokeCat()
                    self?.statusCaption = self?.stateMachine.statusCaption ?? ""
                    self?.rescheduleTimers()
                    self?.renderAllPanels()
                }
                panel.overlayView.onContextMenu = { [weak self, weak panel] event in
                    guard let self, let panel else { return }
                    let menu = self.buildContextMenu()
                    NSMenu.popUpContextMenu(menu, with: event, for: panel.overlayView)
                }
                panel.orderFrontRegardless()
                panels[display.id] = panel
            }
        }
    }

    private func desiredAnimHz() -> Double {
        if isPaused { return 0 }
        switch stateMachine.state {
        case .sleep: return 5
        case .sit, .groom: return 16
        case .walk, .run, .jump, .petted, .startled,
             .sleepTap1EarTwitch, .sleepTap2PawOverNose,
             .wakeStretchToSit, .wakeStartleUp, .sitLook,
             .sitToGroom, .groomToSit, .sitToLieDown, .sleepRoll:
            return 30
        case .tuckedOffscreen: return 1
        }
    }

    private func desiredPollHz() -> Double {
        if isPaused { return 0 }
        if isExternalDragActive { return 24 }
        if case .jump = stateMachine.state { return 24 }
        if case .sleep = stateMachine.state { return 1.5 }
        return 4
    }

    private func rescheduleTimers() {
        let animHz = desiredAnimHz()
        if animHz != currentAnimHz || (animHz > 0 && animTimer == nil) {
            animTimer?.invalidate()
            animTimer = nil
            currentAnimHz = animHz
            if animHz > 0 {
                lastAnimTimestamp = CFAbsoluteTimeGetCurrent()
                let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / animHz, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.tickAnimation()
                    }
                }
                timer.tolerance = min(0.05, 0.25 / animHz)
                animTimer = timer
            }
        }

        let pollHz = desiredPollHz()
        if pollHz != currentPollHz || (pollHz > 0 && pollTimer == nil) {
            pollTimer?.invalidate()
            pollTimer = nil
            currentPollHz = pollHz
            if pollHz > 0 {
                let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / pollHz, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.pollPerchesAndStep()
                    }
                }
                timer.tolerance = min(0.15, 0.25 / pollHz)
                pollTimer = timer
            }
        }
    }

    private func installMouseEventMonitors() {
        removeMouseEventMonitors()
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp]
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateClickThroughAndDragLatch()
            }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.updateClickThroughAndDragLatch()
            return event
        }
    }

    private func removeMouseEventMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
    }

    private func updateClickThroughAndDragLatch() {
        guard !isPaused else {
            for panel in panels.values where !panel.ignoresMouseEvents {
                panel.ignoresMouseEvents = true
            }
            return
        }

        let mousePt = NSEvent.mouseLocation
        let pressed = (NSEvent.pressedMouseButtons & 0x1) != 0
        let activeID = stateMachine.displayID
        let activePanel = panels[activeID]
        let hitRect = activePanel?.hitRectInGlobalAppKit(
            displayID: activeID,
            position: stateMachine.position,
            state: stateMachine.state,
            size: catSize
        ) ?? .zero
        let insideCat = !hitRect.isEmpty && hitRect.contains(mousePt)

        if pressed && !wasMousePressed {
            isExternalDragActive = !insideCat
            rescheduleTimers()
        } else if !pressed && wasMousePressed {
            isExternalDragActive = false
            rescheduleTimers()
        }
        wasMousePressed = pressed

        for (id, panel) in panels {
            let shouldIgnore = !(id == activeID && insideCat && !isExternalDragActive)
            if panel.ignoresMouseEvents != shouldIgnore {
                panel.ignoresMouseEvents = shouldIgnore
            }
        }
    }

    private func pollPerchesAndStep() {
        guard !isPaused else { return }
        refreshSystemState()
        syncPanels(with: lastPerchSnapshot.displays)
        rescheduleTimers()
    }

    private func tickAnimation() {
        guard !isPaused else { return }
        let now = CFAbsoluteTimeGetCurrent()
        let dt = min(0.05, max(0.001, now - lastAnimTimestamp))
        lastAnimTimestamp = now
        stateMachine.step(dt: dt, snapshot: lastPerchSnapshot, windows: lastAppWindows)
        if statusCaption != stateMachine.statusCaption {
            statusCaption = stateMachine.statusCaption
        }
        rescheduleTimers()
        renderAllPanels()
    }

    private func renderAllPanels() {
        let snap = stateMachine.makeSnapshot()
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        for panel in panels.values {
            panel.render(
                catSnapshot: snap,
                perchSnapshot: lastPerchSnapshot,
                breed: breed,
                size: catSize,
                showDebug: showDebugOverlay,
                isHiddenByUser: isPaused,
                reduceMotion: reduceMotion
            )
        }
    }
}
