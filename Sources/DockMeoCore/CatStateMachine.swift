import CoreGraphics
import Foundation

public final class CatStateMachine: @unchecked Sendable {
    public private(set) var displayID: UInt32 = 0
    public private(set) var position: CGPoint = .zero
    public private(set) var facing: CGFloat = 1
    public private(set) var state: CatActivityState = .tuckedOffscreen
    public private(set) var stateTime: Double = 0
    public private(set) var stateDuration: Double = 3.6
    public private(set) var walkPhase: Double = 0
    public private(set) var groomPhase: Double = 0
    public private(set) var globalTime: Double = 0
    public private(set) var squashX: CGFloat = 1
    public private(set) var squashY: CGFloat = 1
    public private(set) var rotation: CGFloat = 0
    public private(set) var isBlinking: Bool = false
    public private(set) var earTwitchAmount: CGFloat = 0
    public private(set) var anchorKind: PerchKind?
    public private(set) var anchoredWindowID: UInt32?
    public private(set) var winOffsetX: CGFloat = 0
    public private(set) var statusCaption: String = "Đang tìm chỗ nằm ấm áp..."
    public private(set) var previewMode: AnimationPreviewMode = .auto
    public private(set) var reduceMotion: Bool = false
    public private(set) var catSize: CatSize = .medium
    public private(set) var nextSleepPose: SleepPose = .curled
    public private(set) var lastWindowID: UInt32?
    public private(set) var lastValidPerch: Perch?
    public private(set) var jumpTrajectory: JumpTrajectory?
    public private(set) var firefly = FireflyState()
    public private(set) var particles: [ParticleItem] = []

    private var blinkTimer: Double = 2.6
    private var earTwitchTimer: Double = 2.4
    private var zSpawnTimer: Double = 0.25
    private var heartSpawnTimer: Double = 0.05
    private var sparkleSpawnTimer: Double = 1.15
    private var nextParticleID: UInt64 = 1
    private var targetX: CGFloat = 0
    private var afterArrive: AfterArriveAction?
    private var postStartlePerch: Perch?
    private var prePetState: CatActivityState = .sit
    private var sleepCyclesDone: Int = 0
    private var patrolStepCount: Int = 0
    private var currentSeed: UInt64

    private enum AfterArriveAction {
        case patrol
        case walkHere
        case sit
        case groom
        case sleep(SleepPose?)
    }

    public init(seed: UInt64 = 0xD0C4_C475, catSize: CatSize = .medium) {
        self.currentSeed = seed
        self.catSize = catSize
    }

    public func setCatSize(_ size: CatSize) {
        catSize = size
    }

    public func setReduceMotion(_ enabled: Bool) {
        reduceMotion = enabled
    }

    public func setPreviewMode(_ mode: AnimationPreviewMode, snapshot: PerchSnapshot) {
        previewMode = mode
        switch mode {
        case .auto:
            statusCaption = "Đã bật Tự động (Auto AI)"
        case .move:
            triggerMovePreview(snapshot: snapshot)
        case .sit:
            firefly.isActive = false
            if case .jump = state {
                afterArrive = .sit
            } else if ensureValidAnchorOrJump(snapshot: snapshot, afterArrive: .sit) {
                state = .sit
                stateTime = 0
                stateDuration = 999
                statusCaption = "Ngồi vẫy đuôi ngoan ngoãn"
            }
        case .groom:
            firefly.isActive = false
            if case .jump = state {
                afterArrive = .groom
            } else if ensureValidAnchorOrJump(snapshot: snapshot, afterArrive: .groom) {
                state = .groom
                stateTime = 0
                stateDuration = 999
                groomPhase = 0
                sparkleSpawnTimer = 0.9
                statusCaption = "Đang liếm lông & rửa mặt sạch sẽ"
            }
        case .jump:
            firefly.isActive = false
            _ = jumpToWindowSleepSpot(snapshot: snapshot)
        case .sleepCurled:
            triggerSleepPreview(pose: .curled, snapshot: snapshot)
        case .sleepLoaf:
            triggerSleepPreview(pose: .loaf, snapshot: snapshot)
        case .sleepBelly:
            triggerSleepPreview(pose: .belly, snapshot: snapshot)
        }
    }

    @discardableResult
    public func returnToDock(snapshot: PerchSnapshot) -> Bool {
        firefly.isActive = false
        guard let dockPerch = snapshot.dockPerches.first else {
            return jumpToWindowSleepSpot(snapshot: snapshot)
        }
        let isBottom = dockPerch.kind == .dockBottom
        return beginJump(to: dockPerch, afterArrive: isBottom ? .patrol : .sleep(nil), customTargetX: nil)
    }

