import AppKit
import ApplicationServices

/// Lightweight wrapper around Accessibility attribute queries for menu bar items.
enum AXAttributes {
    static func extrasMenuBar(pid: pid_t, timeout: Float) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        return element(app, "AXExtrasMenuBar")
    }

    static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = raw(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    static func elements(_ element: AXUIElement, _ attribute: String) -> [AXUIElement] {
        raw(element, attribute) as? [AXUIElement] ?? []
    }

    static func point(_ element: AXUIElement, _ attribute: String) -> CGPoint? {
        guard let value = raw(element, attribute), CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }
        let axValue = unsafeDowncast(value, to: AXValue.self)
        var point = CGPoint.zero
        return AXValueGetValue(axValue, .cgPoint, &point) ? point : nil
    }

    private static func raw(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }
}

/// Scans currently visible third-party status items and system menu extras via Accessibility.
public enum AXScanner {
    public static let alwaysAllowedBundleIDs: Set<String> = [
        "com.apple.controlcenter",
        "com.apple.MenuBarAgent",
        "com.apple.systemuiserver",
        "com.apple.TextInputMenuAgent",
        "com.apple.Siri",
        "com.apple.Spotlight",
        "com.apple.wifi.WiFiAgent",
        "com.apple.ScreenTimeAgent",
        "com.apple.AirPlayUIAgent",
        "com.apple.UserNotificationCenter",
        "com.apple.notificationcenterui",
        "com.apple.loginwindow"
    ]

    public static var isTrusted: Bool { AXIsProcessTrusted() }

    public static func promptTrust() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public static func scan(extras: SystemUIServerExtras) -> [MenuBarItem] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let candidates: [(pid: pid_t, bundleID: String)] =
            NSWorkspace.shared.runningApplications.compactMap { app in
                guard app.activationPolicy != .prohibited,
                      app.processIdentifier != ownPID,
                      let bundleID = app.bundleIdentifier,
                      !bundleID.hasPrefix("com.apple."),
                      !alwaysAllowedBundleIDs.contains(bundleID)
                else { return nil }
                return (app.processIdentifier, bundleID)
            }

        var items: [MenuBarItem] = []
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: candidates.count) { index in
            let (pid, bundleID) = candidates[index]
            let xs = itemXs(pid: pid)
            guard !xs.isEmpty else { return }
            lock.lock()
            for x in xs {
                items.append(MenuBarItem(bundleID: bundleID, x: x))
            }
            lock.unlock()
        }

        items.append(contentsOf: menuExtraPositions(extras: extras))
        return items
    }

    private static func menuExtraPositions(extras: SystemUIServerExtras) -> [MenuBarItem] {
        guard let server = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systemuiserver").first,
              let bar = AXAttributes.extrasMenuBar(pid: server.processIdentifier, timeout: 0.2)
        else { return [] }

        let children = AXAttributes.elements(bar, "AXChildren")
        let xs = children.compactMap { AXAttributes.point($0, "AXPosition")?.x }
        let loaded = extras.loadedExtraIDs()
        guard xs.count == children.count, xs.count == loaded.count else { return [] }
        return zip(loaded, xs).map { MenuBarItem(bundleID: $0, x: $1) }
    }

    private static func itemXs(pid: pid_t) -> [CGFloat] {
        guard let bar = AXAttributes.extrasMenuBar(pid: pid, timeout: 0.6) else { return [] }
        return AXAttributes.elements(bar, "AXChildren").compactMap {
            AXAttributes.point($0, "AXPosition")?.x
        }
    }
}
