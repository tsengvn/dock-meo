import CoreGraphics
import CoreText
import Foundation

public enum MochiVectorGouacheBrush {
    public static func makeColorSpace() -> CGColorSpace {
        CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    public static func drawVerticalGradient(
        in ctx: CGContext,
        rect: CGRect,
        top: MochiRGBA,
        bottom: MochiRGBA
    ) {
        let colors = [top.cgColor, bottom.cgColor] as CFArray
        let locations: [CGFloat] = [0.0, 1.0]
        guard let gradient = CGGradient(colorsSpace: makeColorSpace(), colors: colors, locations: locations) else {
            return
        }
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.midX, y: rect.minY),
            end: CGPoint(x: rect.midX, y: rect.maxY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    public static func drawSoftGouacheFill(
        in ctx: CGContext,
        path: CGPath,
        base: MochiRGBA,
        pal: MochiPalette,
        topRimAlpha: CGFloat = 0.55,
        shadeAlpha: CGFloat = 0.36,
        patches: (() -> Void)? = nil
    ) {
        let bounds = path.boundingBoxOfPath
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        ctx.setFillColor(base.cgColor)
        ctx.fill(bounds.insetBy(dx: -2, dy: -2))

        if let patches {
            patches()
        }

        let rimRect = CGRect(
            x: bounds.minX - 1,
            y: bounds.minY - 1,
            width: bounds.width + 2,
            height: bounds.height * 0.44
        )
        drawVerticalGradient(
            in: ctx,
            rect: rimRect,
            top: pal.rimHighlight.withAlpha(pal.rimHighlight.a * topRimAlpha * 0.82),
            bottom: pal.rimHighlight.withAlpha(0)
        )

        let shadeRect = CGRect(
            x: bounds.minX - 1,
            y: bounds.minY + bounds.height * 0.50,
            width: bounds.width + 2,
            height: bounds.height * 0.54
        )
        drawVerticalGradient(
            in: ctx,
            rect: shadeRect,
            top: pal.shade.withAlpha(0),
            bottom: pal.shade.withAlpha(pal.shade.a * shadeAlpha / 0.36)
        )

        ctx.restoreGState()
    }

    public static func strokeCalligraphy(
        in ctx: CGContext,
        path: CGPath,
        color: MochiRGBA,
        width: CGFloat = 2.0
    ) {
        ctx.saveGState()
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(width)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.restoreGState()
    }

    public static func drawContactShadow(
        in ctx: CGContext,
        centerX: CGFloat,
        baselineY: CGFloat,
        halfWidth: CGFloat,
        height: CGFloat = 3.2,
        color: MochiRGBA
    ) {
        let clampedH = min(3.4, max(1.2, height))
        let cy = baselineY - clampedH * 0.5
        ctx.saveGState()
        let colors = [color.cgColor, color.withAlpha(0).cgColor] as CFArray
        let locations: [CGFloat] = [0.0, 1.0]
        if let gradient = CGGradient(colorsSpace: makeColorSpace(), colors: colors, locations: locations) {
            ctx.translateBy(x: centerX, y: cy)
            ctx.scaleBy(x: halfWidth, y: clampedH * 0.5)
            ctx.drawRadialGradient(
                gradient,
                startCenter: .zero,
                startRadius: 0.0,
                endCenter: .zero,
                endRadius: 1.0,
                options: [.drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }

    public static func drawCheekBlush(
        in ctx: CGContext,
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        color: MochiRGBA,
        intensity: CGFloat = 0.56
    ) {
        ctx.saveGState()
        let colors = [color.withAlpha(intensity).cgColor, color.withAlpha(0).cgColor] as CFArray
        let locations: [CGFloat] = [0.0, 1.0]
        if let gradient = CGGradient(colorsSpace: makeColorSpace(), colors: colors, locations: locations) {
            ctx.translateBy(x: center.x, y: center.y)
            ctx.scaleBy(x: rx, y: ry)
            ctx.drawRadialGradient(
                gradient,
                startCenter: .zero,
                startRadius: 0.0,
                endCenter: .zero,
                endRadius: 1.0,
                options: [.drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }

    public static func drawGlossyEye(
        in ctx: CGContext,
        center: CGPoint,
        rx: CGFloat = 2.45,
        ry: CGFloat = 2.75,
        pal: MochiPalette
    ) {
        ctx.saveGState()
        let eyeRect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)
        ctx.setFillColor(pal.eyeDark.cgColor)
        ctx.fillEllipse(in: eyeRect)

        ctx.saveGState()
        ctx.addEllipse(in: eyeRect)
        ctx.clip()
        ctx.setFillColor(pal.eyeIrisWarm.withAlpha(0.75).cgColor)
        ctx.fillEllipse(in: CGRect(
            x: center.x - rx * 0.85,
            y: center.y + ry * 0.08,
            width: rx * 1.7,
            height: ry * 1.1
        ))
        ctx.restoreGState()

        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.98))
        ctx.fillEllipse(in: CGRect(
            x: center.x - rx * 0.58,
            y: center.y - ry * 0.68,
            width: rx * 0.86,
            height: rx * 0.82
        ))
        ctx.fillEllipse(in: CGRect(
            x: center.x + rx * 0.16,
            y: center.y + ry * 0.14,
            width: rx * 0.42,
            height: rx * 0.42
        ))
        ctx.restoreGState()
    }

    public static func drawClosedEyeArc(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat = 2.45,
        pal: MochiPalette,
        lineWidth: CGFloat = 1.55
    ) {
        ctx.saveGState()
        ctx.setStrokeColor(pal.ink.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: center.x - radius, y: center.y - 0.3))
        ctx.addQuadCurve(
            to: CGPoint(x: center.x + radius, y: center.y - 0.3),
            control: CGPoint(x: center.x, y: center.y + radius * 1.15)
        )
        ctx.strokePath()
        ctx.restoreGState()
    }

    public static func drawHappySquintEye(
        in ctx: CGContext,
        center: CGPoint,
        halfWidth: CGFloat = 2.6,
        pal: MochiPalette,
        lineWidth: CGFloat = 1.65
    ) {
        ctx.saveGState()
        ctx.setStrokeColor(pal.ink.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: center.x - halfWidth, y: center.y + 1.1))
        ctx.addQuadCurve(
            to: CGPoint(x: center.x + halfWidth, y: center.y + 1.1),
            control: CGPoint(x: center.x, y: center.y - halfWidth * 1.15)
        )
        ctx.strokePath()
        ctx.restoreGState()
    }

    public static func drawBlinkLine(
        in ctx: CGContext,
        center: CGPoint,
        halfWidth: CGFloat = 2.3,
        pal: MochiPalette
    ) {
        ctx.saveGState()
        ctx.setStrokeColor(pal.ink.cgColor)
        ctx.setLineWidth(1.25)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: center.x - halfWidth, y: center.y + 0.3))
        ctx.addQuadCurve(
            to: CGPoint(x: center.x + halfWidth, y: center.y + 0.3),
            control: CGPoint(x: center.x, y: center.y + 0.9)
        )
        ctx.strokePath()
        ctx.restoreGState()
    }

    public static func drawNoseAndMouth(
        in ctx: CGContext,
        noseCenter: CGPoint,
        pal: MochiPalette,
        openSmile: Bool = false,
        showTongue: Bool = false,
        startledO: Bool = false
    ) {
        let nose = CGMutablePath()
        nose.move(to: CGPoint(x: noseCenter.x - 1.35, y: noseCenter.y - 0.7))
        nose.addQuadCurve(
            to: CGPoint(x: noseCenter.x + 1.35, y: noseCenter.y - 0.7),
            control: CGPoint(x: noseCenter.x, y: noseCenter.y - 1.25)
        )
        nose.addQuadCurve(
            to: CGPoint(x: noseCenter.x, y: noseCenter.y + 0.95),
            control: CGPoint(x: noseCenter.x + 1.0, y: noseCenter.y + 0.5)
        )
        nose.addQuadCurve(
            to: CGPoint(x: noseCenter.x - 1.35, y: noseCenter.y - 0.7),
            control: CGPoint(x: noseCenter.x - 1.0, y: noseCenter.y + 0.5)
        )
        nose.closeSubpath()

        ctx.saveGState()
        ctx.setFillColor(pal.nose.cgColor)
        ctx.addPath(nose)
        ctx.fillPath()
        ctx.restoreGState()

        if startledO {
            let oRect = CGRect(x: noseCenter.x - 1.75, y: noseCenter.y + 1.3, width: 3.5, height: 4.1)
            ctx.saveGState()
            ctx.setFillColor(pal.tongue.cgColor)
            ctx.fillEllipse(in: oRect)
            ctx.setStrokeColor(pal.ink.cgColor)
            ctx.setLineWidth(1.2)
            ctx.strokeEllipse(in: oRect)
            ctx.restoreGState()
            return
        }

        if openSmile {
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: noseCenter.x - 2.35, y: noseCenter.y + 2.15))
            mouth.addQuadCurve(
                to: CGPoint(x: noseCenter.x + 2.35, y: noseCenter.y + 2.15),
                control: CGPoint(x: noseCenter.x, y: noseCenter.y + 1.15)
            )
            mouth.addQuadCurve(
                to: CGPoint(x: noseCenter.x - 2.35, y: noseCenter.y + 2.15),
                control: CGPoint(x: noseCenter.x, y: noseCenter.y + 5.4)
            )
            mouth.closeSubpath()

            ctx.saveGState()
            ctx.addPath(mouth)
            ctx.clip()
            ctx.setFillColor(pal.mouthInside.cgColor)
            ctx.fill(mouth.boundingBoxOfPath.insetBy(dx: -1, dy: -1))
            ctx.setFillColor(pal.tongue.cgColor)
            ctx.fillEllipse(in: CGRect(x: noseCenter.x - 1.8, y: noseCenter.y + 2.7, width: 3.6, height: 2.8))
            ctx.restoreGState()

            strokeCalligraphy(in: ctx, path: mouth, color: pal.ink, width: 1.15)
        }