    @discardableResult
    public func jumpToWindowSleepSpot(snapshot: PerchSnapshot) -> Bool {
        firefly.isActive = false
        guard let wp = chooseWindowSleepPerch(snapshot: snapshot) else {
            if let dp = snapshot.dockPerches.first {
                statusCaption = "Chưa có rìa cửa sổ đủ trống — ở lại trên Dock"
                if state == .tuckedOffscreen {
                    snap(to: dp)
                }
                return false
            }
            state = .tuckedOffscreen
            statusCaption = "Đang nghỉ chờ chỗ trống..."
            return false
        }
        return beginJump(to: wp, afterArrive: .sleep(nil), customTargetX: nil)
    }

    public func pet() {
        guard state != .tuckedOffscreen else { return }
        if case .jump = state { return }
        if state != .petted {
            prePetState = state
        }
        state = .petted
        stateTime = 0
        stateDuration = 1.45
        heartSpawnTimer = 0.02
        spawnHeart()
        statusCaption = "Gừ gừ... thích được nựng quá!"
    }

    public func snapToInitialPerch(snapshot: PerchSnapshot) {
        if let dp = snapshot.dockPerches.first {
            snap(to: dp)
        } else if let wp = snapshot.windowPerches.first {
            snap(to: wp)
        } else {
            state = .tuckedOffscreen
            anchorKind = nil
            anchoredWindowID = nil
            lastValidPerch = nil
            statusCaption = "Tạm ẩn — chưa có rìa cửa sổ hoặc Dock trống"
        }
    }

    private func snap(to perch: Perch) {
        displayID = perch.displayID
        let pad = padding(for: perch.kind)
        let startX = max(perch.x1 + pad, min(perch.x2 - pad, perch.centerX))
        position = CGPoint(x: startX, y: perch.y)
        anchorKind = perch.kind
        anchoredWindowID = perch.windowID
        lastValidPerch = perch
        if let originX = perch.windowOriginX, perch.windowID != nil {
            winOffsetX = startX - originX
        }
        if perch.kind == .dockBottom {
            state = .walk
            stateTime = 0
            stateDuration = 4.2
            targetX = pickWalkTarget(on: perch, towardFirefly: false)
            facing = targetX >= position.x ? 1 : -1
            statusCaption = "Đang đi dạo lon ton trên Dock"
        } else {
            enterSleep(on: perch, forcedPose: nextSleepPose)
        }
    }

