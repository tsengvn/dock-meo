import AppKit
import CoreGraphics
import Foundation
import ImageIO

public enum MochiClipKind: String, CaseIterable, Codable, Sendable {
    case sleepCurled
    case sleepLoaf
    case sleepBelly
    case sleepTap1EarTwitch
    case sleepTap2PawOverNose
    case wakeStretchToSit
    case wakeStartleUp
    case sit
    case sitLook
    case petted
    case sitToGroom
    case groom
    case groomToSit
    case sitToLieDown
    case sleepRoll
    case walk
    case run
    case jumpAnticipate
    case jumpLaunch
    case jumpApex
    case jumpDescent
    case jumpLand

    public var frameNames: [String] {
        switch self {
        case .sleepCurled: ["sleep_curled_0", "sleep_curled_1"]
        case .sleepLoaf: ["sleep_loaf_0", "sleep_curled_1"]
        case .sleepBelly: ["sleep_belly_0"]
        case .sleepTap1EarTwitch: ["sleep_tap1_ear_twitch"]
        case .sleepTap2PawOverNose: ["sleep_tap2_paw_over_nose"]
        case .wakeStretchToSit: ["wake_yawn_arch_stretch", "wake_push_up_to_sit"]
        case .wakeStartleUp: ["wake_push_up_to_sit"]
        case .sit: ["sit_idle_0", "sit_idle_0", "sit_idle_0", "sit_idle_0", "sit_blink_1", "sit_idle_0"]
        case .sitLook: ["sit_look_side"]
        case .petted: ["petted_happy_meow"]
        case .sitToGroom: ["sit_to_groom_raise"]
        case .groom: ["groom_lick_paw", "groom_wipe_cheek"]
        case .groomToSit: ["sit_to_groom_raise"]
        case .sitToLieDown: ["sit_to_lie_down"]
        case .sleepRoll: ["sleep_curled_0", "sleep_loaf_0"]
        case .walk: ["walk_0", "walk_1", "walk_2", "walk_3"]
        case .run: ["walk_0", "walk_1", "walk_2", "walk_3"]
        case .jumpAnticipate: ["crouch_anticipate"]
        case .jumpLaunch: ["jump_launch"]
        case .jumpApex: ["jump_apex_happy"]
        case .jumpDescent: ["jump_apex_happy"]
        case .jumpLand: ["jump_land_squish"]
        }
    }

    public var frameCount: Int {
        frameNames.count
    }

    public func frameName(at index: Int) -> String {
        let safe = max(0, index % max(1, frameNames.count))
        return frameNames[safe]
    }

    public static func clip(for state: CatActivityState) -> MochiClipKind {
        switch state {
        case .sleep(let pose):
            switch pose {
            case .curled: .sleepCurled
            case .loaf: .sleepLoaf
            case .belly: .sleepBelly
            }
        case .sleepTap1EarTwitch: .sleepTap1EarTwitch
        case .sleepTap2PawOverNose: .sleepTap2PawOverNose
        case .wakeStretchToSit: .wakeStretchToSit
        case .wakeStartleUp: .wakeStartleUp
        case .sit: .sit
        case .sitLook: .sitLook
        case .petted: .petted
        case .sitToGroom: .sitToGroom
        case .groom: .groom
        case .groomToSit: .groomToSit
        case .sitToLieDown: .sitToLieDown
        case .sleepRoll: .sleepRoll
        case .walk: .walk
        case .run: .run
        case .jump(let phase):
            switch phase {
            case .anticipate: .jumpAnticipate
            case .launch: .jumpLaunch
            case .apex: .jumpApex
            case .descent: .jumpDescent
            case .land: .jumpLand
            }
        case .startled: .wakeStartleUp
        case .tuckedOffscreen: .sleepCurled
        }
    }
}

public enum OverlayRenderPolicy {
    public static let drawsJumpTrajectory: Bool = false
    public static let drawsJumpTargetRing: Bool = false

    public static func shouldRenderJumpVisuals(showDebugOverlay: Bool) -> Bool {
        false
    }
}

public struct SpriteManifest: Codable, Sendable {
    public struct FrameRect: Codable, Sendable {
        public let col: Int
        public let row: Int
        public let x: Int
        public let y: Int
        public let w: Int
        public let h: Int
        public let inkHeightAboveBaselineRatio: Double?
    }

    public struct BreedEntry: Codable, Sendable {
        public let atlas: String
        public let inkHex: String
        public let width: Int
        public let height: Int
    }

    public let version: Int
    public let cellSize: Int
    public let columns: Int
    public let rows: Int
    public let baselineY: Int
    public let centerX: Int
    public let logicalCanvasSize: Double
    public let logicalBaselineY: Double
    public let logicalCenterX: Double
    public let frames: [String: FrameRect]
    public let breeds: [String: BreedEntry]
}

public struct MochiAtlasKey: Hashable, Sendable {
    public let breed: CatBreed
    public let frameName: String
}

public final class MochiSpriteAtlas: @unchecked Sendable {
    public static let shared = MochiSpriteAtlas()

