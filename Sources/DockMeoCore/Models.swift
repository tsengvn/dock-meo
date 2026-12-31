import CoreGraphics
import Foundation

public enum CatBreed: String, CaseIterable, Codable, Identifiable, Sendable {
    case calico
    case ginger
    case tuxedo
    case scottishFold

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .calico: "Tam Thể Mochi"
        case .ginger: "Mèo Cam Béo"
        case .tuxedo: "Tuxedo Đen Trắng"
        case .scottishFold: "Xám Tai Cụp"
        }
    }

    public var shortName: String {
        switch self {
        case .calico: "Tam Thể"
        case .ginger: "Cam Béo"
        case .tuxedo: "Tuxedo"
        case .scottishFold: "Tai Cụp"
        }
    }
}

public enum CatSize: String, CaseIterable, Codable, Identifiable, Sendable {
    case small
    case medium
    case large

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .small: "Nhỏ"
        case .medium: "Vừa"
        case .large: "Bự"
        }
    }

    public var scale: CGFloat {
        switch self {
        case .small: 0.84
        case .medium: 1.0
        case .large: 1.20
        }
    }

    public var catHeight: CGFloat {
        switch self {
        case .small: 32
        case .medium: 38
        case .large: 46
        }
    }

    public var minSleepWidth: CGFloat {
        switch self {
        case .small: 54
        case .medium: 64
        case .large: 76
        }
    }

    public var minDockWidth: CGFloat {
        switch self {
        case .small: 40
        case .medium: 48
        case .large: 58
        }
    }

    public var minTopCapWidth: CGFloat {
        switch self {
        case .small: 36
        case .medium: 42
        case .large: 48
        }
    }

    public var hitBoxSize: CGSize {
        switch self {
        case .small: CGSize(width: 44, height: 34)
        case .medium: CGSize(width: 52, height: 42)
        case .large: CGSize(width: 62, height: 50)
        }
    }
}

public enum SleepPose: String, CaseIterable, Codable, Identifiable, Sendable {
    case curled
    case loaf
    case belly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .curled: "Ngủ 1: Cuộn tròn"
        case .loaf: "Ngủ 2: Bánh mì"
        case .belly: "Ngủ 3: Phơi bụng"
        }
    }

    public var shortName: String {
        switch self {
        case .curled: "Cuộn tròn"
        case .loaf: "Bánh mì"
        case .belly: "Phơi bụng"
        }
    }

    public var next: SleepPose {
        switch self {
        case .curled: .loaf
        case .loaf: .belly
        case .belly: .curled
        }
    }
}

public enum JumpPhase: String, CaseIterable, Codable, Sendable {
    case anticipate
    case launch
    case apex
    case descent
    case land
}

public enum CatPosture: Equatable, Sendable {
    case asleep(SleepPose)
    case sitting
    case standing
    case airborne
}

public enum CatActivityState: Equatable, Sendable {
    case walk
    case run
    case sit
    case sitLook
    case sitToGroom
    case groom
    case groomToSit
    case sitToLieDown
    case sleepRoll
    case jump(JumpPhase)
    case sleep(SleepPose)
    case sleepTap1EarTwitch
    case sleepTap2PawOverNose
    case wakeStretchToSit
    case wakeStartleUp
    case petted
    case startled
    case tuckedOffscreen
}

public enum AnimationPreviewMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case auto
    case move
    case sit
    case groom
    case jump
    case sleepCurled
    case sleepLoaf
    case sleepBelly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: "Tự động (Auto AI)"
        case .move: "Di chuyển"
        case .sit: "Ngồi"
        case .groom: "Liếm lông"
        case .jump: "Nhảy rìa Window"
        case .sleepCurled: "Ngủ 1: Cuộn tròn"
        case .sleepLoaf: "Ngủ 2: Bánh mì"
        case .sleepBelly: "Ngủ 3: Phơi bụng"
        }
    }
}

