import CoreGraphics
import DockMeoCore
import XCTest

final class CatStateMachineTests: XCTestCase {
    private let display = DisplayMetrics(
        id: 1,
        name: "Primary",
        isPrimary: true,
        backingScaleFactor: 2.0,
        appKitFrame: CGRect(x: 0, y: 0, width: 1280, height: 720),
        appKitVisibleFrame: CGRect(x: 0, y: 76, width: 1280, height: 616),
        safeAreaTop: 28,
        quartzFrame: CGRect(x: 0, y: 0, width: 1280, height: 720),
        menuBarBottomQuartz: 28
    )

    func testThreePoseSleepRotation() {
        let dock = DockState(displayID: 1, orientation: .bottom, quartzPillRect: CGRect(x: 340, y: 630, width: 600, height: 68), tileSize: 48, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 8)
        let snap = PerchSolver.solve(displays: [display], dockState: dock, windows: [], catSize: .medium)
        let sm = CatStateMachine(seed: 123, catSize: .medium)
        sm.snapToInitialPerch(snapshot: snap)

        var seenPoses = Set<SleepPose>()
        for _ in 0..<4500 {
            sm.step(dt: 0.04, snapshot: snap, windows: [])
            if case .sleep(let pose) = sm.state {
                seenPoses.insert(pose)
            }
            if seenPoses.count == 3 { break }
        }
        XCTAssertEqual(seenPoses, Set(SleepPose.allCases))
    }

    func testVerticalDockParkourWakesProperlyAndCoversAllJumpPhases() {
        let dock = DockState(displayID: 1, orientation: .left, quartzPillRect: CGRect(x: 16, y: 180, width: 62, height: 340), tileSize: 48, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 8)
        let win = WindowInfo(id: 7, ownerPID: 100, ownerName: "Notes", quartzFrame: CGRect(x: 420, y: 260, width: 420, height: 260), zIndex: 0)
        let snap = PerchSolver.solve(displays: [display], dockState: dock, windows: [win], catSize: .medium)
        let sm = CatStateMachine(seed: 7, catSize: .medium)
        sm.snapToInitialPerch(snapshot: snap)
        XCTAssertEqual(sm.anchorKind, .dockTop)
        XCTAssertTrue(CatPostureGraph.isAsleep(sm.state))

        var sawWakeStretch = false
        var sawSitLook = false
        var sawLieDown = false
        var sawPhases = Set<JumpPhase>()

        XCTAssertTrue(sm.jumpToWindowSleepSpot(snapshot: snap))
        XCTAssertEqual(sm.state, .wakeStretchToSit)

        for _ in 0..<240 {
            sm.step(dt: 0.03, snapshot: snap, windows: [win])
            if sm.state == .wakeStretchToSit { sawWakeStretch = true }
            if sm.state == .sitLook { sawSitLook = true }
            if sm.state == .sitToLieDown { sawLieDown = true }
            if case .jump(let phase) = sm.state {
                sawPhases.insert(phase)
            }
            if case .sleep = sm.state { break }
        }
        XCTAssertTrue(sawWakeStretch)
        XCTAssertTrue(sawSitLook)
        XCTAssertTrue(sawLieDown)
        XCTAssertTrue(sawPhases.contains(.anticipate))
        XCTAssertTrue(sawPhases.contains(.launch))
        XCTAssertTrue(sawPhases.contains(.apex))
        XCTAssertTrue(sawPhases.contains(.descent))
        XCTAssertTrue(sawPhases.contains(.land))
        XCTAssertEqual(sm.anchoredWindowID, 7)
    }