    public func step(dt rawDT: Double, snapshot: PerchSnapshot, windows: [WindowInfo]) {
        let dt = min(0.05, max(0.001, rawDT))
        globalTime += dt

        updateBlinkAndEarTwitch(dt: dt)
        updateParticles(dt: dt)

        if firefly.isActive {
            firefly.elapsed += dt
            firefly.phase += dt * 4.5
            if firefly.elapsed >= firefly.duration {
                firefly.isActive = false
            }
        }

        if state == .tuckedOffscreen {
            if let recovery = snapshot.dockPerches.first ?? snapshot.windowPerches.first {
                snap(to: recovery)
            }
            return
        }

        if case .jump = state {
            // Skip anchor loss checks mid-flight.
        } else {
            updateWindowAnchor(windows: windows)
            if state != .startled {
                if let valid = findContainingPerch(snapshot: snapshot) {
                    lastValidPerch = valid
                    displayID = valid.displayID
                    if anchorKind != .windowEdge {
                        position.y = valid.y
                        let pad = padding(for: valid.kind)
                        position.x = max(valid.x1 + pad, min(valid.x2 - pad, position.x))
                    }
                    if let originX = valid.windowOriginX, valid.windowID != nil {
                        winOffsetX = position.x - originX
                    }
                } else {
                    let preferDock = snapshot.dockState?.orientation == .bottom
                    let escape = chooseNearestPerch(
                        snapshot: snapshot,
                        preferDock: preferDock,
                        excludeWindowID: anchoredWindowID
                    )
                    triggerStartled(
                        reason: "Ui! Chỗ nằm bị che hoặc chạm Menu Bar — né nhanh!",
                        escapePerch: escape
                    )
                }
            }
        }

        stateTime += dt
        squashX += (1.0 - squashX) * CGFloat(min(1.0, dt * 14.0))
        squashY += (1.0 - squashY) * CGFloat(min(1.0, dt * 14.0))
        rotation += (0.0 - rotation) * CGFloat(min(1.0, dt * 12.0))

        switch state {
        case .tuckedOffscreen:
            break

        case .startled:
            squashX = reduceMotion ? 1.0 : 0.88
            squashY = reduceMotion ? 1.0 : 1.18
            if stateTime >= stateDuration {
                let dest = postStartlePerch ?? chooseNearestPerch(snapshot: snapshot, preferDock: false, excludeWindowID: anchoredWindowID)
                postStartlePerch = nil
                if let dest {
                    _ = beginJump(to: dest, afterArrive: dest.kind == .dockBottom ? .patrol : .sleep(nil), customTargetX: nil)
                } else {
                    state = .tuckedOffscreen
                    anchorKind = nil
                    anchoredWindowID = nil
                    lastValidPerch = nil
                    statusCaption = "Tạm ẩn — chưa còn rìa trống nào an toàn"
                }
            }

        case .jump(let phase):
            stepJump(phase: phase, dt: dt, snapshot: snapshot, windows: windows)

        case .walk, .run:
            stepMove(isRun: state == .run, dt: dt, snapshot: snapshot, windows: windows)

        case .sit:
            if previewMode == .auto && stateTime >= stateDuration {
                state = .groom
                stateTime = 0
                stateDuration = 3.8
                groomPhase = 0
                sparkleSpawnTimer = 1.1
                statusCaption = "Đang liếm lông & rửa mặt sạch sẽ"
            }

        case .groom:
            groomPhase += dt * 3.5
            sparkleSpawnTimer -= dt
            if sparkleSpawnTimer <= 0 {
                spawnSparkle(at: CGPoint(x: position.x + 12 * facing, y: position.y - 25 * catSize.scale))
                sparkleSpawnTimer = 1.55
            }
            if previewMode == .auto && stateTime >= stateDuration {
                enterSleep(on: lastValidPerch, forcedPose: nil)
            }

        case .sleep(let pose):
            zSpawnTimer -= dt
            if zSpawnTimer <= 0 {
                let driftDir: CGFloat
                if anchorKind == .dockTop {
                    if snapshot.dockState?.orientation == .left {
                        driftDir = -1.0
                    } else if snapshot.dockState?.orientation == .right {
                        driftDir = 1.0
                    } else {
                        driftDir = facing
                    }
                } else {
                    driftDir = facing
                }
                spawnZ(pose: pose, outwardDirection: driftDir)
                zSpawnTimer = 1.15 + nextUnit() * 0.35
            }
            if previewMode == .auto && stateTime >= stateDuration {
                handleAutoSleepComplete(snapshot: snapshot)
            }

        case .petted:
            heartSpawnTimer -= dt
            if heartSpawnTimer <= 0 {
                spawnHeart()
                heartSpawnTimer = 0.34
            }
            if stateTime >= stateDuration {
                let restore = prePetState
                stateTime = 0
                if case .sleep(let pose) = restore {
                    enterSleep(on: lastValidPerch, forcedPose: pose)
                } else if case .jump = restore {
                    state = .sit
                    stateDuration = 2.6
                } else {
                    state = restore
                    stateDuration = max(2.2, stateDuration)
                }
            }
        }
    }

    private func stepJump(phase: JumpPhase, dt: Double, snapshot: PerchSnapshot, windows: [WindowInfo]) {
        guard var traj = jumpTrajectory else {
            state = .sit
            stateTime = 0
            return
        }

        switch phase {
        case .anticipate:
            let dur = reduceMotion ? 0.08 : 0.40
            let t = min(1.0, stateTime / dur)
            if !reduceMotion {
                squashX = 1.16 + CGFloat(sin(t * .pi * 5.0)) * 0.05
                squashY = 0.78 - CGFloat(sin(t * .pi * 5.0)) * 0.03
            }
            if stateTime >= dur {
                if reduceMotion {
                    arrive(at: traj.targetPerch, windows: windows)
                    return
                }
                state = .jump(.launch)
                stateTime = 0
                stateDuration = traj.duration
                spawnDust(at: position)
                statusCaption = traj.targetPerch.kind == .windowEdge
                    ? "Đang nhảy lên rìa \"\(traj.targetPerch.title)\"!"
                    : "Đang bật nhảy về Dock!"
            }

        case .launch, .apex, .descent:
            if traj.targetPerch.kind == .windowEdge,
               let liveTarget = snapshot.windowPerches.first(where: { $0.windowID == traj.targetPerch.windowID }) {
                let pad = padding(for: liveTarget.kind)
                let newToX = max(liveTarget.x1 + pad, min(liveTarget.x2 - pad, liveTarget.centerX))
                traj = JumpTrajectory(
                    from: traj.from,
                    to: CGPoint(x: newToX, y: liveTarget.y),
                    arcHeight: traj.arcHeight,
                    duration: traj.duration,
                    targetPerch: liveTarget
                )
                jumpTrajectory = traj
            }

            let progress = min(1.0, stateTime / max(0.05, traj.duration))
            position = traj.point(at: progress)
            rotation = traj.tangentSlopeAngle(at: progress, facing: facing)
            squashX = 1.14
            squashY = 0.88

            let nextPhase: JumpPhase
            if progress < 0.30 {
                nextPhase = .launch
            } else if progress < 0.68 {
                nextPhase = .apex
            } else {
                nextPhase = .descent
            }
            state = .jump(nextPhase)

            if progress >= 1.0 {
                arrive(at: traj.targetPerch, windows: windows)
            }

        case .land:
            if stateTime >= 0.18 {
                let settled = findContainingPerch(snapshot: snapshot) ?? lastValidPerch
                let action = afterArrive
                afterArrive = nil
                jumpTrajectory = nil
                applyArrivalAction(action, on: settled)
            }
        }
    }

