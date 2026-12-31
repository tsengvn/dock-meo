import AppKit
import CoreGraphics
import CoreText
import Foundation

public enum ParticleVFXRenderer {
    public static func makeColorSpace() -> CGColorSpace {
        CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    public static func strokePath(
        in ctx: CGContext,
        path: CGPath,
        color: MochiRGBA,
        width: CGFloat
    ) {
        ctx.saveGState()
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.restoreGState()
    }

    public static func drawContactShadow(
        in ctx: CGContext,
        center: CGPoint,
        width: CGFloat,
        height: CGFloat,
        alpha: CGFloat = 0.28
    ) {
        let clampedAlpha = max(0, min(0.55, alpha))
        guard clampedAlpha > 0.01, width > 1, height > 1 else { return }
        ctx.saveGState()
        let gradColors = [
            MochiRGBA(hex: 0x101320, alpha: clampedAlpha).cgColor,
            MochiRGBA(hex: 0x101320, alpha: 0.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: makeColorSpace(), colors: gradColors, locations: [0.0, 1.0]) {
            ctx.translateBy(x: center.x, y: center.y)
            ctx.scaleBy(x: 1.0, y: height / max(1.0, width))
            ctx.drawRadialGradient(
                grad,
                startCenter: .zero,
                startRadius: 0,
                endCenter: .zero,
                endRadius: width * 0.5,
                options: [.drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }

    /// Delicate uncircled pastel lowercase "z" letter drifting diagonally off to the side,
    /// with a subtle dark-sepia readability edge for both dark #12141F and light #F4EFE6 backgrounds.
    public static func drawPastelZ(
        in ctx: CGContext,
        center: CGPoint,
        size: CGFloat,
        alpha: CGFloat = 1.0
    ) {
        ctx.saveGState()
        ctx.setAlpha(alpha)

        let glyph = "z"
        let font = NSFont.systemFont(ofSize: size * 1.45, weight: .bold)
        let strokeAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.243, green: 0.153, blue: 0.137, alpha: 0.72),
            .strokeColor: NSColor(srgbRed: 0.243, green: 0.153, blue: 0.137, alpha: 0.72),
            .strokeWidth: 7.0
        ]
        let fillAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.93, green: 0.94, blue: 1.0, alpha: 0.96)
        ]

        let fillLine = CTLineCreateWithAttributedString(NSAttributedString(string: glyph, attributes: fillAttrs))
        let strokeLine = CTLineCreateWithAttributedString(NSAttributedString(string: glyph, attributes: strokeAttrs))
        let bounds = CTLineGetBoundsWithOptions(fillLine, .useOpticalBounds)
        let tx = center.x - bounds.width * 0.5 - bounds.origin.x
        let ty = center.y + bounds.height * 0.36

        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 0.8), blur: 2.2, color: MochiRGBA(hex: 0x3E2723, alpha: 0.42).cgColor)
        ctx.textPosition = CGPoint(x: tx, y: ty)
        CTLineDraw(strokeLine, ctx)
        ctx.restoreGState()