    func testTracksGentlyMovedWindowAndStartlesWhenOccluded() {
        let dock = DockState(displayID: 1, orientation: .left, quartzPillRect: CGRect(x: 16, y: 180, width: 62, height: 340), tileSize: 48, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 8)
        let win1 = WindowInfo(id: 1, ownerPID: 100, ownerName: "Notes", quartzFrame: CGRect(x: 420, y: 260, width: 420, height: 260), zIndex: 0)
        let snap1 = PerchSolver.solve(displays: [display], dockState: dock, windows: [win1], catSize: .medium)
        let sm = CatStateMachine(seed: 42, catSize: .medium)
        sm.snapToInitialPerch(snapshot: snap1)
        _ = sm.jumpToWindowSleepSpot(snapshot: snap1)
        for _ in 0..<240 {
            sm.step(dt: 0.03, snapshot: snap1, windows: [win1])
            if case .sleep = sm.state { break }
        }
        let xBefore = sm.position.x
        let movedWin = WindowInfo(id: 1, ownerPID: 100, ownerName: "Notes", quartzFrame: CGRect(x: 480, y: 260, width: 420, height: 260), zIndex: 0)
        let snapMoved = PerchSolver.solve(displays: [display], dockState: dock, windows: [movedWin], catSize: .medium)
        sm.step(dt: 0.02, snapshot: snapMoved, windows: [movedWin])
        XCTAssertEqual(sm.position.x - xBefore, 60, accuracy: 0.5)

        let blocker = WindowInfo(id: 2, ownerPID: 101, ownerName: "Chrome", quartzFrame: CGRect(x: 460, y: 100, width: 500, height: 400), zIndex: 0)
        let movedBehind = WindowInfo(id: 1, ownerPID: 100, ownerName: "Notes", quartzFrame: CGRect(x: 480, y: 260, width: 420, height: 260), zIndex: 1)
        let snapBlocked = PerchSolver.solve(displays: [display], dockState: dock, windows: [blocker, movedBehind], catSize: .medium)
        sm.step(dt: 0.02, snapshot: snapBlocked, windows: [blocker, movedBehind])
        XCTAssertEqual(sm.state, .wakeStartleUp)

        var sawRecoveryJump = false
        for _ in 0..<160 {
            sm.step(dt: 0.03, snapshot: snapBlocked, windows: [blocker, movedBehind])
            if case .jump = sm.state {
                sawRecoveryJump = true
            }
            if case .sleep = sm.state { break }
        }
        XCTAssertTrue(sawRecoveryJump)
        XCTAssertNotEqual(sm.anchoredWindowID, 1)
        XCTAssertNotNil(sm.lastValidPerch)
    }

    func testTuckedOffscreenWhenZeroPerchesExist() {
        let empty = PerchSnapshot(displays: [], dockState: nil, dockPerches: [], windowPerches: [], blockedSpans: [], trafficLights: [])
        let sm = CatStateMachine()
        sm.snapToInitialPerch(snapshot: empty)
        XCTAssertEqual(sm.state, .tuckedOffscreen)
    }

    func testPreviewModesAndReduceMotion() {
        let dock = DockState(displayID: 1, orientation: .bottom, quartzPillRect: CGRect(x: 340, y: 630, width: 600, height: 68), tileSize: 48, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 8)
        let snap = PerchSolver.solve(displays: [display], dockState: dock, windows: [], catSize: .medium)
        let sm = CatStateMachine()
        sm.snapToInitialPerch(snapshot: snap)
        sm.setPreviewMode(.sleepLoaf, snapshot: snap)
        for _ in 0..<35 { sm.step(dt: 0.03, snapshot: snap, windows: []) }
        XCTAssertEqual(sm.state, .sleep(.loaf))

        sm.setPreviewMode(.groom, snapshot: snap)
        XCTAssertEqual(sm.state, .wakeStretchToSit)
        var sawSitToGroom = false
        for _ in 0..<60 {
            sm.step(dt: 0.03, snapshot: snap, windows: [])
            if sm.state == .sitToGroom { sawSitToGroom = true }
            if sm.state == .groom { break }
        }
        XCTAssertTrue(sawSitToGroom)
        XCTAssertEqual(sm.state, .groom)

        sm.setPreviewMode(.move, snapshot: snap)
        XCTAssertTrue(sm.firefly.isActive)

        sm.setReduceMotion(true)
        sm.onTapCat()
        XCTAssertEqual(sm.state, .petted)
    }
}