    private func arrive(at target: Perch, windows: [WindowInfo]) {
        let pad = padding(for: target.kind)
        let landedX = max(target.x1 + pad, min(target.x2 - pad, jumpTrajectory?.to.x ?? target.centerX))
        position = CGPoint(x: landedX, y: target.y)
        displayID = target.displayID
        rotation = 0
        squashX = reduceMotion ? 1.0 : 1.24
        squashY = reduceMotion ? 1.0 : 0.74
        anchorKind = target.kind
        anchoredWindowID = target.windowID
        lastValidPerch = target
        if let wid = target.windowID, let win = windows.first(where: { $0.id == wid }) {
            winOffsetX = position.x - win.quartzFrame.minX
        } else if let originX = target.windowOriginX, target.windowID != nil {
            winOffsetX = position.x - originX
        }
        spawnDust(at: position)
        state = .jump(.land)
        stateTime = 0
        stateDuration = 0.18
        if previewMode == .jump {
            statusCaption = "Hạ cánh êm ái trên \"\(target.title)\""
        }
    }

    private func applyArrivalAction(_ action: AfterArriveAction?, on perch: Perch?) {
        switch action {
        case .sit:
            state = .sit
            stateTime = 0
            stateDuration = 3.2
            statusCaption = "Ngồi vẫy đuôi ngoan ngoãn"
        case .groom:
            state = .groom
            stateTime = 0
            stateDuration = 4.2
            groomPhase = 0
            statusCaption = "Đang liếm lông & rửa mặt sạch sẽ"
        case .walkHere:
            if let perch {
                state = .walk
                stateTime = 0
                stateDuration = 4.4
                targetX = pickWalkTarget(on: perch, towardFirefly: false)
                facing = targetX >= position.x ? 1 : -1
                statusCaption = "Đi dạo trên rìa \"\(perch.title)\""
            } else {
                state = .sit
                stateTime = 0
            }
        case .sleep(let forcedPose):
            enterSleep(on: perch, forcedPose: forcedPose)
        case .patrol, .none:
            if let perch, perch.kind == .dockBottom {
                state = .walk
                stateTime = 0
                stateDuration = 4.4
                targetX = pickWalkTarget(on: perch, towardFirefly: false)
                facing = targetX >= position.x ? 1 : -1
                statusCaption = "Đang đi dạo lon ton trên Dock"
            } else {
                enterSleep(on: perch, forcedPose: nil)
            }
        }
    }

    private func stepMove(isRun: Bool, dt: Double, snapshot: PerchSnapshot, windows: [WindowInfo]) {
        let speed: CGFloat = (isRun ? 96.0 : 44.0) * catSize.scale
        if let perch = lastValidPerch {
            let pad = padding(for: perch.kind)
            if isRun && firefly.isActive {
                firefly.x = max(perch.x1 + 18, min(perch.x2 - 18, firefly.x + CGFloat(sin(firefly.phase * 0.7)) * 28 * CGFloat(dt)))
                firefly.y = perch.y - 18 * catSize.scale + CGFloat(sin(firefly.phase * 1.4)) * 5
                targetX = firefly.x
            }
            targetX = max(perch.x1 + pad, min(perch.x2 - pad, targetX))
        }

        let dx = targetX - position.x
        if abs(dx) > 2.5 {
            facing = dx > 0 ? 1 : -1
            let stepX = min(abs(dx), speed * CGFloat(dt))
            position.x += (dx > 0 ? stepX : -stepX)
            if let wid = anchoredWindowID, let win = windows.first(where: { $0.id == wid }) {
                winOffsetX = position.x - win.quartzFrame.minX
            }
            walkPhase += dt * (isRun ? 18.0 : 11.0)
        } else if let perch = lastValidPerch {
            if previewMode == .move && perch.kind == .dockTop {
                walkPhase += dt * 11.0
                targetX = pickWalkTarget(on: perch, towardFirefly: false)
            } else if previewMode == .auto && stateTime >= stateDuration {
                patrolStepCount += 1
                if perch.kind == .dockBottom && !isRun && patrolStepCount % 3 == 0 && perch.width >= 140 {
                    launchFireflyChase(on: perch)
                } else {
                    firefly.isActive = false
                    state = .sit
                    stateTime = 0
                    stateDuration = 2.6
                    statusCaption = "Ngồi nghỉ & vẫy đuôi"
                }
            } else {
                targetX = pickWalkTarget(on: perch, towardFirefly: isRun)
                facing = targetX >= position.x ? 1 : -1
            }
        }

        if isRun && previewMode == .auto && stateTime >= stateDuration {
            firefly.isActive = false
            state = .walk
            stateTime = 0
            stateDuration = 3.0
            statusCaption = "Đang đi dạo lon ton trên Dock"
        }
    }