        ctx.textPosition = CGPoint(x: tx, y: ty)
        CTLineDraw(fillLine, ctx)
        ctx.restoreGState()
    }

    public static func drawHeart(
        in ctx: CGContext,
        center: CGPoint,
        size: CGFloat,
        alpha: CGFloat = 1.0
    ) {
        ctx.saveGState()
        ctx.setAlpha(alpha)
        let s = size * 0.55
        let p = CGMutablePath()
        p.move(to: CGPoint(x: center.x, y: center.y + s * 0.95))
        p.addCurve(
            to: CGPoint(x: center.x - s * 1.15, y: center.y - s * 0.25),
            control1: CGPoint(x: center.x - s * 0.9, y: center.y + s * 0.35),
            control2: CGPoint(x: center.x - s * 1.25, y: center.y + s * 0.1)
        )
        p.addArc(
            center: CGPoint(x: center.x - s * 0.55, y: center.y - s * 0.42),
            radius: s * 0.58,
            startAngle: .pi,
            endAngle: 0,
            clockwise: false
        )
        p.addArc(
            center: CGPoint(x: center.x + s * 0.55, y: center.y - s * 0.42),
            radius: s * 0.58,
            startAngle: .pi,
            endAngle: 0,
            clockwise: false
        )
        p.addCurve(
            to: CGPoint(x: center.x, y: center.y + s * 0.95),
            control1: CGPoint(x: center.x + s * 1.25, y: center.y + s * 0.1),
            control2: CGPoint(x: center.x + s * 0.9, y: center.y + s * 0.35)
        )
        p.closeSubpath()

        ctx.setFillColor(MochiRGBA(hex: 0xFB7185).cgColor)
        ctx.addPath(p)
        ctx.fillPath()
        strokePath(in: ctx, path: p, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.78), width: max(0.9, size * 0.11))
        ctx.restoreGState()
    }

    public static func drawSparkle(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        color: MochiRGBA = MochiRGBA(hex: 0xFDE68A)
    ) {
        let inner = radius * 0.28
        let p = CGMutablePath()
        for i in 0..<8 {
            let angle = CGFloat(i) * (.pi / 4.0) - (.pi / 2.0)
            let r = (i % 2 == 0) ? radius : inner
            let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        ctx.addPath(p)
        ctx.fillPath()
        ctx.setFillColor(MochiRGBA(hex: 0xFFFFFF, alpha: 0.85).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - inner * 0.55, y: center.y - inner * 0.55, width: inner * 1.1, height: inner * 1.1))
        ctx.restoreGState()
    }

    public static func drawDustPuff(
        in ctx: CGContext,
        center: CGPoint,
        size: CGFloat,
        alpha: CGFloat = 0.85
    ) {
        ctx.saveGState()
        ctx.setAlpha(alpha)
        let r = size * 0.34
        ctx.setFillColor(MochiRGBA(hex: 0xFFF7ED, alpha: 0.82).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - r * 1.15, y: center.y - r * 0.72, width: r * 1.5, height: r * 1.35))
        ctx.fillEllipse(in: CGRect(x: center.x - r * 0.25, y: center.y - r * 0.95, width: r * 1.4, height: r * 1.4))
        ctx.fillEllipse(in: CGRect(x: center.x + r * 0.22, y: center.y - r * 0.58, width: r * 1.1, height: r * 1.1))
        ctx.restoreGState()
    }

    public static func drawAlertPill(
        in ctx: CGContext,
        center: CGPoint,
        scale: CGFloat = 1.0
    ) {
        drawSpeechBubble(in: ctx, text: "!", center: center, scale: scale, tintHex: 0xFEF3C7, textHex: 0xB45309)
    }

    public static func drawSpeechBubble(
        in ctx: CGContext,
        text: String,
        center: CGPoint,
        scale: CGFloat = 1.0,
        tintHex: UInt32 = 0xFFF9F2,
        textHex: UInt32 = 0x3E2723
    ) {
        let font = NSFont.systemFont(ofSize: 11.0 * scale, weight: .semibold)
        let textColor = NSColor(
            srgbRed: CGFloat((textHex >> 16) & 0xFF) / 255.0,
            green: CGFloat((textHex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(textHex & 0xFF) / 255.0,
            alpha: 1.0
        )
        let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColor])
        let line = CTLineCreateWithAttributedString(attr)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)

        let padX = 8.5 * scale
        let padY = 4.2 * scale
        let pillW = max(22.0 * scale, ceil(bounds.width) + padX * 2.0)
        let pillH = max(19.0 * scale, ceil(bounds.height) + padY * 2.0)
        let rect = CGRect(x: center.x - pillW * 0.5, y: center.y - pillH * 0.5, width: pillW, height: pillH)
        let path = CGPath(roundedRect: rect, cornerWidth: pillH * 0.5, cornerHeight: pillH * 0.5, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 2.0 * scale), blur: 6.0 * scale, color: MochiRGBA(hex: 0x0B0E1A, alpha: 0.32).cgColor)
        ctx.setFillColor(MochiRGBA(hex: tintHex, alpha: 0.96).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()

        strokePath(in: ctx, path: path, color: MochiRGBA(hex: 0x3E2723, alpha: 0.28), width: max(1.0, 1.1 * scale))

        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(
            x: rect.midX - bounds.width * 0.5 - bounds.origin.x,
            y: rect.midY + bounds.height * 0.33
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}
