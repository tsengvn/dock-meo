import AppKit
import CoreGraphics
import Foundation

public enum MochiClipKind: String, CaseIterable, Hashable, Sendable {
    case sleepCurled = "sleep_curled"
    case sleepLoaf = "sleep_loaf"
    case sleepBelly = "sleep_belly"
    case walk
    case run
    case sit
    case groom
    case jumpAnticipate = "jump_anticipate"
    case jumpLaunch = "jump_launch"
    case jumpApex = "jump_apex"
    case jumpDescent = "jump_descent"
    case jumpLand = "jump_land"
    case petted
    case startled

    public var frameCount: Int {
        switch self {
        case .sleepCurled, .sleepLoaf, .sleepBelly, .walk, .run, .groom: 8
        case .sit: 6
        case .petted: 4
        case .jumpAnticipate, .jumpLaunch, .jumpApex, .jumpDescent, .jumpLand, .startled: 1
        }
    }

    public static func clip(for state: CatActivityState) -> MochiClipKind {
        switch state {
        case .sleep(let pose):
            switch pose {
            case .curled: .sleepCurled
            case .loaf: .sleepLoaf
            case .belly: .sleepBelly
            }
        case .walk: .walk
        case .run: .run
        case .sit: .sit
        case .groom: .groom
        case .jump(let phase):
            switch phase {
            case .anticipate: .jumpAnticipate
            case .launch: .jumpLaunch
            case .apex: .jumpApex
            case .descent: .jumpDescent
            case .land: .jumpLand
            }
        case .petted: .petted
        case .startled: .startled
        case .tuckedOffscreen: .sleepCurled
        }
    }
}

public enum MochiCatIllustrator {
    public static let canvasSize = CGSize(width: 88, height: 68)
    public static let baselineY: CGFloat = 60
    public static let centerX: CGFloat = 44

    public static func renderSprite(
        breed: CatBreed,
        clip: MochiClipKind,
        frameIndex: Int,
        scale: CGFloat = 2.0,
        sizeScale: CGFloat = 1.0,
        includeBakedFX: Bool = false
    ) -> CGImage? {
        let clampedScale = max(1.0, min(3.0, scale))
        let pixelW = Int((canvasSize.width * sizeScale * clampedScale).rounded())
        let pixelH = Int((canvasSize.height * sizeScale * clampedScale).rounded())
        let baselinePixelY = Int((baselineY * sizeScale * clampedScale).rounded())
        guard pixelW > 0, pixelH > 0 else { return nil }

        let colorSpace = MochiVectorGouacheBrush.makeColorSpace()
        guard let ctx = CGContext(
            data: nil,
            width: pixelW,
            height: pixelH,
            bitsPerComponent: 8,
            bytesPerRow: pixelW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.clear(CGRect(x: 0, y: 0, width: pixelW, height: pixelH))
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Flip to top-down logical coordinates (origin top-left, +Y down, y == baselineY is exact floor).
        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(pixelH))
        ctx.scaleBy(x: clampedScale * sizeScale, y: -(clampedScale * sizeScale))

        // Hard clip strictly above baselineY so zero non-zero-alpha pixels ever leak below baselineY.
        ctx.clip(to: CGRect(x: 0, y: 0, width: canvasSize.width, height: baselineY))

        draw(
            in: ctx,
            breed: breed,
            clip: clip,
            frameIndex: frameIndex,
            origin: CGPoint(x: centerX, y: baselineY),
            includeBakedFX: includeBakedFX
        )
        ctx.restoreGState()

        MochiVectorGouacheBrush.zeroPixelsBelowBaseline(in: ctx, baselineTopDownY: baselinePixelY)
        return ctx.makeImage()
    }

    public static func draw(
        in ctx: CGContext,
        breed: CatBreed,
        clip: MochiClipKind,
        frameIndex: Int,
        origin: CGPoint,
        includeBakedFX: Bool = false
    ) {
        let pal = MochiPalette.palette(for: breed)
        let f = max(0, frameIndex % max(1, clip.frameCount))
        let phase = Double(f) / Double(max(1, clip.frameCount)) * .pi * 2.0

        ctx.saveGState()
        ctx.translateBy(x: origin.x, y: origin.y)

        switch clip {
        case .sleepCurled:
            drawSleepCurled(in: ctx, pal: pal, phase: phase, includeBakedFX: includeBakedFX)
        case .sleepLoaf:
            drawSleepLoaf(in: ctx, pal: pal, phase: phase, frameIndex: f, includeBakedFX: includeBakedFX)
        case .sleepBelly:
            drawSleepBelly(in: ctx, pal: pal, phase: phase, frameIndex: f, includeBakedFX: includeBakedFX)
        case .walk:
            drawWalkOrRun(in: ctx, pal: pal, phase: phase, isRun: false, isBlink: f == 6)
        case .run:
            drawWalkOrRun(in: ctx, pal: pal, phase: phase, isRun: true, isBlink: false)
        case .sit:
            drawSit(in: ctx, pal: pal, phase: phase, isBlink: f == 4)
        case .groom:
            drawGroom(in: ctx, pal: pal, frameIndex: f, includeBakedFX: includeBakedFX)
        case .jumpAnticipate:
            drawJumpAnticipate(in: ctx, pal: pal)
        case .jumpLaunch:
            drawJumpLaunch(in: ctx, pal: pal)
        case .jumpApex:
            drawJumpApex(in: ctx, pal: pal)
        case .jumpDescent:
            drawJumpDescent(in: ctx, pal: pal)
        case .jumpLand:
            drawJumpLand(in: ctx, pal: pal, includeBakedFX: includeBakedFX)
        case .petted:
            drawPetted(in: ctx, pal: pal, phase: phase, includeBakedFX: includeBakedFX)
        case .startled:
            drawStartled(in: ctx, pal: pal, includeBakedFX: includeBakedFX)
        }

        ctx.restoreGState()
    }

    // MARK: - Ears & Head Helpers

    private static func drawEar(
        in ctx: CGContext,
        pal: MochiPalette,
        center: CGPoint,
        rotation: CGFloat,
        fill: MochiRGBA,
        showInner: Bool = true,
        scale: CGFloat = 1.0
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: rotation)
        ctx.scaleBy(x: scale, y: scale)

