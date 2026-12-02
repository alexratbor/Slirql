import AppKit
import ApplicationServices
import os.log

private let engineLog = Logger(subsystem: "com.alexratnikov.slirql", category: "Engine")

@objc private protocol AssessmentAssertion {
    @objc(activateWithConfiguration:completionHandler:)
    func activate(with configuration: AnyObject, completionHandler: @escaping (NSError?) -> Void)
    func invalidate()
}

public enum EngineError: LocalizedError {
    case unavailable
    case configurationFailed

    public var errorDescription: String? {
        switch self {
        case .unavailable:
            return "MenuBarClientCore.framework is unavailable on this macOS version."
        case .configurationFailed:
            return "Failed to construct MBAssessmentModeConfiguration."
        }
    }
}

/// Idempotent bridge to macOS 27+ `MenuBarClientCore` (`MBAssessmentModeAssertion`).
/// Only activates a new assertion when the allowed bundle ID list actually changes.
public final class MenuBarAgentBridge {
    private static let frameworkPath =
        "/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore"
    private static let configInit =
        NSSelectorFromString("initWithAllowedSystemItems:allowedBundleIdentifiers:")

    private let assertionClass: NSObject.Type?
    private let configurationClass: NSObject.Type?

    private var active: (assertion: AssessmentAssertion, list: [String])?
    private var pending: AssessmentAssertion?
    private var pendingID: ObjectIdentifier?
    private var pendingList: [String]?

    public var isAvailable: Bool { assertionClass != nil }
    public private(set) var appliedList: [String]?

