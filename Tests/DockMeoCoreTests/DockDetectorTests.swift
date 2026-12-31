import CoreGraphics
import DockMeoCore
import XCTest

final class DockDetectorTests: XCTestCase {
    private let primary = RawScreenDescriptor(
        id: 1,
        name: "Built-in Retina Display",
        backingScaleFactor: 2.0,
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: CGRect(x: 67, y: 0, width: 1445, height: 949),
        safeAreaTop: 32.0
    )

    private let secondary = RawScreenDescriptor(
        id: 3,
        name: "DELL U2520DR",
        backingScaleFactor: 1.0,
        frame: CGRect(x: -476, y: 982, width: 2560, height: 1440),
        visibleFrame: CGRect(x: -476, y: 982, width: 2560, height: 1440),
        safeAreaTop: 0.0
    )

    func testEmptyScreensGuard() {
        let displays = DockDetector.resolveDisplays(screens: [], rawWindows: [])
        XCTAssertTrue(displays.isEmpty)
        let dock = DockDetector.estimateDockState(
            displays: [],
            prefs: DockPreferencesSnapshot(orientation: .bottom, tileSize: 48, isAutoHide: false, persistentAppCount: 8, persistentOtherCount: 1, showRecents: false, recentAppCount: 0),
            runningRegularBundleIDs: [],
            rawWindows: []
        )
        XCTAssertNil(dock)
    }

    func testPerDisplayMenuBarDetectionWhenVisibleFrameOmitsBar() {
        let rawWindows = [
            RawWindowDictionary(number: 2565, ownerPID: 1, ownerName: "Window Server", name: nil, bounds: CGRect(x: 0, y: 0, width: 1512, height: 33), layer: 24, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 50339, ownerPID: 1, ownerName: "Window Server", name: nil, bounds: CGRect(x: -476, y: -1440, width: 2560, height: 30), layer: 24, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 47359, ownerPID: 99, ownerName: "Screenshot", name: nil, bounds: CGRect(x: 0, y: 0, width: 1512, height: 982), layer: 24, alpha: 1.0, isOnscreen: true)
        ]
        let displays = DockDetector.resolveDisplays(screens: [primary, secondary], rawWindows: rawWindows)
        XCTAssertEqual(displays.count, 2)
        XCTAssertEqual(displays[0].menuBarBottomQuartz, 33)
        XCTAssertEqual(displays[1].menuBarBottomQuartz, -1410)
    }

    func testRejectsFullScreenLayer20DockContainer() {
        let displays = DockDetector.resolveDisplays(screens: [primary], rawWindows: [])
        let fullScreenContainer = RawWindowDictionary(
            number: 24033,
            ownerPID: 500,
            ownerName: "Dock",
            name: nil,
            bounds: CGRect(x: 0, y: 0, width: 1512, height: 982),
            layer: 20,
            alpha: 1.0,
            isOnscreen: true
        )
        XCTAssertTrue(DockDetector.isFullScreenDockContainer(fullScreenContainer.bounds, on: displays[0]))

        let pinned: Set<String> = [
            "com.example.p1", "com.example.p2", "com.example.p3", "com.example.p4",
            "com.example.p5", "com.example.p6", "com.example.p7", "com.example.p8"
        ]
        let running: [String?] = [
            "com.apple.finder",
            "com.example.p1", "com.example.p2", "com.example.p3", "com.example.p4",
            "com.example.p5", "com.example.p6",
            "com.example.u1", "com.example.u2", "com.example.u3", "com.example.u4", "com.example.u5"
        ]
        let prefs = DockPreferencesSnapshot(
            orientation: .left,
            tileSize: 47,
            isAutoHide: false,
            persistentAppCount: 8,
            pinnedBundleIDs: pinned,
            persistentOtherCount: 1,
            showRecents: false,
            recentAppCount: 0
        )
        let rawMenu = [
            RawWindowDictionary(number: 2565, ownerPID: 1, ownerName: "Window Server", name: nil, bounds: CGRect(x: 0, y: 0, width: 1512, height: 33), layer: 24, alpha: 1.0, isOnscreen: true),
            fullScreenContainer
        ]
        let resolvedDisplays = DockDetector.resolveDisplays(screens: [primary], rawWindows: rawMenu)
        let state = DockDetector.estimateDockState(displays: resolvedDisplays, prefs: prefs, runningRegularBundleIDs: running, rawWindows: rawMenu)
        XCTAssertNotNil(state)
        XCTAssertEqual(state?.orientation, .left)
        XCTAssertEqual(state?.estimatedSlotCount, 16)
        XCTAssertEqual(state!.quartzPillRect.minY, 101.0, accuracy: 1.5)
        XCTAssertEqual(state!.quartzPillRect.height, 812.0, accuracy: 3.0)
        XCTAssertEqual(state!.quartzPillRect.width, 61, accuracy: 0.5)
        XCTAssertLessThan(state?.quartzPillRect.width ?? 999, 120)
        XCTAssertFalse(state?.isCollapsedOffscreen ?? true)
    }

    func testAutoHideDockMarksCollapsedOffscreen() {
        let hiddenScreen = RawScreenDescriptor(
            id: 1,
            name: "Primary",
            backingScaleFactor: 2.0,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 949),
            safeAreaTop: 32
        )
        let displays = DockDetector.resolveDisplays(screens: [hiddenScreen], rawWindows: [])
        let prefs = DockPreferencesSnapshot(orientation: .bottom, tileSize: 48, isAutoHide: true, persistentAppCount: 8, persistentOtherCount: 1, showRecents: true, recentAppCount: 2)
        let state = DockDetector.estimateDockState(displays: displays, prefs: prefs, runningRegularBundleIDs: [], rawWindows: [])
        XCTAssertEqual(state?.isCollapsedOffscreen, true)
    }

    func testBottomDockRimOutsetMatchesTahoe() {
        let bottomScreen = RawScreenDescriptor(
            id: 1,
            name: "Primary",
            backingScaleFactor: 2.0,
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 70, width: 1440, height: 806),
            safeAreaTop: 24
        )
        let displays = DockDetector.resolveDisplays(screens: [bottomScreen], rawWindows: [])
        let prefs = DockPreferencesSnapshot(orientation: .bottom, tileSize: 48, isAutoHide: false, persistentAppCount: 8, persistentOtherCount: 1, showRecents: false, recentAppCount: 0)
        let state = DockDetector.estimateDockState(displays: displays, prefs: prefs, runningRegularBundleIDs: [], rawWindows: [])
        XCTAssertNotNil(state)
        XCTAssertEqual(state?.orientation, .bottom)
        XCTAssertEqual(state!.quartzPillRect.minY, 826, accuracy: 0.5)
    }
}