        let path = CGMutablePath()
        if pal.hasFoldedEars {
            path.move(to: CGPoint(x: -5.2, y: 1.5))
            path.addCurve(
                to: CGPoint(x: 4.8, y: -3.2),
                control1: CGPoint(x: -5.5, y: -4.8),
                control2: CGPoint(x: 0.4, y: -5.6)
            )
            path.addCurve(
                to: CGPoint(x: 3.0, y: 4.2),
                control1: CGPoint(x: 6.8, y: -1.4),
                control2: CGPoint(x: 6.4, y: 3.0)
            )
            path.addQuadCurve(to: CGPoint(x: -5.2, y: 1.5), control: CGPoint(x: -1.0, y: 4.5))
            path.closeSubpath()
        } else {
            path.move(to: CGPoint(x: -5.4, y: 3.5))
            path.addCurve(
                to: CGPoint(x: -0.2, y: -7.2),
                control1: CGPoint(x: -4.8, y: -1.5),
                control2: CGPoint(x: -2.4, y: -7.3)
            )
            path.addCurve(
                to: CGPoint(x: 5.5, y: 3.4),
                control1: CGPoint(x: 2.0, y: -7.2),
                control2: CGPoint(x: 4.8, y: -1.4)
            )
            path.closeSubpath()
        }

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: path, base: fill, pal: pal, topRimAlpha: 0.42, shadeAlpha: 0.16)
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: path, color: pal.ink, width: 1.25)

        if showInner && !pal.hasFoldedEars {
            let inner = CGMutablePath()
            inner.move(to: CGPoint(x: -2.6, y: 2.1))
            inner.addQuadCurve(to: CGPoint(x: -0.1, y: -3.6), control: CGPoint(x: -1.8, y: -1.8))
            inner.addQuadCurve(to: CGPoint(x: 2.5, y: 2.1), control: CGPoint(x: 1.8, y: -1.8))
            inner.closeSubpath()
            ctx.saveGState()
            ctx.setFillColor(pal.earInner.cgColor)
            ctx.addPath(inner)
            ctx.fillPath()
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private static func makeMochiHeadPath(rx: CGFloat = 12.6, topH: CGFloat = 10.6, jowlH: CGFloat = 10.8) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -topH))
        p.addCurve(
            to: CGPoint(x: rx, y: 2.1),
            control1: CGPoint(x: rx * 0.68, y: -topH),
            control2: CGPoint(x: rx * 0.96, y: -3.8)
        )
        p.addCurve(
            to: CGPoint(x: 0, y: jowlH),
            control1: CGPoint(x: rx * 1.05, y: jowlH * 0.78),
            control2: CGPoint(x: rx * 0.62, y: jowlH)
        )
        p.addCurve(
            to: CGPoint(x: -rx, y: 2.1),
            control1: CGPoint(x: -rx * 0.62, y: jowlH),
            control2: CGPoint(x: -rx * 1.05, y: jowlH * 0.78)
        )
        p.addCurve(
            to: CGPoint(x: 0, y: -topH),
            control1: CGPoint(x: -rx * 0.96, y: -3.8),
            control2: CGPoint(x: -rx * 0.68, y: -topH)
        )
        p.closeSubpath()
        return p
    }

    private static func drawHeadMarkings(in ctx: CGContext, pal: MochiPalette, rx: CGFloat = 12.6, topH: CGFloat = 10.6) {
        if pal.isCalico {
            ctx.saveGState()
            ctx.setFillColor(pal.patchB.cgColor)
            let leftPatch = CGMutablePath()
            leftPatch.move(to: CGPoint(x: -rx - 1, y: -topH))
            leftPatch.addLine(to: CGPoint(x: -1.5, y: -topH - 1))
            leftPatch.addCurve(
                to: CGPoint(x: -12.6, y: -0.5),
                control1: CGPoint(x: -3.2, y: -3.6),
                control2: CGPoint(x: -8.6, y: -0.2)
            )
            leftPatch.closeSubpath()
            ctx.addPath(leftPatch)
            ctx.fillPath()

            ctx.setFillColor(pal.patchA.cgColor)
            let rightPatch = CGMutablePath()
            rightPatch.move(to: CGPoint(x: 0.4, y: -topH - 1))
            rightPatch.addLine(to: CGPoint(x: rx + 1, y: -topH))
            rightPatch.addLine(to: CGPoint(x: rx + 1, y: 1.5))
            rightPatch.addCurve(
                to: CGPoint(x: 0.4, y: -topH - 1),
                control1: CGPoint(x: 7.4, y: 0.6),
                control2: CGPoint(x: 3.4, y: -3.8)
            )
            rightPatch.closeSubpath()
            ctx.addPath(rightPatch)
            ctx.fillPath()
            ctx.restoreGState()
        } else if pal.hasStripes {
            ctx.saveGState()
            ctx.setStrokeColor(pal.patchA.cgColor)
            ctx.setLineCap(.round)
            ctx.setLineWidth(1.9)
            for (sx, sy) in [(-3.0, -5.6), (0.0, -4.6), (3.0, -5.6)] {
                ctx.move(to: CGPoint(x: sx, y: -topH - 0.5))
                ctx.addLine(to: CGPoint(x: sx * 0.92, y: sy))
            }
            ctx.strokePath()
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: -rx, y: 0.4))
            ctx.addLine(to: CGPoint(x: -rx + 3.4, y: 1.2))
            ctx.move(to: CGPoint(x: rx, y: 0.4))
            ctx.addLine(to: CGPoint(x: rx - 3.4, y: 1.2))
            ctx.strokePath()
            ctx.restoreGState()
        } else if pal.isTuxedo {
            ctx.saveGState()
            ctx.setFillColor(pal.belly.cgColor)
            let mask = CGMutablePath()
            mask.move(to: CGPoint(x: 0.2, y: -1.6))
            mask.addCurve(
                to: CGPoint(x: rx * 0.9, y: 6.2),
                control1: CGPoint(x: 4.5, y: -2.0),
                control2: CGPoint(x: rx * 0.95, y: 1.2)
            )
            mask.addCurve(
                to: CGPoint(x: -rx * 0.9, y: 6.2),
                control1: CGPoint(x: rx * 0.72, y: 11.4),
                control2: CGPoint(x: -rx * 0.72, y: 11.4)
            )
            mask.addCurve(
                to: CGPoint(x: 0.2, y: -1.6),
                control1: CGPoint(x: -rx * 0.95, y: 1.2),
                control2: CGPoint(x: -4.2, y: -2.0)
            )
            mask.closeSubpath()
            ctx.addPath(mask)
            ctx.fillPath()
            ctx.restoreGState()
        } else {
            ctx.saveGState()
            ctx.setFillColor(pal.patchA.withAlpha(0.5).cgColor)
            ctx.fillEllipse(in: CGRect(x: -8.5, y: -topH - 1, width: 17, height: 6.2))
            ctx.restoreGState()
        }
    }

    private enum EyeMood {
        case open
        case blink
        case closedPeaceful
        case happySquint
        case wideStartled
    }

    private static func drawMochiHead(
        in ctx: CGContext,
        pal: MochiPalette,
        center: CGPoint,
        rotation: CGFloat = 0,
        eyeMood: EyeMood = .open,
        openSmile: Bool = false,
        showTongue: Bool = false,
        earTwitch: CGFloat = 0,
        blushIntensity: CGFloat = 0.56,
        rx: CGFloat = 12.6,
        topH: CGFloat = 10.6,
        jowlH: CGFloat = 10.4,
        eyeBiasX: CGFloat = 0.6,
        scale: CGFloat = 1.0
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: rotation)
        ctx.scaleBy(x: scale, y: scale)

        let leftEarColor = pal.isCalico ? pal.patchB : pal.base
        let rightEarColor = pal.isCalico ? pal.patchA : pal.base
        drawEar(in: ctx, pal: pal, center: CGPoint(x: -7.2, y: -topH + 2.4), rotation: -0.30 - earTwitch, fill: leftEarColor)
        drawEar(in: ctx, pal: pal, center: CGPoint(x: 7.0, y: -topH + 2.4), rotation: 0.30 + earTwitch * 0.5, fill: rightEarColor)

        let headPath = makeMochiHeadPath(rx: rx, topH: topH, jowlH: jowlH)
        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: headPath, base: pal.base, pal: pal) {
            drawHeadMarkings(in: ctx, pal: pal, rx: rx, topH: topH)
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: headPath, color: pal.ink, width: 1.30)

        MochiVectorGouacheBrush.drawCheekBlush(
            in: ctx,
            center: CGPoint(x: -6.4 + eyeBiasX * 0.4, y: 3.4),
            rx: 3.4,
            ry: 1.9,
            color: pal.blush,
            intensity: blushIntensity
        )
        MochiVectorGouacheBrush.drawCheekBlush(
            in: ctx,
            center: CGPoint(x: 7.2 + eyeBiasX * 0.4, y: 3.4),
            rx: 3.4,
            ry: 1.9,
            color: pal.blush,
            intensity: blushIntensity
        )

        let leftEye = CGPoint(x: -4.1 + eyeBiasX, y: 0.6)
        let rightEye = CGPoint(x: 4.9 + eyeBiasX, y: 0.6)
        switch eyeMood {
        case .open:
            MochiVectorGouacheBrush.drawGlossyEye(in: ctx, center: leftEye, pal: pal)
            MochiVectorGouacheBrush.drawGlossyEye(in: ctx, center: rightEye, pal: pal)
        case .wideStartled:
            MochiVectorGouacheBrush.drawGlossyEye(in: ctx, center: leftEye, rx: 2.75, ry: 3.3, pal: pal)
            MochiVectorGouacheBrush.drawGlossyEye(in: ctx, center: rightEye, rx: 2.75, ry: 3.3, pal: pal)
        case .blink:
            MochiVectorGouacheBrush.drawBlinkLine(in: ctx, center: leftEye, pal: pal)
            MochiVectorGouacheBrush.drawBlinkLine(in: ctx, center: rightEye, pal: pal)
        case .closedPeaceful:
            MochiVectorGouacheBrush.drawClosedEyeArc(in: ctx, center: leftEye, pal: pal)
            MochiVectorGouacheBrush.drawClosedEyeArc(in: ctx, center: rightEye, pal: pal)
        case .happySquint:
            MochiVectorGouacheBrush.drawHappySquintEye(in: ctx, center: leftEye, pal: pal)
            MochiVectorGouacheBrush.drawHappySquintEye(in: ctx, center: rightEye, pal: pal)
        }

        MochiVectorGouacheBrush.drawNoseAndMouth(
            in: ctx,
            noseCenter: CGPoint(x: 0.4 + eyeBiasX, y: 2.7),
            pal: pal,
            openSmile: openSmile,
            showTongue: showTongue,
            startledO: eyeMood == .wideStartled
        )
        MochiVectorGouacheBrush.drawWhiskers(
            in: ctx,
            leftAnchor: CGPoint(x: -9.6, y: 2.4),
            rightAnchor: CGPoint(x: 10.2, y: 2.4),
            pal: pal
        )
        ctx.restoreGState()
    }

    private static func drawBandedTail(
        in ctx: CGContext,
        pal: MochiPalette,
        start: CGPoint,
        c1: CGPoint,
        c2: CGPoint,
        end: CGPoint,
        thickness: CGFloat = 7.4
    ) {
        let path = CGMutablePath()
        path.move(to: start)
        path.addCurve(to: end, control1: c1, control2: c2)

        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        ctx.setStrokeColor(pal.ink.cgColor)
        ctx.setLineWidth(thickness + 2.4)
        ctx.addPath(path)
        ctx.strokePath()

        if let innerClip = path.copy(strokingWithWidth: thickness + 0.1, lineCap: .round, lineJoin: .round, miterLimit: 2) as CGPath? {
            ctx.saveGState()
            ctx.addPath(innerClip)
            ctx.clip()

            ctx.setStrokeColor(pal.base.cgColor)
            ctx.setLineWidth(thickness + 1.0)
            ctx.addPath(path)
            ctx.strokePath()

            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: (start.x + end.x) * 0.5 - 6.5, y: (start.y + end.y) * 0.5 - 6.5, width: 13, height: 12))
                ctx.setFillColor(pal.tailTip.cgColor)
                ctx.fillEllipse(in: CGRect(x: end.x - 7.4, y: end.y - 7.4, width: 14.8, height: 14.8))
            } else if pal.hasStripes {
                ctx.setStrokeColor(pal.patchA.cgColor)
                ctx.setLineWidth(2.6)
                for frac in [CGFloat(0.28), 0.52, 0.78] {
                    let pt = cubicPoint(p0: start, c1: c1, c2: c2, p3: end, t: frac)
                    ctx.move(to: CGPoint(x: pt.x - 6, y: pt.y - 2.5))
                    ctx.addLine(to: CGPoint(x: pt.x + 6, y: pt.y + 2.5))
                }
                ctx.strokePath()
            } else {
                ctx.setFillColor(pal.tailTip.cgColor)
                ctx.fillEllipse(in: CGRect(x: end.x - 7.4, y: end.y - 7.4, width: 14.8, height: 14.8))
            }
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    private static func cubicPoint(p0: CGPoint, c1: CGPoint, c2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let mt = 1 - t
        let x = mt * mt * mt * p0.x + 3 * mt * mt * t * c1.x + 3 * mt * t * t * c2.x + t * t * t * p3.x
        let y = mt * mt * mt * p0.y + 3 * mt * mt * t * c1.y + 3 * mt * t * t * c2.y + t * t * t * p3.y
        return CGPoint(x: x, y: y)
    }

    private static func drawStubbyPaw(
        in ctx: CGContext,
        pal: MochiPalette,
        center: CGPoint,
        rx: CGFloat = 3.9,
        ry: CGFloat = 3.1,
        rotation: CGFloat = 0,
        fill: MochiRGBA? = nil,
        showToeClefts: Bool = true
    ) {
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: rotation)
        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: p, base: fill ?? (pal.isTuxedo ? pal.belly : pal.base), pal: pal, topRimAlpha: 0.35, shadeAlpha: 0.25)
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: p, color: pal.ink, width: 1.22)
        if showToeClefts {
            let clefts = CGMutablePath()
            clefts.move(to: CGPoint(x: -1.1, y: ry * 0.35))
            clefts.addLine(to: CGPoint(x: -1.1, y: ry * 0.92))
            clefts.move(to: CGPoint(x: 1.1, y: ry * 0.35))
            clefts.addLine(to: CGPoint(x: 1.1, y: ry * 0.92))
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: clefts, color: pal.ink, width: 0.78)
        }
        ctx.restoreGState()
    }

    private static func drawOrganicLeg(
        in ctx: CGContext,
        pal: MochiPalette,
        hip: CGPoint,
        foot: CGPoint,
        fill: MochiRGBA,
        width: CGFloat = 7.4,
        withShoulderOpen: Bool = true
    ) {
        let dirX = foot.x >= hip.x ? CGFloat(1) : CGFloat(-1)
        let leg = CGMutablePath()
        let hw = width * 0.5
        leg.move(to: CGPoint(x: hip.x - hw, y: hip.y))
        leg.addCurve(
            to: CGPoint(x: foot.x - hw * 0.85, y: foot.y - 2.2),
            control1: CGPoint(x: hip.x - hw * 0.9, y: (hip.y + foot.y) * 0.55),
            control2: CGPoint(x: foot.x - hw * 0.95, y: foot.y - 5.5)
        )
        leg.addCurve(
            to: CGPoint(x: foot.x + hw * 0.95 + dirX * 1.4, y: foot.y - 0.6),
            control1: CGPoint(x: foot.x - hw * 0.7, y: foot.y + 1.0),
            control2: CGPoint(x: foot.x + hw * 0.7, y: foot.y + 1.0)
        )
        leg.addCurve(
            to: CGPoint(x: hip.x + hw, y: hip.y),
            control1: CGPoint(x: foot.x + hw * 1.05, y: foot.y - 5.4),
            control2: CGPoint(x: hip.x + hw * 0.95, y: (hip.y + foot.y) * 0.52)
        )
        let closed = leg.mutableCopy()!
        closed.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: closed, base: fill, pal: pal, topRimAlpha: 0.25, shadeAlpha: 0.25)
        if withShoulderOpen {
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: leg, color: pal.ink, width: 1.25)
        } else {
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: closed, color: pal.ink, width: 1.22)
        }
        let cleft = CGMutablePath()
        cleft.move(to: CGPoint(x: foot.x + dirX * 0.9, y: foot.y - 1.6))
        cleft.addLine(to: CGPoint(x: foot.x + dirX * 0.9, y: foot.y - 0.1))
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: cleft, color: pal.ink, width: 0.72)
    }

    // MARK: - 1. Sleep 1: Curled Croissant

    private static func drawSleepCurled(in ctx: CGContext, pal: MochiPalette, phase: Double, includeBakedFX: Bool) {
        let breath = CGFloat(sin(phase))
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 23.5, height: 3.0, color: pal.shadowColor)

        ctx.saveGState()
        ctx.scaleBy(x: 1.0 + breath * 0.024, y: 1.0 - breath * 0.030)

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -18.5, y: -2.2))
        body.addCurve(
            to: CGPoint(x: 4.5, y: -24.5),
            control1: CGPoint(x: -22.5, y: -17.5),
            control2: CGPoint(x: -9.5, y: -25.5)
        )
        body.addCurve(
            to: CGPoint(x: 21.8, y: -6.8),
            control1: CGPoint(x: 16.5, y: -23.5),
            control2: CGPoint(x: 23.2, y: -14.8)
        )
        body.addCurve(
            to: CGPoint(x: -18.5, y: -2.2),
            control1: CGPoint(x: 20.4, y: 0.2),
            control2: CGPoint(x: -14.5, y: 0.8)
        )
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: 4.0, y: -25.5, width: 17.5, height: 14.5))
                ctx.setFillColor(pal.patchB.cgColor)
                ctx.fillEllipse(in: CGRect(x: -4.0, y: -23.0, width: 11.5, height: 9.2))
            } else if pal.hasStripes {
                ctx.setStrokeColor(pal.patchA.cgColor)
                ctx.setLineCap(.round)
                ctx.setLineWidth(2.6)
                for sx in [CGFloat(-2), 5, 12] {
                    ctx.move(to: CGPoint(x: sx, y: -24))
                    ctx.addQuadCurve(to: CGPoint(x: sx + 2, y: -12), control: CGPoint(x: sx - 2, y: -18))
                }
                ctx.strokePath()
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -17, y: -11, width: 16, height: 11))
            } else {
                ctx.setFillColor(pal.patchA.withAlpha(0.45).cgColor)
                ctx.fillEllipse(in: CGRect(x: 1.5, y: -24, width: 18, height: 12))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: -9.5, y: -10.8),
            rotation: -0.22 + breath * 0.015,
            eyeMood: .closedPeaceful,
            rx: 11.4,
            topH: 9.6,
            jowlH: 9.4,
            eyeBiasX: -0.4
        )

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: 18.2, y: -5.4),
            c1: CGPoint(x: 15.5, y: -1.8),
            c2: CGPoint(x: 2.0, y: -2.0),
            end: CGPoint(x: -3.2, y: -4.2),
            thickness: 7.0
        )

        if includeBakedFX {
            let drift = breath * 1.4
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: -22, y: -28 + drift), size: 6.2, alpha: 0.92)
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: -14, y: -38 + drift), size: 7.8, alpha: 0.95)
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: -5, y: -49 + drift), size: 9.6, alpha: 0.85)
        }
        ctx.restoreGState()
    }

    // MARK: - 2. Sleep 2: Toasted Bread Loaf

    private static func drawSleepLoaf(in ctx: CGContext, pal: MochiPalette, phase: Double, frameIndex: Int, includeBakedFX: Bool) {
        let breath = CGFloat(sin(phase))
        let earTwitch: CGFloat = (frameIndex == 5) ? 0.16 : 0.0
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 23.0, height: 3.0, color: pal.shadowColor)

        ctx.saveGState()
        ctx.scaleBy(x: 1.0 + breath * 0.024, y: 1.0 - breath * 0.028)

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: 17.5, y: -5.6),
            c1: CGPoint(x: 24.5, y: -6.0),
            c2: CGPoint(x: 24.0, y: -15.0),
            end: CGPoint(x: 17.0, y: -14.8),
            thickness: 6.4
        )

        let loaf = CGMutablePath()
        loaf.move(to: CGPoint(x: -17.5, y: -2.0))
        loaf.addCurve(
            to: CGPoint(x: 3.0, y: -22.5),
            control1: CGPoint(x: -18.5, y: -16.8),
            control2: CGPoint(x: -8.5, y: -23.0)
        )
        loaf.addCurve(
            to: CGPoint(x: 20.5, y: -3.2),
            control1: CGPoint(x: 15.0, y: -22.0),
            control2: CGPoint(x: 21.8, y: -13.0)
        )
        loaf.addCurve(
            to: CGPoint(x: -17.5, y: -2.0),
            control1: CGPoint(x: 18.8, y: 0.4),
            control2: CGPoint(x: -15.0, y: 0.6)
        )
        loaf.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: loaf, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: 6.5, y: -22, width: 13.5, height: 11.5))
                ctx.setFillColor(pal.patchB.cgColor)
                ctx.fillEllipse(in: CGRect(x: -1.5, y: -23.5, width: 10.5, height: 7.5))
            } else if pal.hasStripes {
                ctx.setStrokeColor(pal.patchA.cgColor)
                ctx.setLineCap(.round)
                ctx.setLineWidth(2.4)
                for sx in [CGFloat(2), 8, 14] {
                    ctx.move(to: CGPoint(x: sx, y: -22))
                    ctx.addLine(to: CGPoint(x: sx - 1, y: -13))
                }
                ctx.strokePath()
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -16, y: -8, width: 16, height: 8))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: loaf, color: pal.ink, width: 2.05)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: -6.5, y: -12.0 + breath * 0.5),
            rotation: -0.05,
            eyeMood: .closedPeaceful,
            earTwitch: earTwitch,
            rx: 12.2,
            topH: 9.8,
            jowlH: 9.2,
            eyeBiasX: -0.2
        )

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -11.5, y: -2.4), rx: 4.5, ry: 2.35, rotation: 0.04)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 1.5, y: -2.4), rx: 4.5, ry: 2.35, rotation: -0.04)

        if includeBakedFX {
            let drift = breath * 1.4
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: -24, y: -28 + drift), size: 6.2, alpha: 0.90)
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: -16, y: -38 + drift), size: 7.8, alpha: 0.95)
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: -7, y: -49 + drift), size: 9.4, alpha: 0.84)
        }
        ctx.restoreGState()
    }

    // MARK: - 3. Sleep 3: Belly-Up with Pink Toe Beans

    private static func drawSleepBelly(in ctx: CGContext, pal: MochiPalette, phase: Double, frameIndex: Int, includeBakedFX: Bool) {
        let breath = CGFloat(sin(phase))
        let twitch = frameIndex == 4 ? CGFloat(-1.6) : 0
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 25.5, height: 3.0, color: pal.shadowColor)

        ctx.saveGState()

        let tailWag = CGFloat(sin(phase)) * 1.8
        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -18.5, y: -5.8),
            c1: CGPoint(x: -27.5, y: -7.5 + tailWag),
            c2: CGPoint(x: -29.0, y: -19.0 + tailWag),
            end: CGPoint(x: -23.0, y: -20.8 + tailWag),
            thickness: 6.8
        )

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -18.5, y: -4.2))
        body.addCurve(
            to: CGPoint(x: -2.0, y: -21.0 - breath * 0.6),
            control1: CGPoint(x: -18.0, y: -17.5),
            control2: CGPoint(x: -10.0, y: -22.2)
        )
        body.addCurve(
            to: CGPoint(x: 18.8, y: -5.5),
            control1: CGPoint(x: 9.0, y: -20.0),
            control2: CGPoint(x: 19.5, y: -14.2)
        )
        body.addCurve(
            to: CGPoint(x: -18.5, y: -4.2),
            control1: CGPoint(x: 15.8, y: 0.8),
            control2: CGPoint(x: -14.2, y: 0.8)
        )
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            ctx.setFillColor(pal.belly.cgColor)
            ctx.fillEllipse(in: CGRect(x: -13.5, y: -21.0, width: 24.5, height: 15.5))
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -19.5, y: -11.5, width: 10.5, height: 9.5))
                ctx.setFillColor(pal.patchB.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14.5, y: -5.0, width: 9.0, height: 6.0))
            } else if pal.hasStripes {
                ctx.setStrokeColor(pal.patchA.cgColor)
                ctx.setLineWidth(2.2)
                ctx.move(to: CGPoint(x: -17, y: -9)); ctx.addLine(to: CGPoint(x: -11, y: -7))
                ctx.move(to: CGPoint(x: -16, y: -4)); ctx.addLine(to: CGPoint(x: -10, y: -3))
                ctx.strokePath()
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        let paws: [(CGPoint, CGFloat, Bool)] = [
            (CGPoint(x: -14.2, y: -18.2), -0.42, true),
            (CGPoint(x: -6.2, y: -21.4 + twitch), -0.15, true),
            (CGPoint(x: 2.6, y: -20.8), 0.18, true),
            (CGPoint(x: 8.6, y: -17.5), 0.36, true)
        ]
        for (pt, rot, hasBeans) in paws {
            ctx.saveGState()
            ctx.translateBy(x: pt.x, y: pt.y)
            ctx.rotate(by: rot)
            let p = CGMutablePath()
            p.addEllipse(in: CGRect(x: -3.4, y: -4.2, width: 6.8, height: 8.4))
            MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: p, base: pal.isTuxedo ? pal.belly : pal.base, pal: pal, topRimAlpha: 0.3, shadeAlpha: 0.15)
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: p, color: pal.ink, width: 1.22)
            if hasBeans {
                MochiVectorGouacheBrush.drawToeBeans(in: ctx, center: CGPoint(x: 0, y: 0.2), color: pal.toeBean, scale: 0.92)
            }
            ctx.restoreGState()
        }

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 13.5, y: -13.0),
            rotation: 0.28,
            eyeMood: .closedPeaceful,
            rx: 10.6,
            topH: 9.0,
            jowlH: 8.6,
            eyeBiasX: 0.0
        )

        if includeBakedFX {
            let drift = breath * 1.3
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: 24, y: -27 + drift), size: 6.2, alpha: 0.88)
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: 30, y: -37 + drift), size: 7.8, alpha: 0.94)
            MochiVectorGouacheBrush.drawLetterZ(in: ctx, origin: CGPoint(x: 36, y: -48 + drift), size: 9.2, alpha: 0.82)
        }
        ctx.restoreGState()
    }

    // MARK: - 4. Walk & Run (8-Frame Smooth 4-Paw Gait)

    private static func drawWalkOrRun(in ctx: CGContext, pal: MochiPalette, phase: Double, isRun: Bool, isBlink: Bool) {
        let s1 = CGFloat(sin(phase))
        let s2 = CGFloat(sin(phase + .pi))
        let bob = abs(s1) * (isRun ? -3.4 : -2.2) - (isRun ? 1.8 : 0.0)
        let tailSway = CGFloat(sin(phase * 0.5)) * 2.5

        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: isRun ? 17.5 : 19.0, height: 2.8, color: pal.shadowColor.withAlpha(isRun ? 0.18 : 0.28))

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -14.0, y: -14.0 + bob),
            c1: CGPoint(x: -24.5, y: -17.5 + bob + tailSway),
            c2: CGPoint(x: -25.0, y: -32.0 + bob + tailSway * 0.5),
            end: CGPoint(x: -16.5, y: -34.0 + bob),
            thickness: 7.2
        )

        let farRearFoot = CGPoint(x: -11.0 + s2 * (isRun ? 6.5 : 4.2), y: -0.5 - max(0, -s2) * (isRun ? 4.2 : 2.6))
        let farFrontFoot = CGPoint(x: 5.5 + s1 * (isRun ? 6.5 : 4.2), y: -0.5 - max(0, -s1) * (isRun ? 4.2 : 2.6))
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -9.5, y: -11.5 + bob), foot: farRearFoot, fill: pal.farLimbTint, width: 6.8, withShoulderOpen: false)
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: 4.5, y: -11.5 + bob), foot: farFrontFoot, fill: pal.farLimbTint, width: 6.8, withShoulderOpen: false)

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -16.5, y: -11.0 + bob))
        body.addCurve(
            to: CGPoint(x: -2.0, y: -22.5 + bob),
            control1: CGPoint(x: -16.8, y: -21.0 + bob),
            control2: CGPoint(x: -9.0, y: -23.0 + bob)
        )
        body.addCurve(
            to: CGPoint(x: 13.5, y: -16.5 + bob),
            control1: CGPoint(x: 6.0, y: -22.0 + bob),
            control2: CGPoint(x: 12.2, y: -20.5 + bob)
        )
        body.addCurve(
            to: CGPoint(x: 12.5, y: -6.8 + bob),
            control1: CGPoint(x: 15.2, y: -12.0 + bob),
            control2: CGPoint(x: 14.5, y: -8.2 + bob)
        )
        body.addCurve(
            to: CGPoint(x: -16.5, y: -11.0 + bob),
            control1: CGPoint(x: 5.5, y: -2.8 + bob),
            control2: CGPoint(x: -12.5, y: -3.2 + bob)
        )
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14.5, y: -23.0 + bob, width: 14.0, height: 11.5))
                ctx.setFillColor(pal.patchB.cgColor)
                ctx.fillEllipse(in: CGRect(x: -6.5, y: -23.5 + bob, width: 9.0, height: 7.5))
            } else if pal.hasStripes {
                ctx.setStrokeColor(pal.patchA.cgColor)
                ctx.setLineCap(.round)
                ctx.setLineWidth(2.4)
                for sx in [CGFloat(-10), -4, 2] {
                    ctx.move(to: CGPoint(x: sx, y: -22.5 + bob))
                    ctx.addLine(to: CGPoint(x: sx - 1.5, y: -13.0 + bob))
                }
                ctx.strokePath()
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -2.0, y: -13.0 + bob, width: 16.5, height: 11.0))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        let nearRearFoot = CGPoint(x: -9.0 + s1 * (isRun ? 7.2 : 4.5), y: -0.5 - max(0, s1) * (isRun ? 4.8 : 2.8))
        let nearFrontFoot = CGPoint(x: 7.0 + s2 * (isRun ? 7.2 : 4.5), y: -0.5 - max(0, s2) * (isRun ? 4.8 : 2.8))
        let legFill = pal.isTuxedo ? pal.belly : pal.base
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -8.5, y: -10.5 + bob), foot: nearRearFoot, fill: legFill, width: 7.4, withShoulderOpen: true)
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: 6.2, y: -10.5 + bob), foot: nearFrontFoot, fill: legFill, width: 7.4, withShoulderOpen: true)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 11.0, y: -24.0 + bob),
            rotation: isRun ? 0.08 : 0.03,
            eyeMood: isBlink ? .blink : .open,
            openSmile: isRun,
            rx: 12.2,
            topH: 10.2,
            jowlH: 9.8,
            eyeBiasX: 1.4
        )
    }

    // MARK: - 5. Sit (6-Frame Idle Tail Sweep)

    private static func drawSit(in ctx: CGContext, pal: MochiPalette, phase: Double, isBlink: Bool) {
        let sway = CGFloat(sin(phase)) * 3.0
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 16.5, height: 3.0, color: pal.shadowColor)

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -10.5, y: -6.5),
            c1: CGPoint(x: -22.5, y: -8.5 + sway * 0.4),
            c2: CGPoint(x: -23.0 + sway, y: -24.5),
            end: CGPoint(x: -15.5 + sway, y: -27.5),
            thickness: 7.0
        )

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -13.2, y: -4.2))
        body.addCurve(
            to: CGPoint(x: -6.5, y: -22.0),
            control1: CGPoint(x: -14.8, y: -14.0),
            control2: CGPoint(x: -11.8, y: -21.0)
        )
        body.addLine(to: CGPoint(x: 6.8, y: -22.0))
        body.addCurve(
            to: CGPoint(x: 13.0, y: -4.2),
            control1: CGPoint(x: 11.8, y: -20.5),
            control2: CGPoint(x: 14.5, y: -12.5)
        )
        body.addCurve(
            to: CGPoint(x: -13.2, y: -4.2),
            control1: CGPoint(x: 9.2, y: 0.2),
            control2: CGPoint(x: -9.2, y: 0.2)
        )
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14.5, y: -18.5, width: 11.5, height: 12.0))
                ctx.setFillColor(pal.patchB.cgColor)
                ctx.fillEllipse(in: CGRect(x: -12.0, y: -9.0, width: 8.5, height: 7.0))
            } else if pal.hasStripes {
                ctx.setStrokeColor(pal.patchA.cgColor)
                ctx.setLineCap(.round)
                ctx.setLineWidth(2.3)
                ctx.move(to: CGPoint(x: -13, y: -16)); ctx.addLine(to: CGPoint(x: -6, y: -14))
                ctx.move(to: CGPoint(x: -13, y: -10)); ctx.addLine(to: CGPoint(x: -7, y: -8))
                ctx.strokePath()
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -5.8, y: -21.0, width: 12.4, height: 17.5))
            } else {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -4.8, y: -18.5, width: 10.6, height: 14.5))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -4.4, y: -2.9), rx: 3.9, ry: 2.8)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 4.8, y: -2.9), rx: 3.9, ry: 2.8)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 0.2, y: -29.2),
            rotation: CGFloat(sin(phase)) * 0.04,
            eyeMood: isBlink ? .blink : .open,
            rx: 12.6,
            topH: 10.5,
            jowlH: 10.2,
            eyeBiasX: 0.2
        )
    }

    // MARK: - 6. Groom (8-Frame Lick Paw -> Cheek & Ear Rub + Sparkle)

    private static func drawGroom(in ctx: CGContext, pal: MochiPalette, frameIndex: Int, includeBakedFX: Bool) {
        let phase = Double(frameIndex) / 8.0 * .pi * 2.0
        let pawProgress: CGFloat = [0.0, 0.45, 0.85, 1.0, 0.9, 0.72, 0.96, 0.65][frameIndex % 8]
        let isLicking = (frameIndex == 1 || frameIndex == 2 || frameIndex == 3)
        let isRubbing = frameIndex >= 4

        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 16.5, height: 3.0, color: pal.shadowColor)

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -10.5, y: -6.5),
            c1: CGPoint(x: -22.5, y: -8.0),
            c2: CGPoint(x: -23.5, y: -22.0),
            end: CGPoint(x: -16.5, y: -25.0 + CGFloat(sin(phase)) * 2.0),
            thickness: 7.0
        )

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -13.2, y: -4.2))
        body.addCurve(to: CGPoint(x: -6.5, y: -22.0), control1: CGPoint(x: -14.8, y: -14.0), control2: CGPoint(x: -11.8, y: -21.0))
        body.addLine(to: CGPoint(x: 6.8, y: -22.0))
        body.addCurve(to: CGPoint(x: 13.0, y: -4.2), control1: CGPoint(x: 11.8, y: -20.5), control2: CGPoint(x: 14.5, y: -12.5))
        body.addCurve(to: CGPoint(x: -13.2, y: -4.2), control1: CGPoint(x: 9.2, y: 0.2), control2: CGPoint(x: -9.2, y: 0.2))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14.5, y: -18.5, width: 11.5, height: 12.0))
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -5.8, y: -21.0, width: 12.4, height: 17.5))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -4.5, y: -2.9), rx: 3.9, ry: 2.8)

        let headRot: CGFloat = isRubbing ? -0.14 : (isLicking ? 0.08 : 0.02)
        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 0.2, y: -29.0 + (isLicking ? 1.2 : 0)),
            rotation: headRot,
            eyeMood: isRubbing ? .closedPeaceful : .open,
            openSmile: isRubbing && frameIndex >= 5,
            showTongue: isLicking,
            blushIntensity: isRubbing ? 0.72 : 0.58,
            rx: 12.6,
            topH: 10.5,
            jowlH: 10.2,
            eyeBiasX: 0.3
        )

        let pawCenter: CGPoint
        if isRubbing {
            pawCenter = CGPoint(x: 9.2 + (frameIndex == 6 ? 0.6 : 0), y: -26.5 - (frameIndex == 6 ? 2.6 : 0.8))
        } else if isLicking {
            pawCenter = CGPoint(x: 5.5 + pawProgress * 1.4, y: -21.0 - pawProgress * 2.5)
        } else {
            pawCenter = CGPoint(x: 5.0, y: -4.2)
        }

        if frameIndex == 0 {
            drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 4.8, y: -2.9), rx: 3.9, ry: 2.8)
        } else {
            drawRaisedGroomArm(
                in: ctx,
                pal: pal,
                shoulder: CGPoint(x: 8.6, y: -11.5),
                pawCenter: pawCenter,
                showBeans: isLicking || isRubbing
            )
        }

        if includeBakedFX && frameIndex >= 5 {
            let sr: CGFloat = frameIndex == 6 ? 4.8 : 3.4
            MochiVectorGouacheBrush.drawSparkle(in: ctx, center: CGPoint(x: 17.5, y: -39.5), radius: sr)
        }
    }

    private static func drawRaisedGroomArm(
        in ctx: CGContext,
        pal: MochiPalette,
        shoulder: CGPoint,
        pawCenter: CGPoint,
        showBeans: Bool
    ) {
        let fill = pal.isTuxedo ? pal.belly : pal.base
        let arm = CGMutablePath()
        arm.move(to: CGPoint(x: shoulder.x - 1.5, y: shoulder.y - 3.0))
        arm.addCurve(
            to: CGPoint(x: pawCenter.x - 3.2, y: pawCenter.y + 0.6),
            control1: CGPoint(x: shoulder.x - 2.6, y: shoulder.y - 6.8),
            control2: CGPoint(x: pawCenter.x - 4.0, y: pawCenter.y + 5.2)
        )
        arm.addCurve(
            to: CGPoint(x: pawCenter.x + 3.4, y: pawCenter.y - 0.8),
            control1: CGPoint(x: pawCenter.x - 2.8, y: pawCenter.y - 3.4),
            control2: CGPoint(x: pawCenter.x + 2.4, y: pawCenter.y - 4.2)
        )
        arm.addCurve(
            to: CGPoint(x: shoulder.x + 2.6, y: shoulder.y + 0.2),
            control1: CGPoint(x: pawCenter.x + 4.8, y: pawCenter.y + 4.4),
            control2: CGPoint(x: shoulder.x + 4.6, y: shoulder.y - 3.2)
        )

        let closed = arm.mutableCopy()!
        closed.closeSubpath()
        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: closed, base: fill, pal: pal, topRimAlpha: 0.35, shadeAlpha: 0.16)
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: arm, color: pal.ink, width: 1.25)

        if showBeans {
            MochiVectorGouacheBrush.drawToeBeans(in: ctx, center: CGPoint(x: pawCenter.x - 0.4, y: pawCenter.y - 0.2), color: pal.toeBean, scale: 0.82)
        }
    }

    // MARK: - 7. Jump Arc (5 Distinct Phases)

    private static func drawJumpAnticipate(in ctx: CGContext, pal: MochiPalette) {
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 21.0, height: 2.8, color: pal.shadowColor)

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -14.5, y: -11.5),
            c1: CGPoint(x: -23.0, y: -14.5),
            c2: CGPoint(x: -24.0, y: -26.5),
            end: CGPoint(x: -18.0, y: -28.5),
            thickness: 6.8
        )

        // Subtle wiggle arcs near tail tip
        let wiggle = CGMutablePath()
        wiggle.move(to: CGPoint(x: -26.5, y: -29.0))
        wiggle.addQuadCurve(to: CGPoint(x: -27.5, y: -21.0), control: CGPoint(x: -29.0, y: -25.0))
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: wiggle, color: pal.ink.withAlpha(0.35), width: 1.1)

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -17.5, y: -3.8))
        body.addCurve(to: CGPoint(x: -3.0, y: -16.8), control1: CGPoint(x: -18.5, y: -13.5), control2: CGPoint(x: -11.5, y: -17.5))
        body.addCurve(to: CGPoint(x: 14.5, y: -6.5), control1: CGPoint(x: 6.0, y: -16.0), control2: CGPoint(x: 12.8, y: -12.0))
        body.addCurve(to: CGPoint(x: -17.5, y: -3.8), control1: CGPoint(x: 14.0, y: 0.4), control2: CGPoint(x: -14.0, y: 0.4))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -15, y: -17, width: 12, height: 10))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -11.5, y: -2.4), rx: 4.0, ry: 2.4)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 10.5, y: -2.2), rx: 4.4, ry: 2.2)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 9.5, y: -16.5),
            rotation: 0.08,
            eyeMood: .open,
            rx: 11.8,
            topH: 9.6,
            jowlH: 9.2,
            eyeBiasX: 1.4
        )
    }

    private static func drawJumpLaunch(in ctx: CGContext, pal: MochiPalette) {
        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -14.5, y: -17.0),
            c1: CGPoint(x: -24.0, y: -14.0),
            c2: CGPoint(x: -29.0, y: -19.0),
            end: CGPoint(x: -26.0, y: -27.5),
            thickness: 6.8
        )
        let legFill = pal.isTuxedo ? pal.belly : pal.base
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -11.0, y: -13.0), foot: CGPoint(x: -16.5, y: -1.5), fill: legFill, width: 6.8, withShoulderOpen: false)
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -6.5, y: -13.0), foot: CGPoint(x: -9.5, y: -2.0), fill: pal.farLimbTint, width: 6.4, withShoulderOpen: false)

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -16.0, y: -13.5))
        body.addCurve(to: CGPoint(x: -3.5, y: -27.5), control1: CGPoint(x: -16.5, y: -23.0), control2: CGPoint(x: -10.0, y: -27.5))
        body.addCurve(to: CGPoint(x: 13.0, y: -23.5), control1: CGPoint(x: 4.5, y: -27.5), control2: CGPoint(x: 11.0, y: -26.8))
        body.addCurve(to: CGPoint(x: 10.5, y: -13.5), control1: CGPoint(x: 14.5, y: -19.0), control2: CGPoint(x: 13.5, y: -15.5))
        body.addCurve(to: CGPoint(x: -16.0, y: -13.5), control1: CGPoint(x: 3.5, y: -8.5), control2: CGPoint(x: -11.0, y: -9.5))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14, y: -28, width: 13, height: 10))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 16.5, y: -21.0), rx: 4.2, ry: 3.0, rotation: -0.42)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 13.5, y: -15.8), rx: 3.8, ry: 2.8, rotation: -0.22)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 10.5, y: -31.5),
            rotation: -0.14,
            eyeMood: .open,
            openSmile: true,
            rx: 11.8,
            topH: 9.8,
            jowlH: 9.4,
            eyeBiasX: 1.5
        )
    }

    private static func drawJumpApex(in ctx: CGContext, pal: MochiPalette) {
        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -16.5, y: -23.5),
            c1: CGPoint(x: -25.5, y: -24.0),
            c2: CGPoint(x: -28.0, y: -34.0),
            end: CGPoint(x: -22.5, y: -38.5),
            thickness: 6.8
        )
        let legFill = pal.isTuxedo ? pal.belly : pal.base
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -13.0, y: -18.5), foot: CGPoint(x: -20.0, y: -11.5), fill: legFill, width: 6.6, withShoulderOpen: false)
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -8.5, y: -18.5), foot: CGPoint(x: -14.0, y: -12.0), fill: pal.farLimbTint, width: 6.4, withShoulderOpen: false)

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -18.5, y: -19.5))
        body.addCurve(to: CGPoint(x: -1.5, y: -30.5), control1: CGPoint(x: -18.0, y: -28.5), control2: CGPoint(x: -10.5, y: -31.0))
        body.addCurve(to: CGPoint(x: 15.0, y: -23.5), control1: CGPoint(x: 7.5, y: -30.0), control2: CGPoint(x: 14.0, y: -27.5))
        body.addCurve(to: CGPoint(x: 10.0, y: -14.5), control1: CGPoint(x: 16.0, y: -19.0), control2: CGPoint(x: 13.5, y: -15.5))
        body.addCurve(to: CGPoint(x: -18.5, y: -19.5), control1: CGPoint(x: 2.0, y: -13.5), control2: CGPoint(x: -12.5, y: -15.5))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14.5, y: -30.5, width: 14.0, height: 10.0))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 16.0, y: -13.8), rx: 4.2, ry: 2.9, rotation: 0.48)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 10.2, y: -11.5), rx: 3.9, ry: 2.7, rotation: 0.35)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 12.2, y: -28.5),
            rotation: 0.06,
            eyeMood: .happySquint,
            openSmile: true,
            rx: 11.8,
            topH: 9.8,
            jowlH: 9.2,
            eyeBiasX: 1.4
        )
    }

    private static func drawJumpDescent(in ctx: CGContext, pal: MochiPalette) {
        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -14.5, y: -25.0),
            c1: CGPoint(x: -24.0, y: -31.0),
            c2: CGPoint(x: -25.0, y: -40.0),
            end: CGPoint(x: -18.5, y: -42.5),
            thickness: 6.8
        )
        let legFill = pal.isTuxedo ? pal.belly : pal.base
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: -10.5, y: -19.5), foot: CGPoint(x: -16.5, y: -14.0), fill: legFill, width: 6.6, withShoulderOpen: false)

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -15.8, y: -18.5))
        body.addCurve(to: CGPoint(x: 0.5, y: -27.5), control1: CGPoint(x: -16.0, y: -27.0), control2: CGPoint(x: -8.0, y: -28.5))
        body.addCurve(to: CGPoint(x: 13.5, y: -16.0), control1: CGPoint(x: 8.5, y: -26.5), control2: CGPoint(x: 13.5, y: -21.5))
        body.addCurve(to: CGPoint(x: -15.8, y: -18.5), control1: CGPoint(x: 8.5, y: -9.5), control2: CGPoint(x: -9.5, y: -11.5))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14, y: -28, width: 13, height: 10))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: 4.5, y: -15.5), foot: CGPoint(x: 8.5, y: -5.5), fill: pal.farLimbTint, width: 6.2, withShoulderOpen: false)
        drawOrganicLeg(in: ctx, pal: pal, hip: CGPoint(x: 9.2, y: -14.8), foot: CGPoint(x: 14.2, y: -5.0), fill: legFill, width: 6.6, withShoulderOpen: true)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 10.5, y: -21.5),
            rotation: 0.22,
            eyeMood: .open,
            rx: 11.8,
            topH: 9.8,
            jowlH: 9.4,
            eyeBiasX: 1.3
        )
    }

    private static func drawJumpLand(in ctx: CGContext, pal: MochiPalette, includeBakedFX: Bool) {
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 23.5, height: 3.0, color: pal.shadowColor)

        if includeBakedFX {
            MochiVectorGouacheBrush.drawDustPuff(in: ctx, center: CGPoint(x: -19.5, y: -0.4), size: 9.5, flipX: -1)
            MochiVectorGouacheBrush.drawDustPuff(in: ctx, center: CGPoint(x: 19.5, y: -0.4), size: 9.5, flipX: 1)
        }

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -15.5, y: -11.5),
            c1: CGPoint(x: -24.5, y: -13.0),
            c2: CGPoint(x: -26.5, y: -25.0),
            end: CGPoint(x: -20.5, y: -28.0),
            thickness: 6.8
        )

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -17.5, y: -3.2))
        body.addCurve(to: CGPoint(x: -1.5, y: -16.0), control1: CGPoint(x: -18.5, y: -13.0), control2: CGPoint(x: -10.5, y: -17.0))
        body.addCurve(to: CGPoint(x: 15.8, y: -5.2), control1: CGPoint(x: 7.8, y: -15.5), control2: CGPoint(x: 14.5, y: -11.5))
        body.addCurve(to: CGPoint(x: -17.5, y: -3.2), control1: CGPoint(x: 14.8, y: 0.6), control2: CGPoint(x: -14.8, y: 0.6))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -15, y: -16, width: 13, height: 10))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -11.5, y: -2.2), rx: 4.1, ry: 2.3)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 11.2, y: -2.2), rx: 4.4, ry: 2.3)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 9.0, y: -15.5),
            rotation: 0.03,
            eyeMood: .happySquint,
            openSmile: true,
            rx: 12.6,
            topH: 9.2,
            jowlH: 9.2,
            eyeBiasX: 1.2
        )
    }

    // MARK: - 8. Reactive Micro-States (Petted & Startled)

    private static func drawPetted(in ctx: CGContext, pal: MochiPalette, phase: Double, includeBakedFX: Bool) {
        let bounce = CGFloat(sin(phase)) * -1.2
        let earWiggle = CGFloat(sin(phase * 2.0)) * 0.12
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 16.5, height: 3.0, color: pal.shadowColor)

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -10.5, y: -6.5),
            c1: CGPoint(x: -23.0, y: -9.5),
            c2: CGPoint(x: -22.0 + CGFloat(sin(phase)) * 4.5, y: -24.5),
            end: CGPoint(x: -14.5 + CGFloat(sin(phase)) * 4.5, y: -27.5),
            thickness: 7.0
        )

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -13.5, y: -4.0))
        body.addCurve(to: CGPoint(x: -6.5, y: -21.0 + bounce), control1: CGPoint(x: -15.0, y: -13.5), control2: CGPoint(x: -11.5, y: -20.0))
        body.addLine(to: CGPoint(x: 6.5, y: -21.0 + bounce))
        body.addCurve(to: CGPoint(x: 13.5, y: -4.0), control1: CGPoint(x: 11.5, y: -20.0), control2: CGPoint(x: 15.0, y: -13.5))
        body.addCurve(to: CGPoint(x: -13.5, y: -4.0), control1: CGPoint(x: 9.0, y: 0.4), control2: CGPoint(x: -9.0, y: 0.4))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -14.5, y: -18.5 + bounce, width: 11.5, height: 12.0))
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -5.8, y: -20.5 + bounce, width: 12.4, height: 17.0))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -4.5, y: -2.9), rx: 3.9, ry: 2.8)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 4.5, y: -2.9), rx: 3.9, ry: 2.8)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 0.0, y: -28.0 + bounce),
            rotation: CGFloat(sin(phase)) * 0.08,
            eyeMood: .happySquint,
            openSmile: true,
            earTwitch: earWiggle,
            blushIntensity: 0.78,
            rx: 12.8,
            topH: 10.2,
            jowlH: 10.0,
            eyeBiasX: 0.0
        )

        if includeBakedFX {
            MochiVectorGouacheBrush.drawHeart(in: ctx, center: CGPoint(x: -15.5, y: -40.5 + bounce), size: 6.2)
            MochiVectorGouacheBrush.drawHeart(in: ctx, center: CGPoint(x: 16.5, y: -45.5 + bounce), size: 4.8)
        }
    }

    private static func drawStartled(in ctx: CGContext, pal: MochiPalette, includeBakedFX: Bool) {
        MochiVectorGouacheBrush.drawContactShadow(in: ctx, centerX: 0, baselineY: 0, halfWidth: 14.5, height: 2.8, color: pal.shadowColor)

        drawBandedTail(
            in: ctx,
            pal: pal,
            start: CGPoint(x: -9.5, y: -9.5),
            c1: CGPoint(x: -19.5, y: -15.0),
            c2: CGPoint(x: -18.5, y: -33.0),
            end: CGPoint(x: -13.0, y: -38.0),
            thickness: 9.0
        )

        let body = CGMutablePath()
        body.move(to: CGPoint(x: -11.5, y: -4.5))
        body.addCurve(to: CGPoint(x: -5.5, y: -24.5), control1: CGPoint(x: -13.0, y: -15.5), control2: CGPoint(x: -10.5, y: -24.0))
        body.addLine(to: CGPoint(x: 5.5, y: -24.5))
        body.addCurve(to: CGPoint(x: 11.5, y: -4.5), control1: CGPoint(x: 10.5, y: -24.0), control2: CGPoint(x: 13.0, y: -15.5))
        body.addCurve(to: CGPoint(x: -11.5, y: -4.5), control1: CGPoint(x: 8.5, y: 0.2), control2: CGPoint(x: -8.5, y: 0.2))
        body.closeSubpath()

        MochiVectorGouacheBrush.drawSoftGouacheFill(in: ctx, path: body, base: pal.base, pal: pal) {
            if pal.isCalico {
                ctx.setFillColor(pal.patchA.cgColor)
                ctx.fillEllipse(in: CGRect(x: -13.0, y: -22.0, width: 11.0, height: 12.0))
            } else if pal.isTuxedo {
                ctx.setFillColor(pal.belly.cgColor)
                ctx.fillEllipse(in: CGRect(x: -5.0, y: -23.0, width: 10.0, height: 18.0))
            }
        }
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: body, color: pal.ink, width: 1.35)

        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: -4.5, y: -2.8), rx: 3.4, ry: 2.8)
        drawStubbyPaw(in: ctx, pal: pal, center: CGPoint(x: 4.5, y: -2.8), rx: 3.4, ry: 2.8)

        drawMochiHead(
            in: ctx,
            pal: pal,
            center: CGPoint(x: 0.0, y: -32.2),
            eyeMood: .wideStartled,
            rx: 12.0,
            topH: 10.6,
            jowlH: 9.8,
            eyeBiasX: 0.0
        )

        if includeBakedFX {
            MochiVectorGouacheBrush.drawAlertPill(in: ctx, center: CGPoint(x: 0, y: -51.5), scale: 0.95)
        }
    }

    // MARK: - Monochrome Template Menu Bar Icon

    public static func makeMenuBarTemplateImage(pointSize: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let s = rect.width / 24.0
            ctx.saveGState()
            ctx.scaleBy(x: s, y: s)

            let head = CGMutablePath()
            head.move(to: CGPoint(x: 5.5, y: 12.8))
            head.addLine(to: CGPoint(x: 4.4, y: 19.6))
            head.addQuadCurve(to: CGPoint(x: 9.8, y: 17.3), control: CGPoint(x: 7.4, y: 19.2))
            head.addQuadCurve(to: CGPoint(x: 14.2, y: 17.3), control: CGPoint(x: 12.0, y: 18.0))
            head.addQuadCurve(to: CGPoint(x: 19.6, y: 19.6), control: CGPoint(x: 16.6, y: 19.2))
            head.addLine(to: CGPoint(x: 18.5, y: 12.8))
            head.addCurve(to: CGPoint(x: 12.0, y: 4.6), control1: CGPoint(x: 20.6, y: 7.4), control2: CGPoint(x: 16.8, y: 4.6))
            head.addCurve(to: CGPoint(x: 5.5, y: 12.8), control1: CGPoint(x: 7.2, y: 4.6), control2: CGPoint(x: 3.4, y: 7.4))
            head.closeSubpath()

            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.addPath(head)
            ctx.fillPath()

            ctx.setBlendMode(.destinationOut)
            ctx.fillEllipse(in: CGRect(x: 7.4, y: 10.6, width: 2.3, height: 2.8))
            ctx.fillEllipse(in: CGRect(x: 14.3, y: 10.6, width: 2.3, height: 2.8))

            ctx.setLineWidth(1.25)
            ctx.setLineCap(.round)
            ctx.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
            let smile = CGMutablePath()
            smile.move(to: CGPoint(x: 9.6, y: 9.0))
            smile.addQuadCurve(to: CGPoint(x: 12.0, y: 9.4), control: CGPoint(x: 10.8, y: 7.6))
            smile.addQuadCurve(to: CGPoint(x: 14.4, y: 9.0), control: CGPoint(x: 13.2, y: 7.6))
            ctx.addPath(smile)
            ctx.strokePath()

            ctx.restoreGState()
            return true
        }
        image.isTemplate = true
        return image
    }
}