    public init() {
        guard dlopen(Self.frameworkPath, RTLD_NOW) != nil,
              let aClass = NSClassFromString("MBAssessmentModeAssertion") as? NSObject.Type,
              let cClass = NSClassFromString("MBAssessmentModeConfiguration") as? NSObject.Type,
              aClass.instancesRespond(to: #selector(AssessmentAssertion.activate(with:completionHandler:))),
              aClass.instancesRespond(to: #selector(AssessmentAssertion.invalidate)),
              cClass.instancesRespond(to: Self.configInit)
        else {
            engineLog.error("MenuBarClientCore.framework unavailable")
            assertionClass = nil
            configurationClass = nil
            return
        }
        assertionClass = aClass
        configurationClass = cClass
        engineLog.info("MenuBarClientCore loaded successfully")
    }

    /// Computes the sorted allow-list of bundle IDs that should remain visible in the menu bar.
    public static func makeAllowList(
        hiddenApps: Set<String>,
        ownBundleID: String,
        runningApps: [NSRunningApplication] = NSWorkspace.shared.runningApplications
    ) -> [String] {
        let running = runningApps.compactMap { app -> String? in
            guard app.activationPolicy != .prohibited else { return nil }
            return app.bundleIdentifier
        }
        return Set(running)
            .subtracting(hiddenApps)
            .union(AXScanner.alwaysAllowedBundleIDs)
            .union([ownBundleID])
            .sorted()
    }

    /// Applies an allow-list of bundle IDs. No-ops if the same list is already active or pending.
    public func restrict(allowedBundleIDs: [String], completion: @escaping (Error?) -> Void = { _ in }) {
        guard let aClass = assertionClass, let cClass = configurationClass else {
            completion(EngineError.unavailable)
            return
        }

        if pending == nil, let active, active.list == allowedBundleIDs {
            completion(nil)
            return
        }
        if pending != nil, pendingList == allowedBundleIDs {
            completion(nil)
            return
        }

        let systemItems = (0..<64).map { NSNumber(value: $0) } as NSArray
        guard let allocated = (cClass as AnyObject).perform(NSSelectorFromString("alloc"))?
                .takeUnretainedValue(),
              let config = allocated.perform(Self.configInit,
                                             with: systemItems,
                                             with: allowedBundleIDs as NSArray)?
                  .takeRetainedValue()
        else {
            completion(EngineError.configurationFailed)
            return
        }

        pending?.invalidate()
        let assertion = unsafeBitCast(aClass.init(), to: AssessmentAssertion.self)
        pending = assertion
        pendingID = ObjectIdentifier(assertion as AnyObject)
        pendingList = allowedBundleIDs

        assertion.activate(with: config) { [weak self] error in
            DispatchQueue.main.async {
                guard let self,
                      let id = self.pendingID,
                      id == ObjectIdentifier(assertion as AnyObject)
                else { return }

                self.pending = nil
                self.pendingID = nil
                self.pendingList = nil

                if let error {
                    assertion.invalidate()
                    engineLog.error("Failed to apply allow-list: \(error.localizedDescription, privacy: .public)")
                    completion(error)
                } else {
                    self.active?.assertion.invalidate()
                    self.active = (assertion, allowedBundleIDs)
                    self.appliedList = allowedBundleIDs
                    completion(nil)
                }
            }
        }
    }

    /// Releases any active or pending restriction, making all menu bar items visible.
    public func release() {
        guard active != nil || pending != nil else { return }
        pending?.invalidate()
        pending = nil
        pendingID = nil
        pendingList = nil
        active?.assertion.invalidate()
        active = nil
        appliedList = nil
        engineLog.info("Menu bar restriction released")
    }
}

/// Manages legacy `SystemUIServer` `.menu` extras (such as Time Machine).
public final class SystemUIServerExtras {
    private typealias Handle = UnsafeMutableRawPointer
    private typealias GetFunction = @convention(c) (CFString, UnsafeMutablePointer<Handle?>) -> OSStatus
    private typealias AddFunction = @convention(c) (CFURL, Int32, Int32, Int32, Int32, Int32) -> OSStatus
    private typealias RemoveFunction = @convention(c) (Handle, Int32) -> OSStatus

    private struct Functions {
        let get: GetFunction
        let add: AddFunction
        let remove: RemoveFunction
    }

    private static let frameworkPath =
        "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
    private static let extrasDirectory = URL(fileURLWithPath: "/System/Library/CoreServices/Menu Extras")

    private let functions: Functions?
    private let bundles: [String: URL]

    public init() {
        bundles = Self.extraBundles()
        guard let framework = dlopen(Self.frameworkPath, RTLD_NOW),
              let get = dlsym(framework, "CoreMenuExtraGetMenuExtra"),
              let add = dlsym(framework, "CoreMenuExtraAddMenuExtra"),
              let remove = dlsym(framework, "CoreMenuExtraRemoveMenuExtra")
        else {
            functions = nil
            return
        }
        functions = Functions(
            get: unsafeBitCast(get, to: GetFunction.self),
            add: unsafeBitCast(add, to: AddFunction.self),
            remove: unsafeBitCast(remove, to: RemoveFunction.self)
        )
    }

    public static func isExtra(_ bundleID: String) -> Bool {
        bundleID.hasPrefix("com.apple.menuextra.")
    }

    public func loadedExtraIDs() -> [String] {
        bundles.keys
            .map { ($0, handle($0)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
    }

    @discardableResult
    public func remove(_ id: String) -> Bool {
        let value = handle(id)
        guard let functions, value > 0, let extra = Handle(bitPattern: Int(value)) else { return false }
        return functions.remove(extra, 0) == noErr
    }

    @discardableResult
    public func restore(_ id: String) -> Bool {
        guard let functions, let url = bundles[id] else { return false }
        return functions.add(url as CFURL, 0, 0, 0, 0, 0) == noErr
    }

    private func handle(_ id: String) -> Int32 {
        var extra: Handle?
        guard let functions, functions.get(id as CFString, &extra) == noErr else { return 0 }
        return Int32(truncatingIfNeeded: Int(bitPattern: extra))
    }

    private static func extraBundles() -> [String: URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: extrasDirectory,
            includingPropertiesForKeys: nil
        )) ?? []
        return Dictionary(
            urls.filter { $0.pathExtension == "menu" }.compactMap { url in
                Bundle(url: url)?.bundleIdentifier.map { ($0, url) }
            },
            uniquingKeysWith: { first, _ in first }
        )
    }
}