public struct DisplayMetrics: Equatable, Identifiable, Sendable {
    public let id: UInt32
    public let name: String
    public let isPrimary: Bool
    public let backingScaleFactor: CGFloat
    public let appKitFrame: CGRect
    public let appKitVisibleFrame: CGRect
    public let safeAreaTop: CGFloat
    public let quartzFrame: CGRect
    public let menuBarBottomQuartz: CGFloat
    public let auxiliaryTopLeftQuartz: CGRect?
    public let auxiliaryTopRightQuartz: CGRect?
    public let notchQuartzSpan: ClosedRange<CGFloat>?

    public init(
        id: UInt32,
        name: String,
        isPrimary: Bool,
        backingScaleFactor: CGFloat,
        appKitFrame: CGRect,
        appKitVisibleFrame: CGRect,
        safeAreaTop: CGFloat,
        quartzFrame: CGRect,
        menuBarBottomQuartz: CGFloat,
        auxiliaryTopLeftQuartz: CGRect? = nil,
        auxiliaryTopRightQuartz: CGRect? = nil,
        notchQuartzSpan: ClosedRange<CGFloat>? = nil
    ) {
        self.id = id
        self.name = name
        self.isPrimary = isPrimary
        self.backingScaleFactor = backingScaleFactor
        self.appKitFrame = appKitFrame
        self.appKitVisibleFrame = appKitVisibleFrame
        self.safeAreaTop = safeAreaTop
        self.quartzFrame = quartzFrame
        self.menuBarBottomQuartz = menuBarBottomQuartz
        self.auxiliaryTopLeftQuartz = auxiliaryTopLeftQuartz
        self.auxiliaryTopRightQuartz = auxiliaryTopRightQuartz
        if let notchQuartzSpan {
            self.notchQuartzSpan = notchQuartzSpan
        } else if let left = auxiliaryTopLeftQuartz,
                  let right = auxiliaryTopRightQuartz,
                  right.minX - left.maxX > 4.0 {
            self.notchQuartzSpan = left.maxX...right.minX
        } else {
            self.notchQuartzSpan = nil
        }
    }
}

public enum DockOrientation: String, CaseIterable, Codable, Sendable {
    case bottom
    case left
    case right
}

public struct DockState: Equatable, Sendable {
    public let displayID: UInt32
    public let orientation: DockOrientation
    public let quartzPillRect: CGRect
    public let tileSize: CGFloat
    public let isAutoHide: Bool
    public let isCollapsedOffscreen: Bool
    public let estimatedSlotCount: Int

    public init(
        displayID: UInt32,
        orientation: DockOrientation,
        quartzPillRect: CGRect,
        tileSize: CGFloat,
        isAutoHide: Bool,
        isCollapsedOffscreen: Bool,
        estimatedSlotCount: Int
    ) {
        self.displayID = displayID
        self.orientation = orientation
        self.quartzPillRect = quartzPillRect
        self.tileSize = tileSize
        self.isAutoHide = isAutoHide
        self.isCollapsedOffscreen = isCollapsedOffscreen
        self.estimatedSlotCount = estimatedSlotCount
    }
}

public struct WindowInfo: Equatable, Identifiable, Sendable {
    public let id: UInt32
    public let ownerPID: Int32
    public let ownerName: String
    public let title: String?
    public let quartzFrame: CGRect
    public let layer: Int
    public let alpha: Double
    public let zIndex: Int

    public var displayTitle: String {
        if let title, !title.isEmpty {
            return title
        }
        return ownerName
    }

    public init(
        id: UInt32,
        ownerPID: Int32,
        ownerName: String,
        title: String? = nil,
        quartzFrame: CGRect,
        layer: Int = 0,
        alpha: Double = 1.0,
        zIndex: Int = 0
    ) {
        self.id = id
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.title = title
        self.quartzFrame = quartzFrame
        self.layer = layer
        self.alpha = alpha
        self.zIndex = zIndex
    }
}

public enum PerchKind: String, Codable, Sendable {
    case dockBottom = "dock-bottom"
    case dockTop = "dock-top"
    case windowEdge = "window-edge"
}