    public static let defaultCanvasSize = CGSize(width: 128, height: 128)
    public static let defaultBaselineY: CGFloat = 118.0
    public static let defaultCenterX: CGFloat = 64.0
    public static let defaultCellPixels: Int = 256
    public static let defaultBaselinePixelY: Int = 236

    /// Nominal visual sprite height ratio inside the 128pt logical canvas for desktop scaling.
    public static let desktopDisplayScale: CGFloat = 0.50

    private let lock = NSLock()
    private var manifest: SpriteManifest?
    private var loadedBreed: CatBreed?
    private var activeFrames: [String: CGImage] = [:]
    private var activeInkRatios: [String: CGFloat] = [:]

    public init() {
        self.manifest = Self.loadManifest()
    }

    private static func loadManifest() -> SpriteManifest? {
        guard let url = SpriteResourceLocator.url(forResourceNamed: "sprites_manifest.json"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(SpriteManifest.self, from: data)
    }

    public func currentManifest() -> SpriteManifest? {
        lock.lock()
        defer { lock.unlock() }
        if manifest == nil {
            manifest = Self.loadManifest()
        }
        return manifest
    }

    public func image(breed: CatBreed, frameName: String) -> CGImage? {
        lock.lock()
        defer { lock.unlock() }

        if manifest == nil {
            manifest = Self.loadManifest()
        }

        if loadedBreed != breed {
            activeFrames.removeAll(keepingCapacity: false)
            activeInkRatios.removeAll(keepingCapacity: false)
            loadedBreed = breed
            loadBreedFramesLocked(breed: breed)
        }

        return activeFrames[frameName]
    }

    public func inkHeightAboveBaselineRatio(breed: CatBreed, frameName: String) -> CGFloat {
        lock.lock()
        defer { lock.unlock() }

        if manifest == nil {
            manifest = Self.loadManifest()
        }
        if loadedBreed != breed {
            activeFrames.removeAll(keepingCapacity: false)
            activeInkRatios.removeAll(keepingCapacity: false)
            loadedBreed = breed
            loadBreedFramesLocked(breed: breed)
        }
        if let measured = activeInkRatios[frameName] {
            return measured
        }
        if let fromManifest = manifest?.frames[frameName]?.inkHeightAboveBaselineRatio {
            return CGFloat(max(0.35, min(1.0, fromManifest)))
        }
        return 0.68
    }

    public func image(
        breed: CatBreed,
        size: CatSize,
        scale: CGFloat,
        clip: MochiClipKind,
        frameIndex: Int
    ) -> CGImage? {
        image(breed: breed, frameName: clip.frameName(at: frameIndex))
    }

    private func loadBreedFramesLocked(breed: CatBreed) {
        guard let manifest else { return }
        let filename = manifest.breeds[breed.rawValue]?.atlas ?? "\(breed.rawValue)_atlas.png"
        guard let url = SpriteResourceLocator.url(forResourceNamed: filename),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let rawAtlas = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return
        }

        let cs = ParticleVFXRenderer.makeColorSpace()
        for (name, rect) in manifest.frames {
            let cropRect = CGRect(x: rect.x, y: rect.y, width: rect.w, height: rect.h)
            guard let cropped = rawAtlas.cropping(to: cropRect) else { continue }
            guard let ctx = CGContext(
                data: nil,
                width: rect.w,
                height: rect.h,
                bitsPerComponent: 8,
                bytesPerRow: rect.w * 4,
                space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                activeFrames[name] = cropped
                continue
            }
            ctx.clear(CGRect(x: 0, y: 0, width: rect.w, height: rect.h))
            ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: rect.w, height: rect.h))
            if let normalized = ctx.makeImage() {
                activeFrames[name] = normalized
                activeInkRatios[name] = Self.measureInkHeightAboveBaselineRatio(
                    in: normalized,
                    baselinePixelY: manifest.baselineY,
                    cellHeight: rect.h
                )
            }
        }
    }

    private static func measureInkHeightAboveBaselineRatio(
        in image: CGImage,
        baselinePixelY: Int,
        cellHeight: Int
    ) -> CGFloat {
        guard cellHeight > 0,
              let provider = image.dataProvider,
              let data = provider.data,
              let ptr = CFDataGetBytePtr(data) else {
            return 0.68
        }
        let width = image.width
        let height = min(image.height, max(1, baselinePixelY))
        let bpr = image.bytesPerRow
        var minY = height
        outer: for y in 0..<height {
            let rowOff = y * bpr
            for x in 0..<width {
                if ptr[rowOff + x * 4 + 3] > 20 {
                    minY = y
                    break outer
                }
            }
        }
        let raw = CGFloat(baselinePixelY - minY + 2) / CGFloat(cellHeight)
        return max(0.35, min(1.0, raw))
    }

    public func cachedEntryCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return activeFrames.count
    }

    public func activeBreed() -> CatBreed? {
        lock.lock()
        defer { lock.unlock() }
        return loadedBreed
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        activeFrames.removeAll()
        activeInkRatios.removeAll()
        loadedBreed = nil
    }

    public static func topBezelClampedScale(
        breed: CatBreed,
        size: CatSize,
        clip: MochiClipKind,
        frameIndex: Int,
        availableHeadroom: CGFloat
    ) -> CGFloat {
        let baseHeight = logicalSpriteSize(for: size).height
        let frameName = clip.frameName(at: frameIndex)
        let inkRatio = MochiSpriteAtlas.shared.inkHeightAboveBaselineRatio(breed: breed, frameName: frameName)
        let requiredHeadroomPt = baseHeight * inkRatio
        return min(1.0, max(0.35, availableHeadroom / max(1.0, requiredHeadroomPt)))
    }

    public static func logicalSpriteSize(for size: CatSize) -> CGSize {
        let m = MochiSpriteAtlas.shared.currentManifest()
        let base = CGFloat(m?.logicalCanvasSize ?? Double(defaultCanvasSize.width)) * desktopDisplayScale
        return CGSize(width: base * size.scale, height: base * size.scale)
    }

    public static func logicalBaselineFromBottom(for size: CatSize) -> CGFloat {
        let m = MochiSpriteAtlas.shared.currentManifest()
        let canvasH = CGFloat(m?.logicalCanvasSize ?? Double(defaultCanvasSize.height))
        let baseY = CGFloat(m?.logicalBaselineY ?? Double(defaultBaselineY))
        return (canvasH - baseY) * desktopDisplayScale * size.scale
    }

    public static func baselinePixelY() -> Int {
        MochiSpriteAtlas.shared.currentManifest()?.baselineY ?? defaultBaselinePixelY
    }

    public static func allFrameNames() -> [String] {
        guard let m = MochiSpriteAtlas.shared.currentManifest() else { return [] }
        return m.frames.keys.sorted()
    }

    public static func drawSprite(
        in ctx: CGContext,
        breed: CatBreed,
        clip: MochiClipKind,
        frameIndex: Int,
        origin: CGPoint,
        logicalWidth: CGFloat,
        facing: CGFloat = 1.0
    ) {
        guard let cg = MochiSpriteAtlas.shared.image(breed: breed, frameName: clip.frameName(at: frameIndex)) else {
            return
        }
        let m = MochiSpriteAtlas.shared.currentManifest()
        let canvasPx = CGFloat(m?.cellSize ?? defaultCellPixels)
        let basePx = CGFloat(m?.baselineY ?? defaultBaselinePixelY)
        let height = logicalWidth
        let baselineOffset = (canvasPx - basePx) / canvasPx * height

        ctx.saveGState()
        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: facing, y: 1.0)
        // Flip Y inside top-down Quartz contexts so CGImage draws right-side up.
        ctx.translateBy(x: 0, y: -(height - baselineOffset))
        ctx.scaleBy(x: 1.0, y: -1.0)
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: -logicalWidth * 0.5, y: -height, width: logicalWidth, height: height))
        ctx.restoreGState()
    }

    /// Crisp monochrome baby-mochi cat silhouette template icon for macOS Menu Bar.
    public static func makeMenuBarTemplateImage(pointSize: CGFloat = 18) -> NSImage {
        let img = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let s = rect.width
            ctx.setFillColor(NSColor.black.cgColor)

            // Round baby-mochi head
            let head = CGMutablePath()
            head.addEllipse(in: CGRect(x: s * 0.14, y: s * 0.28, width: s * 0.72, height: s * 0.58))

            // Left ear
            let earL = CGMutablePath()
            earL.move(to: CGPoint(x: s * 0.20, y: s * 0.44))
            earL.addLine(to: CGPoint(x: s * 0.22, y: s * 0.14))
            earL.addLine(to: CGPoint(x: s * 0.44, y: s * 0.32))
            earL.closeSubpath()

            // Right ear
            let earR = CGMutablePath()
            earR.move(to: CGPoint(x: s * 0.80, y: s * 0.44))
            earR.addLine(to: CGPoint(x: s * 0.78, y: s * 0.14))
            earR.addLine(to: CGPoint(x: s * 0.56, y: s * 0.32))
            earR.closeSubpath()

            ctx.addPath(earL)
            ctx.addPath(earR)
            ctx.addPath(head)
            ctx.fillPath()

            // Cut out two cute eyes and tiny smiling mouth
            ctx.setBlendMode(.clear)
            ctx.fillEllipse(in: CGRect(x: s * 0.31, y: s * 0.52, width: s * 0.12, height: s * 0.13))
            ctx.fillEllipse(in: CGRect(x: s * 0.57, y: s * 0.52, width: s * 0.12, height: s * 0.13))

            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineWidth(max(1.0, s * 0.055))
            ctx.setLineCap(.round)
            let smile = CGMutablePath()
            smile.move(to: CGPoint(x: s * 0.43, y: s * 0.69))
            smile.addQuadCurve(to: CGPoint(x: s * 0.50, y: s * 0.68), control: CGPoint(x: s * 0.465, y: s * 0.74))
            smile.addQuadCurve(to: CGPoint(x: s * 0.57, y: s * 0.69), control: CGPoint(x: s * 0.535, y: s * 0.74))
            ctx.addPath(smile)
            ctx.strokePath()
            return true
        }
        img.isTemplate = true
        return img
    }
}