    private func handleAutoSleepComplete(snapshot: PerchSnapshot) {
        let isBottomDock = snapshot.dockState?.orientation == .bottom
        if isBottomDock {
            if anchorKind == .dockBottom, let dp = snapshot.dockPerches.first {
                if dp.width >= 140 && nextUnit() < 0.35 {
                    launchFireflyChase(on: dp)
                } else {
                    state = .walk
                    stateTime = 0
                    stateDuration = 4.6
                    targetX = pickWalkTarget(on: dp, towardFirefly: false)
                    facing = targetX >= position.x ? 1 : -1
                    statusCaption = "Thức dậy! Đi dạo trên Dock"
                }
            } else if let dp = snapshot.dockPerches.first {
                _ = beginJump(to: dp, afterArrive: .patrol, customTargetX: nil)
            } else if let wp = chooseWindowSleepPerch(snapshot: snapshot) {
                _ = beginJump(to: wp, afterArrive: .sleep(nil), customTargetX: nil)
            } else {
                stateTime = 0
            }
        } else {
            if anchorKind == .dockTop {
                if let wp = chooseWindowSleepPerch(snapshot: snapshot) {
                    _ = beginJump(to: wp, afterArrive: .sleep(nil), customTargetX: nil)
                } else {
                    enterSleep(on: lastValidPerch, forcedPose: nil)
                }
            } else {
                sleepCyclesDone += 1
                if sleepCyclesDone % 2 == 1, let dp = snapshot.dockPerches.first {
                    _ = beginJump(to: dp, afterArrive: .sleep(nil), customTargetX: nil)
                } else if let wp = chooseWindowSleepPerch(snapshot: snapshot) {
                    _ = beginJump(to: wp, afterArrive: .sleep(nil), customTargetX: nil)
                } else if let dp = snapshot.dockPerches.first {
                    _ = beginJump(to: dp, afterArrive: .sleep(nil), customTargetX: nil)
                } else {
                    stateTime = 0
                }
            }
        }
    }

    private func triggerMovePreview(snapshot: PerchSnapshot) {
        if let dp = snapshot.dockPerches.first, dp.kind == .dockBottom {
            if anchorKind == .dockBottom && abs(position.y - dp.y) < 10 {
                launchFireflyChase(on: dp)
            } else {
                _ = beginJump(to: dp, afterArrive: .patrol, customTargetX: nil)
            }
            return
        }
        let widest = snapshot.windowPerches.max(by: { $0.width < $1.width })
        if let widest {
            if anchoredWindowID == widest.windowID {
                state = .walk
                stateTime = 0
                stateDuration = 999
                targetX = pickWalkTarget(on: widest, towardFirefly: false)
                facing = targetX >= position.x ? 1 : -1
                statusCaption = "Di chuyển qua lại trên \"\(widest.title)\""
            } else {
                _ = beginJump(to: widest, afterArrive: .walkHere, customTargetX: nil)
            }
        } else if let dp = snapshot.dockPerches.first {
            if dp.kind == .dockTop && anchorKind == .dockTop {
                state = .walk
                stateTime = 0
                stateDuration = 999
                targetX = pickWalkTarget(on: dp, towardFirefly: false)
                facing = targetX >= position.x ? 1 : -1
                statusCaption = "Đang chạy lon ton trên Top Dock"
            } else {
                _ = beginJump(to: dp, afterArrive: dp.kind == .dockTop ? .walkHere : .patrol, customTargetX: nil)
            }
        }
    }

