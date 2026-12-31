import CoreGraphics
import DockMeoCore
import XCTest

final class CatPostureGraphTests: XCTestCase {
    private let notchedPrimary = DisplayMetrics(
        id: 1,
        name: "Built-in Retina Display",
        isPrimary: true,
        backingScaleFactor: 2.0,
        appKitFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        appKitVisibleFrame: CGRect(x: 67, y: 0, width: 1445, height: 949),
        safeAreaTop: 32,
        quartzFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        menuBarBottomQuartz: 33,
        auxiliaryTopLeftQuartz: CGRect(x: 0, y: 0, width: 663, height: 32),
        auxiliaryTopRightQuartz: CGRect(x: 848, y: 0, width: 664, height: 32)
    )

    func testForbiddenDirectEdgesAreRejected() {
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .sleep(.curled), to: .jump(.launch)))
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .sleep(.loaf), to: .jump(.anticipate)))
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .sleep(.belly), to: .walk))
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .sleep(.curled), to: .groom))
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .walk, to: .sleep(.curled)))
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .jump(.apex), to: .sleep(.loaf)))
        XCTAssertFalse(CatPostureGraph.isDirectEdgeAllowed(from: .jump(.land), to: .sleep(.curled)))

        XCTAssertTrue(CatPostureGraph.isDirectEdgeAllowed(from: .sleep(.curled), to: .wakeStretchToSit))
        XCTAssertTrue(CatPostureGraph.isDirectEdgeAllowed(from: .sleep(.curled), to: .wakeStartleUp))
        XCTAssertTrue(CatPostureGraph.isDirectEdgeAllowed(from: .sit, to: .sitToLieDown))
        XCTAssertTrue(CatPostureGraph.isDirectEdgeAllowed(from: .jump(.land), to: .sit))
    }

    func testPlannerExpandsAsleepToJumpThroughLegalIntermediates() {
        let target = Perch(displayID: 1, kind: .windowEdge, windowID: 9, title: "Orca", y: 33, x1: 355, x2: 655, isMenuBarSafePocket: true)
        let normal = CatPostureGraph.planTransition(from: .sleep(.loaf), toGoal: .jump(to: target, customTargetX: nil), isEmergency: false)
        XCTAssertEqual(normal, [.wakeStretchToSit, .sitLook(faceX: target.centerX), .jump(to: target, customTargetX: nil)])

        let emergency = CatPostureGraph.planTransition(from: .sleep(.loaf), toGoal: .jump(to: target, customTargetX: nil), isEmergency: true)
        XCTAssertEqual(emergency, [.wakeStartleUp, .jump(to: target, customTargetX: nil)])

        let walkToSleep = CatPostureGraph.planTransition(from: .walk, toGoal: .sleep(.curled))
        XCTAssertEqual(walkToSleep, [.sit, .sitToLieDown(.curled), .sleep(.curled)])

        let landToSleep = CatPostureGraph.planTransition(from: .jump(.land), toGoal: .sleep(.belly))
        XCTAssertEqual(landToSleep, [.sit, .sitToLieDown(.belly), .sleep(.belly)])
    }

    func testThreeTapDrowsyWakeAndDecayAndStrokeIsolation() {
        let dock = DockState(displayID: 1, orientation: .left, quartzPillRect: CGRect(x: 10, y: 101, width: 61, height: 812), tileSize: 47, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 12)
        let snap = PerchSolver.solve(displays: [notchedPrimary], dockState: dock, windows: [], catSize: .medium)
        let sm = CatStateMachine(seed: 9, catSize: .medium)
        sm.snapToInitialPerch(snapshot: snap)
        XCTAssertTrue(CatPostureGraph.isAsleep(sm.state))

        // Drag stroke while asleep MUST NOT increment tapCount or wake the cat!
        sm.onStrokeCat()
        XCTAssertEqual(sm.tapCount, 0)
        XCTAssertTrue(CatPostureGraph.isAsleep(sm.state))

        // Tap 1 -> stays asleep, ear twitch + "ưm..."
        sm.onTapCat()
        XCTAssertEqual(sm.tapCount, 1)
        XCTAssertEqual(sm.state, .sleepTap1EarTwitch)
        XCTAssertEqual(sm.speechBubble?.text, "ưm...")

        // Decay expires after 3.8s -> resets tapCount to 0/3!
        for _ in 0..<85 {
            sm.step(dt: 0.05, snapshot: snap, windows: [])
        }
        XCTAssertEqual(sm.tapCount, 0)
        XCTAssertTrue(CatPostureGraph.isAsleep(sm.state))

        // Full 3-tap wake chain!
        sm.onTapCat()
        XCTAssertEqual(sm.tapCount, 1)
        XCTAssertEqual(sm.state, .sleepTap1EarTwitch)
        XCTAssertEqual(sm.speechBubble?.text, "ưm...")

        sm.onTapCat()
        XCTAssertEqual(sm.tapCount, 2)
        XCTAssertEqual(sm.state, .sleepTap2PawOverNose)
        XCTAssertEqual(sm.speechBubble?.text, "5p nữa...")

        sm.onTapCat()
        XCTAssertEqual(sm.tapCount, 0)
        XCTAssertEqual(sm.state, .wakeStretchToSit)

        var sawPetted = false
        for _ in 0..<60 {
            sm.step(dt: 0.04, snapshot: snap, windows: [])
            if sm.state == .petted { sawPetted = true; break }
        }
        XCTAssertTrue(sawPetted)

        // Awake 1 tap pets immediately!
        sm.setPreviewMode(.sit, snapshot: snap)
        for _ in 0..<15 { sm.step(dt: 0.04, snapshot: snap, windows: []) }
        sm.onTapCat()
        XCTAssertEqual(sm.state, .petted)
    }

    func testSideZBubblesNeverUseUppercaseForeheadZ() {
        let dock = DockState(displayID: 1, orientation: .left, quartzPillRect: CGRect(x: 10, y: 101, width: 61, height: 812), tileSize: 47, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 12)
        let snap = PerchSolver.solve(displays: [notchedPrimary], dockState: dock, windows: [], catSize: .medium)
        let sm = CatStateMachine(seed: 12, catSize: .medium)
        sm.snapToInitialPerch(snapshot: snap)

        var spawnedZCount = 0
        for _ in 0..<120 {
            sm.step(dt: 0.04, snapshot: snap, windows: [])
            for p in sm.particles where p.kind == .z {
                spawnedZCount += 1
                XCTAssertEqual(p.glyph, "z")
                XCTAssertGreaterThan(abs(p.x - sm.position.x), 18.0)
            }
        }
        XCTAssertGreaterThan(spawnedZCount, 0)
    }

    func testMenuBarThreeBlockerSubtractionOnNotchedDisplay() {
        let orca = WindowInfo(id: 49729, ownerPID: 14178, ownerName: "Orca", title: "Orca", quartzFrame: CGRect(x: 67, y: 33, width: 1445, height: 949), zIndex: 0)
        let bgMax = WindowInfo(id: 1276, ownerPID: 1231, ownerName: "Google Chrome", title: "Chrome", quartzFrame: CGRect(x: 67, y: 33, width: 1445, height: 949), zIndex: 1)
        let statusRaw = [
            RawWindowDictionary(number: 1, ownerPID: 1010, ownerName: "Control Center", name: nil, bounds: CGRect(x: 960, y: 0, width: 554, height: 33), layer: 25, alpha: 1.0, isOnscreen: true)
        ]

        let snap = PerchSolver.solve(
            displays: [notchedPrimary],
            dockState: nil,
            windows: [orca, bgMax],
            catSize: .medium,
            rawWindows: statusRaw,
            frontmostAppName: "Orca"
        )
        let orcaPockets = snap.windowPerches.filter { $0.windowID == 49729 && $0.isMenuBarSafePocket }
        XCTAssertEqual(orcaPockets.count, 2)
        // Left-of-notch pocket ~[340..655] and right-of-notch pocket [856, 952]
        XCTAssertGreaterThanOrEqual(orcaPockets[0].x1, 300)
        XCTAssertLessThanOrEqual(orcaPockets[0].x2, 656)
        XCTAssertEqual(orcaPockets[1].x1, 856, accuracy: 1.0)
        XCTAssertEqual(orcaPockets[1].x2, 952, accuracy: 1.0)

        // Background maximized window at zIndex 1 is cancelled by front Orca at zIndex 0!
        XCTAssertFalse(snap.windowPerches.contains(where: { $0.windowID == 1276 }))
    }

    func testZeroJumpTrajectoryOrTargetRingVisualsInBothModes() {
        XCTAssertFalse(OverlayRenderPolicy.drawsJumpTrajectory)
        XCTAssertFalse(OverlayRenderPolicy.drawsJumpTargetRing)
        XCTAssertFalse(OverlayRenderPolicy.shouldRenderJumpVisuals(showDebugOverlay: false))
        XCTAssertFalse(OverlayRenderPolicy.shouldRenderJumpVisuals(showDebugOverlay: true))

        let dock = DockState(displayID: 1, orientation: .left, quartzPillRect: CGRect(x: 10, y: 101, width: 61, height: 812), tileSize: 47, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 12)
        let orca = WindowInfo(id: 49729, ownerPID: 14178, ownerName: "Orca", title: "Orca", quartzFrame: CGRect(x: 67, y: 33, width: 1445, height: 949), zIndex: 0)
        let snap = PerchSolver.solve(displays: [notchedPrimary], dockState: dock, windows: [orca], catSize: .medium, frontmostAppName: "Orca")
        let sm = CatStateMachine(seed: 1, catSize: .medium)
        sm.snapToInitialPerch(snapshot: snap)
        XCTAssertTrue(sm.jumpToMenuBarPocket(snapshot: snap))

        var sawAnticipate = false
        var sawJump = false
        for _ in 0..<180 {
            sm.step(dt: 0.03, snapshot: snap, windows: [orca])
            if case .jump(let phase) = sm.state {
                if phase == .anticipate { sawAnticipate = true }
                if phase == .launch || phase == .apex || phase == .descent { sawJump = true }
                XCTAssertFalse(OverlayRenderPolicy.shouldRenderJumpVisuals(showDebugOverlay: false))
                XCTAssertFalse(OverlayRenderPolicy.shouldRenderJumpVisuals(showDebugOverlay: true))
            }
            if case .sleep = sm.state { break }
        }
        XCTAssertTrue(sawAnticipate)
        XCTAssertTrue(sawJump)
    }

    func testFrameInkAwareTopBezelClampingFor33ptMenuBarPocket() {
        let availableHeadroom: CGFloat = 32.0
        for clip in [MochiClipKind.sleepCurled, .sleepLoaf, .sleepTap1EarTwitch, .sleepTap2PawOverNose] {
            let s = MochiSpriteAtlas.topBezelClampedScale(
                breed: .calico,
                size: .medium,
                clip: clip,
                frameIndex: 0,
                availableHeadroom: availableHeadroom
            )
            XCTAssertEqual(s, 1.0, accuracy: 0.001, "Expected 1.0x full plump sleeping size for \(clip)")
        }

        let sitScale = MochiSpriteAtlas.topBezelClampedScale(
            breed: .calico,
            size: .medium,
            clip: .sit,
            frameIndex: 0,
            availableHeadroom: availableHeadroom
        )
        XCTAssertGreaterThanOrEqual(sitScale, 0.70)
        XCTAssertLessThanOrEqual(sitScale, 0.88)
    }
}