        let wPath = CGMutablePath()
        wPath.move(to: CGPoint(x: noseCenter.x - 2.8, y: noseCenter.y + 1.75))
        wPath.addQuadCurve(
            to: CGPoint(x: noseCenter.x, y: noseCenter.y + 1.35),
            control: CGPoint(x: noseCenter.x - 1.3, y: noseCenter.y + 3.45)
        )
        wPath.addQuadCurve(
            to: CGPoint(x: noseCenter.x + 2.8, y: noseCenter.y + 1.75),
            control: CGPoint(x: noseCenter.x + 1.3, y: noseCenter.y + 3.45)
        )
        strokeCalligraphy(in: ctx, path: wPath, color: pal.ink, width: 1.2)

        if showTongue {
            let tongue = CGMutablePath()
            tongue.move(to: CGPoint(x: noseCenter.x - 0.5, y: noseCenter.y + 1.9))
            tongue.addCurve(
                to: CGPoint(x: noseCenter.x + 3.4, y: noseCenter.y + 2.5),
                control1: CGPoint(x: noseCenter.x + 0.5, y: noseCenter.y + 6.0),
                control2: CGPoint(x: noseCenter.x + 4.4, y: noseCenter.y + 5.2)
            )
            tongue.closeSubpath()
            ctx.saveGState()
            ctx.setFillColor(pal.tongue.cgColor)
            ctx.addPath(tongue)
            ctx.fillPath()
            ctx.restoreGState()
            strokeCalligraphy(in: ctx, path: tongue, color: pal.ink, width: 1.05)
        }
    }

    public static func drawWhiskers(
        in ctx: CGContext,
        leftAnchor: CGPoint,
        rightAnchor: CGPoint,
        pal: MochiPalette
    ) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: leftAnchor.x, y: leftAnchor.y))
        p.addQuadCurve(
            to: CGPoint(x: leftAnchor.x - 5.2, y: leftAnchor.y - 0.9),
            control: CGPoint(x: leftAnchor.x - 2.6, y: leftAnchor.y - 0.7)
        )
        p.move(to: CGPoint(x: leftAnchor.x + 0.2, y: leftAnchor.y + 2.2))
        p.addQuadCurve(
            to: CGPoint(x: leftAnchor.x - 4.8, y: leftAnchor.y + 2.9),
            control: CGPoint(x: leftAnchor.x - 2.4, y: leftAnchor.y + 2.3)
        )
        p.move(to: CGPoint(x: rightAnchor.x, y: rightAnchor.y))
        p.addQuadCurve(
            to: CGPoint(x: rightAnchor.x + 5.2, y: rightAnchor.y - 0.9),
            control: CGPoint(x: rightAnchor.x + 2.6, y: rightAnchor.y - 0.7)
        )
        p.move(to: CGPoint(x: rightAnchor.x - 0.2, y: rightAnchor.y + 2.2))
        p.addQuadCurve(
            to: CGPoint(x: rightAnchor.x + 4.8, y: rightAnchor.y + 2.9),
            control: CGPoint(x: rightAnchor.x + 2.4, y: rightAnchor.y + 2.3)
        )
        strokeCalligraphy(in: ctx, path: p, color: pal.whisker, width: 0.9)
    }

    public static func drawToeBeans(
        in ctx: CGContext,
        center: CGPoint,
        color: MochiRGBA,
        scale: CGFloat = 1.0
    ) {
        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        let padR = 1.35 * scale
        ctx.fillEllipse(in: CGRect(x: center.x - padR, y: center.y - padR * 0.7, width: padR * 2, height: padR * 1.6))
        let toeOffsets: [CGPoint] = [
            CGPoint(x: -1.45 * scale, y: -1.85 * scale),
            CGPoint(x: 0.0, y: -2.35 * scale),
            CGPoint(x: 1.45 * scale, y: -1.85 * scale)
        ]
        let tr = 0.68 * scale
        for o in toeOffsets {
            ctx.fillEllipse(in: CGRect(x: center.x + o.x - tr, y: center.y + o.y - tr, width: tr * 2, height: tr * 2))
        }
        ctx.restoreGState()
    }

    public static func drawSparkle(in ctx: CGContext, center: CGPoint, radius: CGFloat, color: MochiRGBA = MochiRGBA(hex: 0xFEF08A)) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: center.x, y: center.y - radius))
        p.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: center)
        p.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: center)
        p.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: center)
        p.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: center)
        p.closeSubpath()

        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        ctx.addPath(p)
        ctx.fillPath()
        ctx.restoreGState()
        strokeCalligraphy(in: ctx, path: p, color: MochiRGBA(hex: 0x9C7534, alpha: 0.5), width: 0.55)
    }

    public static func drawDustPuff(in ctx: CGContext, center: CGPoint, size: CGFloat, flipX: CGFloat = 1.0) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: flipX, y: 1.0)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -size * 0.2, y: 0))
        p.addCurve(
            to: CGPoint(x: size * 0.65, y: -size * 0.95),
            control1: CGPoint(x: size * 0.2, y: -size * 0.15),
            control2: CGPoint(x: size * 0.3, y: -size * 0.95)
        )
        p.addCurve(
            to: CGPoint(x: size * 1.25, y: -size * 0.35),
            control1: CGPoint(x: size * 1.05, y: -size * 0.95),
            control2: CGPoint(x: size * 1.35, y: -size * 0.65)
        )
        p.addCurve(
            to: CGPoint(x: size * 0.72, y: 0.0),
            control1: CGPoint(x: size * 1.18, y: -size * 0.05),
            control2: CGPoint(x: size * 0.95, y: 0.0)
        )
        p.closeSubpath()
        ctx.setFillColor(MochiRGBA(hex: 0xF8F6F2, alpha: 0.92).cgColor)
        ctx.addPath(p)
        ctx.fillPath()
        strokeCalligraphy(in: ctx, path: p, color: MochiRGBA(hex: 0x8A7F78, alpha: 0.45), width: 0.85)
        ctx.restoreGState()
    }

    public static func drawHeart(in ctx: CGContext, center: CGPoint, size: CGFloat, alpha: CGFloat = 1.0) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: size * 0.46))
        p.addCurve(
            to: CGPoint(x: 0, y: -size * 0.36),
            control1: CGPoint(x: -size * 1.05, y: -size * 0.1),
            control2: CGPoint(x: -size * 0.7, y: -size * 0.98)
        )
        p.addCurve(
            to: CGPoint(x: 0, y: size * 0.46),
            control1: CGPoint(x: size * 0.7, y: -size * 0.98),
            control2: CGPoint(x: size * 1.05, y: -size * 0.1)
        )
        p.closeSubpath()
        ctx.setFillColor(MochiRGBA(hex: 0xF47296, alpha: alpha).cgColor)
        ctx.addPath(p)
        ctx.fillPath()
        strokeCalligraphy(in: ctx, path: p, color: MochiRGBA(hex: 0xFFF1F5, alpha: alpha * 0.9), width: 0.85)
        ctx.restoreGState()
    }

    public static func drawAlertPill(in ctx: CGContext, center: CGPoint, scale: CGFloat = 1.0) {
        let w = 13.0 * scale
        let h = 15.0 * scale
        let rect = CGRect(x: center.x - w * 0.5, y: center.y - h * 0.5, width: w, height: h)
        let path = CGPath(roundedRect: rect, cornerWidth: w * 0.5, cornerHeight: w * 0.5, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(MochiRGBA(hex: 0xFEF08A).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        strokeCalligraphy(in: ctx, path: path, color: MochiRGBA(hex: 0x713F12), width: 1.45 * scale)
        let stem = CGPath(roundedRect: CGRect(x: center.x - 1.15 * scale, y: center.y - 4.3 * scale, width: 2.3 * scale, height: 5.5 * scale), cornerWidth: 1.1 * scale, cornerHeight: 1.1 * scale, transform: nil)
        ctx.setFillColor(MochiRGBA(hex: 0x713F12).cgColor)
        ctx.addPath(stem)
        ctx.fillPath()
        ctx.fillEllipse(in: CGRect(x: center.x - 1.25 * scale, y: center.y + 2.4 * scale, width: 2.5 * scale, height: 2.5 * scale))
        ctx.restoreGState()
    }

    public static func drawLetterZ(in ctx: CGContext, origin: CGPoint, size: CGFloat, alpha: CGFloat = 1.0) {
        ctx.saveGState()
        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let p = CGMutablePath()
        let w = size * 0.68
        let h = size * 0.82
        p.move(to: CGPoint(x: -w * 0.5, y: -h * 0.5))
        p.addLine(to: CGPoint(x: w * 0.5, y: -h * 0.5))
        p.addLine(to: CGPoint(x: -w * 0.5, y: h * 0.5))
        p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.5))
        ctx.setStrokeColor(MochiRGBA(hex: 0x2F2334, alpha: alpha * 0.72).cgColor)
        ctx.setLineWidth(size * 0.28)
        ctx.addPath(p)
        ctx.strokePath()
        ctx.setStrokeColor(MochiRGBA(hex: 0xFFF7E6, alpha: alpha).cgColor)
        ctx.setLineWidth(size * 0.13)
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    public static func zeroPixelsBelowBaseline(in context: CGContext, baselineTopDownY: Int) {
        guard let data = context.data else { return }
        let width = context.width
        let height = context.height
        let bytesPerRow = context.bytesPerRow
        guard baselineTopDownY < height else { return }
        // In CGContext with standard origin flipped before drawing (bottom-up raw memory),
        // row 0 in memory is the TOP of the image when we draw with our y-flipped CTM.
        let clampedStart = max(0, baselineTopDownY)
        let bytePtr = data.assumingMemoryBound(to: UInt8.self)
        for row in clampedStart..<height {
            let rowPtr = bytePtr.advanced(by: row * bytesPerRow)
            rowPtr.initialize(repeating: 0, count: width * 4)
        }
    }
}