    private func triggerSleepPreview(pose: SleepPose, snapshot: PerchSnapshot) {
        firefly.isActive = false
        if case .jump = state {
            afterArrive = .sleep(pose)
            return
        }
        if let current = findContainingPerch(snapshot: snapshot) {
            enterSleep(on: current, forcedPose: pose)
        } else if let dest = snapshot.dockPerches.first ?? chooseWindowSleepPerch(snapshot: snapshot) {
            _ = beginJump(to: dest, afterArrive: .sleep(pose), customTargetX: nil)
        }
    }

    private func ensureValidAnchorOrJump(snapshot: PerchSnapshot, afterArrive: AfterArriveAction) -> Bool {
        if findContainingPerch(snapshot: snapshot) != nil {
            return true
        }
        if let dest = snapshot.dockPerches.first ?? snapshot.windowPerches.first {
            _ = beginJump(to: dest, afterArrive: afterArrive, customTargetX: nil)
        }
        return false
    }

    private func launchFireflyChase(on perch: Perch) {
        firefly.isActive = true
        firefly.displayID = perch.displayID
        firefly.x = max(perch.x1 + 26, min(perch.x2 - 26, position.x < perch.centerX ? perch.x2 - 34 : perch.x1 + 34))
        firefly.y = perch.y - 18 * catSize.scale
        firefly.elapsed = 0
        firefly.duration = 4.6
        state = .run
        stateTime = 0
        stateDuration = 4.6
        targetX = firefly.x
        facing = targetX >= position.x ? 1 : -1
        statusCaption = "Chạy đuổi đom đóm trên Dock!"
    }

    private func enterSleep(on perch: Perch?, forcedPose: SleepPose?) {
        let pose: SleepPose
        if let forcedPose {
            pose = forcedPose
        } else {
            pose = nextSleepPose
            nextSleepPose = nextSleepPose.next
        }
        state = .sleep(pose)
        stateTime = 0
        stateDuration = perch?.kind == .dockTop ? 5.2 : 6.8
        zSpawnTimer = 0.22
        if let perch {
            displayID = perch.displayID
            anchorKind = perch.kind
            anchoredWindowID = perch.windowID
            lastValidPerch = perch
            if let wid = perch.windowID {
                lastWindowID = wid
                if let originX = perch.windowOriginX {
                    winOffsetX = position.x - originX
                }
                statusCaption = "Ngủ (\(pose.shortName)) trên \"\(perch.title)\""
            } else if perch.kind == .dockTop {
                statusCaption = "Ngủ (\(pose.shortName)) trên Top Dock"
            } else {
                statusCaption = "Ngủ (\(pose.shortName)) trên Dock"
            }
        }
    }

    @discardableResult
    private func beginJump(to perch: Perch, afterArrive: AfterArriveAction?, customTargetX: CGFloat?) -> Bool {
        let pad = padding(for: perch.kind)
        let destX: CGFloat
        if let customTargetX {
            destX = max(perch.x1 + pad, min(perch.x2 - pad, customTargetX))
        } else {
            destX = max(perch.x1 + pad, min(perch.x2 - pad, perch.centerX))
        }
        if state == .tuckedOffscreen {
            snap(to: perch)
            applyArrivalAction(afterArrive, on: perch)
            return true
        }
        let dist = hypot(destX - position.x, perch.y - position.y)
        let arcHeight = max(46.0, min(140.0, dist * 0.28 + (position.y > perch.y ? 26.0 : 10.0)))
        let duration = max(0.42, min(0.84, 0.34 + Double(dist) / 460.0))
        jumpTrajectory = JumpTrajectory(
            from: position,
            to: CGPoint(x: destX, y: perch.y),
            arcHeight: arcHeight,
            duration: duration,
            targetPerch: perch
        )
        facing = destX >= position.x ? 1 : -1
        self.afterArrive = afterArrive
        state = .jump(.anticipate)
        stateTime = 0
        stateDuration = reduceMotion ? 0.08 : 0.40
        anchorKind = perch.kind
        anchoredWindowID = nil
        displayID = perch.displayID
        statusCaption = perch.kind == .windowEdge
            ? "Lấy đà nhảy qua rìa \"\(perch.title)\"..."
            : "Lấy đà nhảy về \(perch.title)..."
        return true
    }

    private func triggerStartled(reason: String, escapePerch: Perch?) {
        if state == .startled { return }
        if case .jump = state { return }
        state = .startled
        stateTime = 0
        stateDuration = 0.26
        postStartlePerch = escapePerch
        anchoredWindowID = nil
        firefly.isActive = false
        spawnAlert()
        statusCaption = reason
    }