public struct Perch: Equatable, Identifiable, Sendable {
    public let id: String
    public let displayID: UInt32
    public let kind: PerchKind
    public let windowID: UInt32?
    public let title: String
    public let y: CGFloat
    public let x1: CGFloat
    public let x2: CGFloat
    public let windowOriginX: CGFloat?
    public let isMenuBarSafePocket: Bool

    public var width: CGFloat { max(0, x2 - x1) }
    public var centerX: CGFloat { (x1 + x2) * 0.5 }

    public init(
        displayID: UInt32,
        kind: PerchKind,
        windowID: UInt32?,
        title: String,
        y: CGFloat,
        x1: CGFloat,
        x2: CGFloat,
        windowOriginX: CGFloat? = nil,
        isMenuBarSafePocket: Bool = false
    ) {
        self.displayID = displayID
        self.kind = kind
        self.windowID = windowID
        self.title = title
        self.y = y
        self.x1 = x1
        self.x2 = x2
        self.windowOriginX = windowOriginX
        self.isMenuBarSafePocket = isMenuBarSafePocket
        let wid = windowID.map(String.init) ?? "none"
        self.id = "\(displayID):\(kind.rawValue):\(wid):\(Int(x1.rounded()))-\(Int(x2.rounded()))"
    }
}

public enum BlockedReason: String, Codable, Sendable {
    case occluded
    case narrow
    case menuBar
    case appMenu
    case notch
    case statusIcon
    case dockOverlap
    case offscreen
}

public struct BlockedSpan: Equatable, Sendable {
    public let displayID: UInt32
    public let y: CGFloat
    public let x1: CGFloat
    public let x2: CGFloat
    public let reason: BlockedReason

    public init(displayID: UInt32, y: CGFloat, x1: CGFloat, x2: CGFloat, reason: BlockedReason) {
        self.displayID = displayID
        self.y = y
        self.x1 = x1
        self.x2 = x2
        self.reason = reason
    }
}

public struct TrafficLightSpan: Equatable, Sendable {
    public let displayID: UInt32
    public let windowID: UInt32
    public let y: CGFloat
    public let x1: CGFloat
    public let x2: CGFloat

    public init(displayID: UInt32, windowID: UInt32, y: CGFloat, x1: CGFloat, x2: CGFloat) {
        self.displayID = displayID
        self.windowID = windowID
        self.y = y
        self.x1 = x1
        self.x2 = x2
    }
}

public struct PerchSnapshot: Equatable, Sendable {
    public let displays: [DisplayMetrics]
    public let dockState: DockState?
    public let dockPerches: [Perch]
    public let windowPerches: [Perch]
    public let blockedSpans: [BlockedSpan]
    public let trafficLights: [TrafficLightSpan]

    public var allPerches: [Perch] { dockPerches + windowPerches }

    public init(
        displays: [DisplayMetrics],
        dockState: DockState?,
        dockPerches: [Perch],
        windowPerches: [Perch],
        blockedSpans: [BlockedSpan],
        trafficLights: [TrafficLightSpan]
    ) {
        self.displays = displays
        self.dockState = dockState
        self.dockPerches = dockPerches
        self.windowPerches = windowPerches
        self.blockedSpans = blockedSpans
        self.trafficLights = trafficLights
    }
}

public struct SpeechBubbleState: Equatable, Sendable {
    public let text: String
    public var age: Double
    public let lifetime: Double

    public init(text: String, age: Double = 0, lifetime: Double = 1.65) {
        self.text = text
        self.age = age
        self.lifetime = lifetime
    }
}

public struct ParticleItem: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case dust
        case z
        case heart
        case sparkle
        case alert
    }

    public let id: UInt64
    public let kind: Kind
    public var x: CGFloat
    public var y: CGFloat
    public var vx: CGFloat
    public var vy: CGFloat
    public var size: CGFloat
    public var age: Double
    public var lifetime: Double
    public var glyph: String

    public init(
        id: UInt64,
        kind: Kind,
        x: CGFloat,
        y: CGFloat,
        vx: CGFloat,
        vy: CGFloat,
        size: CGFloat,
        age: Double = 0,
        lifetime: Double,
        glyph: String = ""
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.size = size
        self.age = age
        self.lifetime = lifetime
        self.glyph = glyph
    }
}

