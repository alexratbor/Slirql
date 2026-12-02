import XCTest
@testable import SlirqlCore

final class ZoneManagerTests: XCTestCase {
    func testInitRemovesOverlapsPreferringNormalZone() {
        let manager = ZoneManager(
            normalHidden: ["com.example.a", "com.example.b"],
            rareHidden: ["com.example.b", "com.example.c"]
        )
        XCTAssertEqual(manager.normalHidden, ["com.example.a", "com.example.b"])
        XCTAssertEqual(manager.rareHidden, ["com.example.c"])
    }

    func testHiddenBundleIDsByState() {
        let manager = ZoneManager(
            normalHidden: ["com.example.normal"],
            rareHidden: ["com.example.rare"]
        )
        XCTAssertEqual(
            manager.hiddenBundleIDs(isPrimaryOpen: false, isDeepOpen: false),
            ["com.example.normal", "com.example.rare"]
        )
        XCTAssertEqual(
            manager.hiddenBundleIDs(isPrimaryOpen: true, isDeepOpen: false),
            ["com.example.rare"]
        )
        XCTAssertEqual(
            manager.hiddenBundleIDs(isPrimaryOpen: true, isDeepOpen: true),
            []
        )
    }

    func testReconcileWhenAllZonesVisible() {
        var manager = ZoneManager()
        let items = [
            MenuBarItem(bundleID: "com.example.deep", x: 100),
            MenuBarItem(bundleID: "com.example.hidden", x: 300),
            MenuBarItem(bundleID: "com.example.always", x: 500)
        ]

        let valid = manager.reconcile(
            items: items,
            primaryChevronX: 400,
            secondaryChevronX: 200,
            isDeepOpen: true
        )

        XCTAssertTrue(valid)
        XCTAssertEqual(manager.rareHidden, ["com.example.deep"])
        XCTAssertEqual(manager.normalHidden, ["com.example.hidden"])
    }

    func testReconcilePreservesUnscannedHiddenItemsWhenMissingFromScan() {
        var manager = ZoneManager(
            normalHidden: ["com.example.oldNormal"],
            rareHidden: ["com.example.oldDeep"]
        )
        let items = [
            MenuBarItem(bundleID: "com.example.deep1", x: 100),
            MenuBarItem(bundleID: "com.example.deep2", x: 140),
            MenuBarItem(bundleID: "com.example.always", x: 500)
        ]

        let valid = manager.reconcile(
            items: items,
            primaryChevronX: 400,
            secondaryChevronX: 200,
            isDeepOpen: true
        )

        XCTAssertTrue(valid)
        XCTAssertEqual(manager.normalHidden, ["com.example.oldNormal"])
        XCTAssertEqual(manager.rareHidden, ["com.example.oldDeep", "com.example.deep1", "com.example.deep2"])
    }

    func testReconcileMovesItemWhenObservedInAnotherZone() {
        var manager = ZoneManager(
            normalHidden: ["com.example.movingToDeep"],
            rareHidden: ["com.example.movingToNormal", "com.example.movingToAlways"]
        )
        let items = [
            MenuBarItem(bundleID: "com.example.movingToDeep", x: 120),
            MenuBarItem(bundleID: "com.example.movingToNormal", x: 300),
            MenuBarItem(bundleID: "com.example.movingToAlways", x: 500)
        ]

        let valid = manager.reconcile(
            items: items,
            primaryChevronX: 400,
            secondaryChevronX: 200,
            isDeepOpen: true
        )

        XCTAssertTrue(valid)
        XCTAssertEqual(manager.normalHidden, ["com.example.movingToNormal"])
        XCTAssertEqual(manager.rareHidden, ["com.example.movingToDeep"])
    }

    func testReconcilePrimaryOnlyClearsNormalWhenMovedToAlwaysVisible() {
        var manager = ZoneManager(
            normalHidden: ["com.example.app1"],
            rareHidden: ["com.example.deep"]
        )
        let items = [
            MenuBarItem(bundleID: "com.example.app1", x: 450)
        ]

        let valid = manager.reconcile(
            items: items,
            primaryChevronX: 400,
            secondaryChevronX: 200,
            isDeepOpen: false
        )

        XCTAssertTrue(valid)
        XCTAssertTrue(manager.normalHidden.isEmpty)
        XCTAssertEqual(manager.rareHidden, ["com.example.deep"])
    }

    func testReconcileInvertedChevronsPreservesNonOverlappingDeepZone() {
        var manager = ZoneManager(
            normalHidden: [],
            rareHidden: ["com.example.deep", "com.example.moved"]
        )
        let items = [
            MenuBarItem(bundleID: "com.example.moved", x: 500),
            MenuBarItem(bundleID: "com.example.left", x: 150)
        ]

        let valid = manager.reconcile(
            items: items,
            primaryChevronX: 300,
            secondaryChevronX: 350,
            isDeepOpen: false
        )

        XCTAssertFalse(valid)
        XCTAssertEqual(manager.normalHidden, ["com.example.left"])
        XCTAssertEqual(manager.rareHidden, ["com.example.deep"])
    }
}