    private func updateWindowAnchor(windows: [WindowInfo]) {
        guard anchorKind == .windowEdge, let wid = anchoredWindowID else { return }
        if let win = windows.first(where: { $0.id == wid }) {
            position = CGPoint(x: win.quartzFrame.minX + winOffsetX, y: win.quartzFrame.minY)
        }
    }

    private func findContainingPerch(snapshot: PerchSnapshot) -> Perch? {
        guard let anchorKind else { return nil }
        let list = anchorKind == .windowEdge ? snapshot.windowPerches : snapshot.dockPerches
        let pad = padding(for: anchorKind)
        for perch in list {
            guard perch.kind == anchorKind else { continue }
            if anchorKind == .windowEdge && perch.windowID != anchoredWindowID { continue }
            guard abs(perch.y - position.y) <= 10 else { continue }
            if position.x >= perch.x1 + pad - 2 && position.x <= perch.x2 - pad + 2 {
                return perch
            }
        }
        return nil
    }

    private func chooseNearestPerch(snapshot: PerchSnapshot, preferDock: Bool, excludeWindowID: UInt32?) -> Perch? {
        var candidates = preferDock ? snapshot.dockPerches : snapshot.allPerches
        if candidates.isEmpty {
            candidates = snapshot.allPerches
        }
        guard !candidates.isEmpty else { return nil }
        if let excludeWindowID, candidates.count > 1 {
            let filtered = candidates.filter { $0.windowID != excludeWindowID }
            if !filtered.isEmpty { candidates = filtered }
        }
        return candidates.min {
            hypot($0.centerX - position.x, $0.y - position.y) < hypot($1.centerX - position.x, $1.y - position.y)
        }
    }

    private func chooseWindowSleepPerch(snapshot: PerchSnapshot) -> Perch? {
        let winPerches = snapshot.windowPerches
        guard !winPerches.isEmpty else { return nil }
        let others = winPerches.filter { $0.windowID != lastWindowID }
        let pool = others.isEmpty ? winPerches : others
        return pool.max { a, b in
            let scoreA = min(a.width, 180) - hypot(a.centerX - position.x, a.y - position.y) * 0.14
            let scoreB = min(b.width, 180) - hypot(b.centerX - position.x, b.y - position.y) * 0.14
            return scoreA < scoreB
        }
    }

    private func padding(for kind: PerchKind) -> CGFloat {
        kind == .dockTop ? (6.0 * catSize.scale) : (18.0 * catSize.scale)
    }

    private func pickWalkTarget(on perch: Perch, towardFirefly: Bool) -> CGFloat {
        let pad = padding(for: perch.kind) + 4.0
        let minX = perch.x1 + pad
        let maxX = perch.x2 - pad
        guard maxX > minX + 4 else { return perch.centerX }
        if towardFirefly && firefly.isActive {
            return max(minX, min(maxX, firefly.x))
        }
        let span = maxX - minX
        let r = CGFloat(nextUnit())
        if position.x - minX > maxX - position.x {
            return minX + r * span * 0.35
        } else {
            return maxX - r * span * 0.35
        }
    }

    private func updateBlinkAndEarTwitch(dt: Double) {
        blinkTimer -= dt
        if blinkTimer <= 0 {
            isBlinking.toggle()
            blinkTimer = isBlinking ? 0.14 : (2.6 + nextUnit() * 2.2)
        }
        earTwitchTimer -= dt
        if earTwitchTimer <= 0 {
            earTwitchAmount = 1.0
            earTwitchTimer = 2.4 + nextUnit() * 1.4
        }
        earTwitchAmount = max(0, earTwitchAmount - CGFloat(dt * 3.8))
    }

    private func updateParticles(dt: Double) {
        var idx = particles.count - 1
        while idx >= 0 {
            particles[idx].age += dt
            if particles[idx].age >= particles[idx].lifetime {
                particles.remove(at: idx)
            } else {
                particles[idx].x += particles[idx].vx * CGFloat(dt)
                particles[idx].y += particles[idx].vy * CGFloat(dt)
                switch particles[idx].kind {
                case .dust:
                    particles[idx].vx *= 0.92
                    particles[idx].vy *= 0.92
                case .z:
                    particles[idx].x += CGFloat(sin(particles[idx].age * 4.0) * 10.0 * dt)
                case .heart:
                    particles[idx].x += CGFloat(sin(particles[idx].age * 6.0) * 14.0 * dt)
                case .sparkle, .alert:
                    break
                }
            }
            idx -= 1
        }
    }

