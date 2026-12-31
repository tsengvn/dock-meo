import CoreGraphics
import DockMeoCore
import XCTest

final class PerchSolverTests: XCTestCase {
    private let primary = DisplayMetrics(
        id: 1,
        name: "Primary",
        isPrimary: true,
        backingScaleFactor: 2.0,
        appKitFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        appKitVisibleFrame: CGRect(x: 67, y: 0, width: 1445, height: 949),
        safeAreaTop: 32,
        quartzFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        menuBarBottomQuartz: 33
    )

    func testStrictZeroWindowInteriorAndTrafficLightsExclusion() {
        let win = WindowInfo(id: 10, ownerPID: 100, ownerName: "Notes", quartzFrame: CGRect(x: 300, y: 200, width: 500, height: 300), zIndex: 0)
        let snap = PerchSolver.solve(displays: [primary], dockState: nil, windows: [win], catSize: .medium)
        XCTAssertEqual(snap.windowPerches.count, 1)
        let p = snap.windowPerches[0]
        XCTAssertEqual(p.y, win.quartzFrame.minY)
        XCTAssertEqual(p.x1, 380)
        XCTAssertEqual(p.x2, 784)
        XCTAssertEqual(snap.trafficLights.count, 1)
        XCTAssertEqual(snap.trafficLights[0].x2, 378)
    }

    func testFrontOccluderOnlyZOrderSubtraction() {
        let termFront = WindowInfo(id: 2, ownerPID: 102, ownerName: "Terminal", quartzFrame: CGRect(x: 310, y: 266, width: 410, height: 230), zIndex: 0)
        let notesBehind = WindowInfo(id: 1, ownerPID: 101, ownerName: "Notes", quartzFrame: CGRect(x: 560, y: 368, width: 570, height: 240), zIndex: 1)
        let snap = PerchSolver.solve(displays: [primary], dockState: nil, windows: [termFront, notesBehind], catSize: .medium)
        let notesPerch = snap.windowPerches.first(where: { $0.windowID == 1 })
        XCTAssertNotNil(notesPerch)
        XCTAssertEqual(notesPerch!.x1, 734)
        XCTAssertEqual(notesPerch!.x2, 1114)
        // Front window Terminal is NOT subtracted by behind window Notes!
        let termPerch = snap.windowPerches.first(where: { $0.windowID == 2 })
        XCTAssertEqual(termPerch?.x1, 390)
        XCTAssertEqual(termPerch?.x2, 704)
    }

    func testAdjacentMaximizedWindowDoesNotBlockLeftDockTop() {
        let dock = DockState(
            displayID: 1,
            orientation: .left,
            quartzPillRect: CGRect(x: 10, y: 101, width: 61, height: 812),
            tileSize: 47,
            isAutoHide: false,
            isCollapsedOffscreen: false,
            estimatedSlotCount: 16
        )
        let chrome = WindowInfo(id: 1, ownerPID: 100, ownerName: "Chrome", quartzFrame: CGRect(x: 67, y: 33, width: 1445, height: 949), zIndex: 0)
        let snap = PerchSolver.solve(displays: [primary], dockState: dock, windows: [chrome], catSize: .medium, frontmostAppName: "Chrome")
        XCTAssertEqual(snap.dockPerches.count, 1)
        XCTAssertEqual(snap.dockPerches[0].kind, .dockTop)
        XCTAssertEqual(snap.dockPerches[0].x1, 16)
        XCTAssertEqual(snap.dockPerches[0].x2, 64)
        // On non-notched 1512 display, Menu Bar safe pocket is ALSO available right of left menus!
        XCTAssertTrue(snap.windowPerches.allSatisfy(\.isMenuBarSafePocket))
    }

