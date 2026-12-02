import AppKit
import os.log
import ServiceManagement
import SlirqlCore

private let appLog = Logger(subsystem: "com.alexratnikov.slirql", category: "App")

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var primaryChevron: NSStatusItem!
    private var secondaryChevron: NSStatusItem!

    private let bridge = MenuBarAgentBridge()
    private let menuExtras = SystemUIServerExtras()
    private let store = ZoneStore()
    private var zones: ZoneManager

    private var isPrimaryOpen = false
    private var isDeepOpen = false

    private var eventMonitor: Any?
    private var autoHideTimer: DispatchWorkItem?
    private var heartbeatWork: DispatchWorkItem?
    private var reconcileWork: DispatchWorkItem?
    private var axPollWork: DispatchWorkItem?
    private var cursorWasInMenuBar = false

    private var ownBundleID: String {
        Bundle.main.bundleIdentifier ?? "com.alexratnikov.slirql"
    }

    override init() {
        zones = store.loadZones()
        super.init()
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        primaryChevron = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        primaryChevron.autosaveName = "SlirqlPrimaryChevron"
        if let button = primaryChevron.button {
            button.target = self
            button.action = #selector(primaryClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        secondaryChevron = NSStatusBar.system.statusItem(withLength: 0)
        secondaryChevron.autosaveName = "SlirqlSecondaryChevron"
        if let button = secondaryChevron.button {
            button.target = self
            button.action = #selector(secondaryClicked)
            button.sendAction(on: [.leftMouseUp])
        }

        updateIcons()
        setupObservers()
        scheduleHeartbeat()

        let startupExtras = AXScanner.isTrusted
            ? Set(zones.hiddenBundleIDs(isPrimaryOpen: false, isDeepOpen: false).filter(SystemUIServerExtras.isExtra))
            : []
        reconcileMenuExtras(desired: startupExtras)

        if !AXScanner.isTrusted {
            AXScanner.promptTrust()
            pollAccessibilityIfNeeded()
        } else if !zones.normalHidden.isEmpty || !zones.rareHidden.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self, !self.isPrimaryOpen else { return }
                self.applyCurrentHidden()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        bridge.release()
        reconcileMenuExtras(desired: [])
    }

    private func setupObservers() {
        eventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] _ in
            self?.handleMouse()
        }

        let wsCenter = NSWorkspace.shared.notificationCenter
        let wsNotifications: [NSNotification.Name] = [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification
        ]
        for name in wsNotifications {
            wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.scheduleReconcile()
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, !self.isPrimaryOpen else { return }
            self.applyCurrentHidden()
        }
    }

    // MARK: - Icons & Tooltips

    private func updateIcons() {
        let colorStyle = store.iconColorStyle
        primaryChevron.button?.image = StatusIcon.chevron(
            isOpen: isPrimaryOpen,
            colorStyle: colorStyle,
            accessibilityDescription: "Toggle hidden icons"
        )
        primaryChevron.button?.toolTip = isPrimaryOpen
            ? "Hide icons"
            : "Show hidden icons (⌘-drag icons to organize)"

        if isPrimaryOpen {
            secondaryChevron.length = NSStatusItem.squareLength
            secondaryChevron.button?.image = StatusIcon.chevron(
                isOpen: isDeepOpen,
                isSecondary: true,
                colorStyle: colorStyle,
                accessibilityDescription: "Toggle deep hidden icons"
            )
            secondaryChevron.button?.toolTip = isDeepOpen
                ? "Hide rarely used icons"
                : "Show rarely used icons"
        } else {
            secondaryChevron.length = 0
            secondaryChevron.button?.image = nil
            secondaryChevron.button?.toolTip = nil
        }
    }

    // MARK: - Chevron Actions

    @objc private func primaryClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }

        if isPrimaryOpen {
            updateZonesFromPositions()
            collapseAll()
        } else {
            openPrimaryZone()
        }
    }

    @objc private func secondaryClicked() {
        guard isPrimaryOpen else { return }

        if isDeepOpen {
            updateZonesFromPositions()
            isDeepOpen = false
            updateIcons()
            applyCurrentHidden()
        } else {
            isDeepOpen = true
            updateIcons()
            applyCurrentHidden()
            armAutoHideTimer()
        }
    }

    private func openPrimaryZone() {
        isPrimaryOpen = true
        isDeepOpen = false
        updateIcons()
        cursorWasInMenuBar = true
        applyCurrentHidden()
        armAutoHideTimer()
    }

    private func collapseAll() {
        isPrimaryOpen = false
        isDeepOpen = false
        cancelAutoHideTimer()
        updateIcons()
        applyCurrentHidden()
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        primaryChevron.menu = menu
        primaryChevron.button?.performClick(nil)
        primaryChevron.menu = nil
    }

    // MARK: - Zone Calculation

    private func updateZonesFromPositions() {
        guard AXScanner.isTrusted else { return }
        guard let primaryX = primaryChevron.button?.window?.frame.minX,
              let secondaryFrame = secondaryChevron.button?.window?.frame,
              secondaryFrame.width > 1
        else {
            appLog.debug("Skipped zone update: chevron geometry not ready")
            return
        }

        let items = AXScanner.scan(extras: menuExtras)
        let isValidOrder = zones.reconcile(
            items: items,
            primaryChevronX: primaryX,
            secondaryChevronX: secondaryFrame.minX,
            isDeepOpen: isDeepOpen
        )
        if !isValidOrder {
            appLog.warning("Secondary chevron is placed to the right of primary chevron")
        }

        store.saveZones(zones)
        appLog.info("Zones updated — Hidden: \(self.zones.normalHidden.count), Deep: \(self.zones.rareHidden.count)")
    }

    // MARK: - Visibility Enforcement

    private func applyCurrentHidden() {
        let hidden = zones.hiddenBundleIDs(isPrimaryOpen: isPrimaryOpen, isDeepOpen: isDeepOpen)

        if hidden.isEmpty {
            bridge.release()
            reconcileMenuExtras(desired: [])
            return
        }

        let allowList = MenuBarAgentBridge.makeAllowList(
            hiddenApps: hidden.filter { !SystemUIServerExtras.isExtra($0) },
            ownBundleID: ownBundleID
        )
        bridge.restrict(allowedBundleIDs: allowList)
        reconcileMenuExtras(desired: Set(hidden.filter(SystemUIServerExtras.isExtra)))
    }

    private func reconcileMenuExtras(desired: Set<String>) {
        var removed = store.removedExtras
        for id in removed.subtracting(desired).sorted() where menuExtras.restore(id) {
            removed.remove(id)
        }
        for id in desired.subtracting(removed).sorted() where menuExtras.remove(id) {
            removed.insert(id)
        }
        if removed != store.removedExtras {
            store.removedExtras = removed
        }
    }

    private func scheduleReconcile() {
        guard !isPrimaryOpen else { return }
        reconcileWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isPrimaryOpen else { return }
            self.applyCurrentHidden()
        }
        reconcileWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    private func pollAccessibilityIfNeeded() {
        guard !AXScanner.isTrusted else { return }
        axPollWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if AXScanner.isTrusted {
                appLog.info("Accessibility permission granted")
                if !self.isPrimaryOpen { self.applyCurrentHidden() }
            } else {
                self.pollAccessibilityIfNeeded()
            }
        }
        axPollWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }

    private func scheduleHeartbeat() {
        heartbeatWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            defer { self.scheduleHeartbeat() }

            let isCommandDragging = (NSEvent.pressedMouseButtons & 1 != 0) && NSEvent.modifierFlags.contains(.command)
            guard !isCommandDragging,
                  self.bridge.isAvailable,
                  !self.isPrimaryOpen,
                  !self.isDeepOpen,
                  (!self.zones.normalHidden.isEmpty || !self.zones.rareHidden.isEmpty),
                  AXScanner.isTrusted
            else { return }

            let hidden = self.zones.hiddenBundleIDs(isPrimaryOpen: false, isDeepOpen: false)
            let expected = MenuBarAgentBridge.makeAllowList(
                hiddenApps: hidden.filter { !SystemUIServerExtras.isExtra($0) },
                ownBundleID: self.ownBundleID
            )
            if self.bridge.appliedList != expected {
                self.applyCurrentHidden()
            }
        }
        heartbeatWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: work)
    }

    // MARK: - Auto-Hide

    private func handleMouse() {
        let leftButtonHeld = (NSEvent.pressedMouseButtons & 1 != 0)
        if leftButtonHeld && NSEvent.modifierFlags.contains(.command) { return }

        let location = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(location) }) ?? NSScreen.screens.first
        guard let screen else { return }
        let menuBarHeight = max(screen.frame.maxY - screen.visibleFrame.maxY, 32) + 8
        let inMenuBar = location.y > screen.frame.maxY - menuBarHeight

        if isPrimaryOpen {
            if inMenuBar {
                cursorWasInMenuBar = true
                cancelAutoHideTimer()
            } else if cursorWasInMenuBar {
                cursorWasInMenuBar = false
                armAutoHideTimer()
            }
        }
    }

    private func armAutoHideTimer(overrideDelay: TimeInterval? = nil) {
        cancelAutoHideTimer()
        let seconds = store.autoHideSeconds
        guard seconds > 0 else { return }

        let delay = overrideDelay ?? TimeInterval(seconds)
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isPrimaryOpen else { return }
            if NSEvent.pressedMouseButtons != 0 {
                self.armAutoHideTimer(overrideDelay: 1.0)
                return
            }
            self.updateZonesFromPositions()
            self.collapseAll()
        }
        autoHideTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelAutoHideTimer() {
        autoHideTimer?.cancel()
        autoHideTimer = nil
    }

    // MARK: - Context Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggleItem = NSMenuItem(
            title: isPrimaryOpen ? "Hide Icons" : "Show Hidden Icons",
            action: #selector(toggleFromMenu),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        if isPrimaryOpen {
            let toggleDeepItem = NSMenuItem(
                title: isDeepOpen ? "Hide Rarely Used Icons" : "Show Rarely Used Icons",
                action: #selector(toggleDeepFromMenu),
                keyEquivalent: ""
            )
            toggleDeepItem.target = self
            menu.addItem(toggleDeepItem)
        }

        let statsItem = NSMenuItem(
            title: "Hidden: \(zones.normalHidden.count)  •  Deep Hidden: \(zones.rareHidden.count)",
            action: nil,
            keyEquivalent: ""
        )
        statsItem.isEnabled = false
        menu.addItem(statsItem)

        if !zones.normalHidden.isEmpty || !zones.rareHidden.isEmpty {
            let resetItem = NSMenuItem(
                title: "Reset Zones (Show All)",
                action: #selector(resetZonesAction),
                keyEquivalent: ""
            )
            resetItem.target = self
            menu.addItem(resetItem)
        }

        menu.addItem(.separator())

        let autoHeader = NSMenuItem(title: "Auto-Hide", action: nil, keyEquivalent: "")
        let autoSub = NSMenu()
        for seconds in [0, 3, 5, 10, 15, 30] {
            let item = NSMenuItem(
                title: Self.autoHideTitle(seconds: seconds),
                action: #selector(selectAutoHide(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = seconds
            item.state = (seconds == store.autoHideSeconds) ? .on : .off
            autoSub.addItem(item)
        }
        autoHeader.submenu = autoSub
        menu.addItem(autoHeader)

        let colorHeader = NSMenuItem(title: "Icon Color", action: nil, keyEquivalent: "")
        colorHeader.image = StatusIcon.menuSwatch(for: store.iconColorStyle)
        let colorSub = NSMenu()
        for style in IconColorStyle.allCases {
            let item = NSMenuItem(
                title: Self.iconColorTitle(style: style),
                action: #selector(selectIconColor(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = style.rawValue
            item.image = StatusIcon.menuSwatch(for: style)
            item.state = (style == store.iconColorStyle) ? .on : .off
            colorSub.addItem(item)
        }
        colorHeader.submenu = colorSub
        menu.addItem(colorHeader)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLoginItem),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(loginItem)

        if !AXScanner.isTrusted {
            let axItem = NSMenuItem(
                title: "Grant Accessibility Access…",
                action: #selector(promptAXAction),
                keyEquivalent: ""
            )
            axItem.target = self
            menu.addItem(axItem)
        }

        menu.addItem(.separator())

        let helpItem = NSMenuItem(title: "How to Use…", action: #selector(showHelpAction), keyEquivalent: "")
        helpItem.target = self
        menu.addItem(helpItem)

        let aboutItem = NSMenuItem(title: "About Slirql…", action: #selector(showAboutAction), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: "Quit Slirql", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private static func autoHideTitle(seconds: Int) -> String {
        switch seconds {
        case 0: return "Never"
        case 1: return "After 1 second"
        default: return "After \(seconds) seconds"
        }
    }

    @objc private func toggleFromMenu() {
        if isPrimaryOpen {
            updateZonesFromPositions()
            collapseAll()
        } else {
            openPrimaryZone()
        }
    }

    @objc private func toggleDeepFromMenu() {
        secondaryClicked()
    }

    @objc private func resetZonesAction() {
        zones.reset()
        store.clearZones()
        isPrimaryOpen = true
        isDeepOpen = true
        cancelAutoHideTimer()
        updateIcons()
        bridge.release()
        reconcileMenuExtras(desired: [])
        appLog.info("Zones reset; all icons shown")
    }

    private static func iconColorTitle(style: IconColorStyle) -> String {
        switch style {
        case .system: return "System (Monochrome)"
        case .canary: return "Signature Canary"
        }
    }

    @objc private func selectAutoHide(_ sender: NSMenuItem) {
        store.autoHideSeconds = sender.tag
        if isPrimaryOpen { armAutoHideTimer() }
    }

    @objc private func selectIconColor(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let style = IconColorStyle(rawValue: raw) else { return }
        store.iconColorStyle = style
        updateIcons()
        appLog.info("Icon color style changed to \(style.rawValue, privacy: .public)")
    }

    @objc private func toggleLoginItem() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            appLog.error("Login item toggle failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    @objc private func promptAXAction() {
        AXScanner.promptTrust()
        pollAccessibilityIfNeeded()
    }

    @objc private func showHelpAction() {
        let alert = NSAlert()
        alert.messageText = "Slirql — Two-Tier Menu Bar Hider"
        alert.informativeText = """
        1. Grant Accessibility permission:
           System Settings → Privacy & Security → Accessibility → enable Slirql.

        2. How the two chevrons work:
           • Primary chevron (‹): click to reveal Hidden icons (between the two chevrons).
           • Secondary chevron (‹): appears when the first tier is open; click to reveal Deep Hidden icons (left of the secondary chevron).
           • Icons to the right of the primary chevron stay always visible.

        3. Organizing icons:
           Hold ⌘ (Command) and drag any menu bar icon or chevron into position. Slirql automatically updates zones based on icon coordinates.
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Got it")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func showAboutAction() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.icon = NSApp.applicationIconImage
        alert.messageText = "Slirql \(version) (\(build))"
        alert.informativeText = """
        Lightweight two-tier menu bar icon manager for macOS 27+ (Golden Gate).

        © 2026 Alex Ratbor
        """
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func quitAction() {
        bridge.release()
        NSApp.terminate(nil)
    }
}