    private func spawnDust(at pt: CGPoint) {
        for i in 0..<4 {
            let dir: CGFloat = i < 2 ? -1 : 1
            particles.append(
                ParticleItem(
                    id: allocateParticleID(),
                    kind: .dust,
                    x: pt.x + dir * 8 + CGFloat((nextUnit() - 0.5) * 6),
                    y: pt.y - 3,
                    vx: dir * CGFloat(18 + nextUnit() * 22),
                    vy: -CGFloat(12 + nextUnit() * 16),
                    size: CGFloat(3.5 + nextUnit() * 2.5),
                    lifetime: 0.44 + nextUnit() * 0.16
                )
            )
        }
    }

    private func spawnZ(pose: SleepPose, outwardDirection: CGFloat = 1.0) {
        let dir: CGFloat = outwardDirection < 0 ? -1.0 : 1.0
        let xOffset: CGFloat = (anchorKind == .dockTop)
            ? (10.0 * dir)
            : ((pose == .belly ? -8 : 12) * facing)
        particles.append(
            ParticleItem(
                id: allocateParticleID(),
                kind: .z,
                x: position.x + xOffset + CGFloat((nextUnit() - 0.5) * 4),
                y: position.y - 24 * catSize.scale,
                vx: dir * CGFloat(8 + nextUnit() * 7),
                vy: -CGFloat(20 + nextUnit() * 8),
                size: CGFloat(10 + nextUnit() * 4),
                lifetime: 1.85,
                glyph: nextUnit() < 0.45 ? "Z" : "z"
            )
        )
    }

    private func spawnHeart() {
        particles.append(
            ParticleItem(
                id: allocateParticleID(),
                kind: .heart,
                x: position.x + CGFloat((nextUnit() - 0.5) * 20),
                y: position.y - 28 * catSize.scale,
                vx: CGFloat((nextUnit() - 0.5) * 22),
                vy: -CGFloat(34 + nextUnit() * 16),
                size: CGFloat(8 + nextUnit() * 4),
                lifetime: 1.15
            )
        )
    }

    private func spawnSparkle(at pt: CGPoint) {
        particles.append(
            ParticleItem(
                id: allocateParticleID(),
                kind: .sparkle,
                x: pt.x,
                y: pt.y,
                vx: CGFloat((nextUnit() - 0.5) * 14),
                vy: -CGFloat(18 + nextUnit() * 8),
                size: CGFloat(5 + nextUnit() * 2),
                lifetime: 0.58
            )
        )
    }

    private func spawnAlert() {
        particles.append(
            ParticleItem(
                id: allocateParticleID(),
                kind: .alert,
                x: position.x,
                y: position.y - 44 * catSize.scale,
                vx: 0,
                vy: -14,
                size: 13,
                lifetime: 0.45,
                glyph: "!"
            )
        )
    }

    private func allocateParticleID() -> UInt64 {
        let id = nextParticleID
        nextParticleID &+= 1
        return id
    }

    private func nextUnit() -> Double {
        currentSeed = currentSeed &* 6364136223846793005 &+ 1442695040888963407
        return Double((currentSeed >> 33) & 0x7FFF_FFFF) / Double(0x7FFF_FFFF)
    }

    public func currentFrameIndex() -> Int {
        switch state {
        case .sleep:
            return Int(globalTime * 3.0) % 8
        case .walk, .run:
            let norm = (walkPhase.truncatingRemainder(dividingBy: .pi * 2) + .pi * 2).truncatingRemainder(dividingBy: .pi * 2)
            return Int((norm / (.pi * 2)) * 8.0) % 8
        case .sit:
            return Int(globalTime * 2.4) % 6
        case .groom:
            let norm = (groomPhase.truncatingRemainder(dividingBy: .pi * 2) + .pi * 2).truncatingRemainder(dividingBy: .pi * 2)
            return Int((norm / (.pi * 2)) * 8.0) % 8
        case .jump(let phase):
            return JumpPhase.allCases.firstIndex(of: phase) ?? 0
        case .petted:
            return Int(globalTime * 6.0) % 4
        case .startled:
            return 0
        case .tuckedOffscreen:
            return 0
        }
    }

    public func makeSnapshot() -> CatSnapshot {
        CatSnapshot(
            displayID: displayID,
            position: position,
            facing: facing,
            state: state,
            stateTime: stateTime,
            walkPhase: walkPhase,
            groomPhase: groomPhase,
            frameIndex: currentFrameIndex(),
            squashX: squashX,
            squashY: squashY,
            rotation: rotation,
            isBlinking: isBlinking,
            earTwitchAmount: earTwitchAmount,
            anchorKind: anchorKind,
            anchoredWindowID: anchoredWindowID,
            statusCaption: statusCaption,
            jumpTrajectory: jumpTrajectory,
            firefly: firefly,
            particles: particles
        )
    }
}
