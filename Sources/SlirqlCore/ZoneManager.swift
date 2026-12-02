import Foundation

/// Represents a status item currently visible in the macOS menu bar.
public struct MenuBarItem: Equatable, Sendable {
    public let bundleID: String
    public let x: CGFloat

    public init(bundleID: String, x: CGFloat) {
        self.bundleID = bundleID
        self.x = x
    }
}

/// Manages the two hidden zones relative to the primary and secondary chevrons:
///
/// ```
/// [ Deep Hidden (Zone 2) ]  ‹ (Secondary)  [ Hidden (Zone 1) ]  ‹ (Primary)  [ Always Visible (Zone 0) ]
/// ```
public struct ZoneManager: Equatable, Sendable {
    public private(set) var normalHidden: Set<String>
    public private(set) var rareHidden: Set<String>

    public init(normalHidden: Set<String> = [], rareHidden: Set<String> = []) {
        self.normalHidden = normalHidden
        self.rareHidden = rareHidden.subtracting(normalHidden)
    }

    /// Returns the set of bundle identifiers that should be hidden in the given UI state.
    public func hiddenBundleIDs(isPrimaryOpen: Bool, isDeepOpen: Bool) -> Set<String> {
        var hidden: Set<String> = []
        if !isPrimaryOpen {
            hidden.formUnion(normalHidden)
        }
        if !isDeepOpen {
            hidden.formUnion(rareHidden)
        }
        return hidden
    }

    /// Updates zone membership using the physical horizontal positions (`x`) of visible items.
    ///
    /// - Parameters:
    ///   - items: Currently visible menu bar items scanned via Accessibility.
    ///   - primaryChevronX: Left edge (`minX`) of the primary chevron.
    ///   - secondaryChevronX: Left edge (`minX`) of the secondary chevron.
    ///   - isDeepOpen: Whether Zone 2 (left of the secondary chevron) is currently visible.
    /// - Returns: `true` if the zone layout is valid (secondary is left of primary), `false` if inverted.
    @discardableResult
    public mutating func reconcile(
        items: [MenuBarItem],
        primaryChevronX: CGFloat,
        secondaryChevronX: CGFloat,
        isDeepOpen: Bool
    ) -> Bool {
        let visibleAlways = Set(items.filter { $0.x >= primaryChevronX }.map(\.bundleID))

        guard secondaryChevronX < primaryChevronX else {
            // Fallback when chevrons are inverted: keep Zone 1 left of primary, preserve non-overlapping Zone 2.
            let leftOfPrimary = Set(items.filter { $0.x < primaryChevronX }.map(\.bundleID))
            normalHidden.subtract(visibleAlways)
            normalHidden.formUnion(leftOfPrimary.subtracting(visibleAlways))
            rareHidden.subtract(visibleAlways)
            rareHidden.subtract(normalHidden)
            return false
        }

        let between = Set(
            items
                .filter { $0.x > secondaryChevronX && $0.x < primaryChevronX }
                .map(\.bundleID)
        )
        let leftOfSecondary = Set(
            items
                .filter { $0.x < secondaryChevronX }
                .map(\.bundleID)
        )

        // Preserve previously hidden items that did not appear in this AX scan
        // (e.g. off-screen behind the notch, relaunching, or slow to respond),
        // removing only items explicitly observed in another zone.
        normalHidden.subtract(visibleAlways)
        normalHidden.subtract(leftOfSecondary)
        normalHidden.formUnion(between.subtracting(visibleAlways))

        rareHidden.subtract(visibleAlways)
        rareHidden.subtract(normalHidden)
        rareHidden.formUnion(
            leftOfSecondary
                .subtracting(visibleAlways)
                .subtracting(normalHidden)
        )

        return true
    }

    /// Clears both hidden zones.
    public mutating func reset() {
        normalHidden.removeAll()
        rareHidden.removeAll()
    }
}

/// Visual color style for the menu bar bird-track icons.
public enum IconColorStyle: String, CaseIterable {
    case system
    case canary
}

/// Persists `ZoneManager` state and user preferences in `UserDefaults`.
public final class ZoneStore {
    private enum Keys {
        static let normalHidden = "normalHiddenIDs"
        static let rareHidden = "rareHiddenIDs"
        static let removedExtras = "removedMenuExtraIDs"
        static let autoHideSeconds = "autoHideSeconds"
        static let iconColorStyle = "iconColorStyle"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadZones() -> ZoneManager {
        let normal = Set(defaults.stringArray(forKey: Keys.normalHidden) ?? [])
        let rare = Set(defaults.stringArray(forKey: Keys.rareHidden) ?? [])
        return ZoneManager(normalHidden: normal, rareHidden: rare)
    }

    public func saveZones(_ manager: ZoneManager) {
        defaults.set(manager.normalHidden.sorted(), forKey: Keys.normalHidden)
        defaults.set(manager.rareHidden.sorted(), forKey: Keys.rareHidden)
    }

    public func clearZones() {
        defaults.removeObject(forKey: Keys.normalHidden)
        defaults.removeObject(forKey: Keys.rareHidden)
    }

    public var removedExtras: Set<String> {
        get { Set(defaults.stringArray(forKey: Keys.removedExtras) ?? []) }
        set { defaults.set(newValue.sorted(), forKey: Keys.removedExtras) }
    }

    public var autoHideSeconds: Int {
        get { defaults.integer(forKey: Keys.autoHideSeconds) }
        set { defaults.set(newValue, forKey: Keys.autoHideSeconds) }
    }

    public var iconColorStyle: IconColorStyle {
        get {
            guard let raw = defaults.string(forKey: Keys.iconColorStyle),
                  let style = IconColorStyle(rawValue: raw) else {
                return .system
            }
            return style
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.iconColorStyle) }
    }
}