    func testAdjacentMaximizedWindowClampsRightDockTopInnerEdge() {
        let rightPrimary = DisplayMetrics(
            id: 1,
            name: "Primary",
            isPrimary: true,
            backingScaleFactor: 2.0,
            appKitFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            appKitVisibleFrame: CGRect(x: 0, y: 0, width: 1445, height: 949),
            safeAreaTop: 32,
            quartzFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarBottomQuartz: 33
        )
        let rightDock = DockState(
            displayID: 1,
            orientation: .right,
            quartzPillRect: CGRect(x: 1441, y: 101, width: 61, height: 812),
            tileSize: 47,
            isAutoHide: false,
            isCollapsedOffscreen: false,
            estimatedSlotCount: 16
        )
        let orca = WindowInfo(id: 2, ownerPID: 101, ownerName: "Orca", quartzFrame: CGRect(x: 0, y: 33, width: 1445, height: 949), zIndex: 0)
        let snap = PerchSolver.solve(displays: [rightPrimary], dockState: rightDock, windows: [orca], catSize: .medium)
        XCTAssertEqual(snap.dockPerches.count, 1)
        XCTAssertEqual(snap.dockPerches[0].kind, .dockTop)
        XCTAssertEqual(snap.dockPerches[0].x1, 1448)
        XCTAssertEqual(snap.dockPerches[0].x2, 1496)
    }

    func testPerDisplayMenuBarClearanceOnNegativeYSecondaryDisplay() {
        let dell = DisplayMetrics(
            id: 3,
            name: "DELL",
            isPrimary: false,
            backingScaleFactor: 1.0,
            appKitFrame: CGRect(x: -476, y: 982, width: 2560, height: 1440),
            appKitVisibleFrame: CGRect(x: -476, y: 982, width: 2560, height: 1440),
            safeAreaTop: 0,
            quartzFrame: CGRect(x: -476, y: -1440, width: 2560, height: 1440),
            menuBarBottomQuartz: -1410
        )
        let tooHighWin = WindowInfo(id: 1, ownerPID: 10, ownerName: "TopBlocked", quartzFrame: CGRect(x: -200, y: -1425, width: 900, height: 600), zIndex: 0)
        let menuPocketWin = WindowInfo(id: 2, ownerPID: 11, ownerName: "Safari", quartzFrame: CGRect(x: -200, y: -1410, width: 1600, height: 600), zIndex: 1)
        let normalWin = WindowInfo(id: 3, ownerPID: 12, ownerName: "Windows App", quartzFrame: CGRect(x: -267, y: -1336, width: 1849, height: 1072), zIndex: 2)

        let snap = PerchSolver.solve(displays: [primary, dell], dockState: nil, windows: [tooHighWin, menuPocketWin, normalWin], catSize: .medium)
        XCTAssertFalse(snap.windowPerches.contains(where: { $0.windowID == 1 }))
        XCTAssertTrue(snap.windowPerches.contains(where: { $0.windowID == 2 && $0.isMenuBarSafePocket }))
        XCTAssertTrue(snap.windowPerches.contains(where: { $0.windowID == 3 && !$0.isMenuBarSafePocket }))
    }

    func testCatSizeScalesMinimumWidths() {
        let narrowWin = WindowInfo(id: 1, ownerPID: 100, ownerName: "Tiny", quartzFrame: CGRect(x: 200, y: 200, width: 152, height: 200), zIndex: 0)
        let smallSnap = PerchSolver.solve(displays: [primary], dockState: nil, windows: [narrowWin], catSize: .small)
        let largeSnap = PerchSolver.solve(displays: [primary], dockState: nil, windows: [narrowWin], catSize: .large)
        XCTAssertEqual(smallSnap.windowPerches.count, 1)
        XCTAssertTrue(largeSnap.windowPerches.isEmpty)
    }

    func testZeroPerchesReturnsEmptySnapshot() {
        let snap = PerchSolver.solve(displays: [], dockState: nil, windows: [], catSize: .medium)
        XCTAssertTrue(snap.allPerches.isEmpty)
    }
}