public struct FireflyState: Equatable, Sendable {
    public var isActive: Bool = false
    public var displayID: UInt32 = 0
    public var x: CGFloat = 0
    public var y: CGFloat = 0
    public var phase: Double = 0
    public var elapsed: Double = 0
    public var duration: Double = 4.6

    public init() {}
}

public struct JumpTrajectory: Equatable, Sendable {
    public let from: CGPoint
    public let to: CGPoint
    public let arcHeight: CGFloat
    public let duration: Double
    public let targetPerch: Perch

    public func point(at progress: Double) -> CGPoint {
        let t = max(0, min(1, progress))
        let x = from.x + (to.x - from.x) * t
        let linearY = from.y + (to.y - from.y) * t
        let y = linearY - arcHeight * 4.0 * t * (1.0 - t)
        return CGPoint(x: x, y: y)
    }

    public func tangentSlopeAngle(at progress: Double, facing: CGFloat) -> CGFloat {
        let t = max(0, min(1, progress))
        let dy = (to.y - from.y) - arcHeight * 4.0 * (1.0 - 2.0 * t)
        let dx = abs(to.x - from.x) + 80.0
        let raw = atan2(dy, dx) * 0.55 * facing
        return max(-0.38, min(0.38, raw))
    }

    public init(from: CGPoint, to: CGPoint, arcHeight: CGFloat, duration: Double, targetPerch: Perch) {
        self.from = from
        self.to = to
        self.arcHeight = arcHeight
        self.duration = duration
        self.targetPerch = targetPerch
    }
}

public struct CatSnapshot: Equatable, Sendable {
    public let displayID: UInt32
    public let position: CGPoint
    public let groundY: CGFloat
    public let facing: CGFloat
    public let state: CatActivityState
    public let posture: CatPosture
    public let stateTime: Double
    public let walkPhase: Double
    public let groomPhase: Double
    public let frameIndex: Int
    public let squashX: CGFloat
    public let squashY: CGFloat
    public let rotation: CGFloat
    public let isBlinking: Bool
    public let earTwitchAmount: CGFloat
    public let anchorKind: PerchKind?
    public let anchoredWindowID: UInt32?
    public let statusCaption: String
    public let tapCount: Int
    public let speechBubble: SpeechBubbleState?
    public let jumpTrajectory: JumpTrajectory?
    public let firefly: FireflyState
    public let particles: [ParticleItem]

    public init(
        displayID: UInt32,
        position: CGPoint,
        groundY: CGFloat? = nil,
        facing: CGFloat,
        state: CatActivityState,
        posture: CatPosture? = nil,
        stateTime: Double,
        walkPhase: Double,
        groomPhase: Double,
        frameIndex: Int,
        squashX: CGFloat,
        squashY: CGFloat,
        rotation: CGFloat,
        isBlinking: Bool,
        earTwitchAmount: CGFloat,
        anchorKind: PerchKind?,
        anchoredWindowID: UInt32?,
        statusCaption: String,
        tapCount: Int = 0,
        speechBubble: SpeechBubbleState? = nil,
        jumpTrajectory: JumpTrajectory?,
        firefly: FireflyState,
        particles: [ParticleItem]
    ) {
        self.displayID = displayID
        self.position = position
        self.groundY = groundY ?? position.y
        self.facing = facing
        self.state = state
        self.posture = posture ?? CatPostureGraph.posture(for: state)
        self.stateTime = stateTime
        self.walkPhase = walkPhase
        self.groomPhase = groomPhase
        self.frameIndex = frameIndex
        self.squashX = squashX
        self.squashY = squashY
        self.rotation = rotation
        self.isBlinking = isBlinking
        self.earTwitchAmount = earTwitchAmount
        self.anchorKind = anchorKind
        self.anchoredWindowID = anchoredWindowID
        self.statusCaption = statusCaption
        self.tapCount = tapCount
        self.speechBubble = speechBubble
        self.jumpTrajectory = jumpTrajectory
        self.firefly = firefly
        self.particles = particles
    }
}
