import CoreGraphics
import Foundation

public enum AppIconIllustrator {
    public static func renderIcon(pixelSize: Int = 1024) -> CGImage? {
        let s = CGFloat(pixelSize)
        let colorSpace = ParticleVFXRenderer.makeColorSpace()
        guard let ctx = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: pixelSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
        ctx.translateBy(x: 0, y: s)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        let margin = s * 0.085
        let iconRect = CGRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
        let cornerRadius = iconRect.width * 0.225
        let squircle = CGPath(roundedRect: iconRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: s * 0.022), blur: s * 0.042, color: MochiRGBA(hex: 0x0B0C16, alpha: 0.44).cgColor)
        ctx.setFillColor(MochiRGBA(hex: 0x2B2542).cgColor)
        ctx.addPath(squircle)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(squircle)
        ctx.clip()

        let bgColors = [
            MochiRGBA(hex: 0x2F2952).cgColor,
            MochiRGBA(hex: 0x5B3E66).cgColor,
            MochiRGBA(hex: 0xE29E89).cgColor
        ] as CFArray
        if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.56, 1.0]) {
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: iconRect.minX, y: iconRect.minY),
                end: CGPoint(x: iconRect.maxX, y: iconRect.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        let glowColors = [MochiRGBA(hex: 0xFFF2DC, alpha: 0.58).cgColor, MochiRGBA(hex: 0xFFF2DC, alpha: 0).cgColor] as CFArray
        if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: s * 0.5, y: s * 0.46),
                startRadius: s * 0.04,
                endCenter: CGPoint(x: s * 0.5, y: s * 0.46),
                endRadius: s * 0.42,
                options: [.drawsAfterEndLocation]
            )
        }

        // Frosted Tahoe Liquid Glass Dock shelf
        let shelfW = iconRect.width * 0.78
        let shelfH = iconRect.height * 0.14
        let shelfRect = CGRect(x: iconRect.midX - shelfW * 0.5, y: iconRect.maxY - shelfH - iconRect.height * 0.105, width: shelfW, height: shelfH)
        let shelfPath = CGPath(roundedRect: shelfRect, cornerWidth: shelfH * 0.36, cornerHeight: shelfH * 0.36, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(MochiRGBA(hex: 0xFFFFFF, alpha: 0.24).cgColor)
        ctx.addPath(shelfPath)
        ctx.fillPath()
        ParticleVFXRenderer.strokePath(in: ctx, path: shelfPath, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.52), width: s * 0.006)
        ctx.restoreGState()

        // Soft contact shadow directly on top of shelf
        ParticleVFXRenderer.drawContactShadow(
            in: ctx,
            center: CGPoint(x: s * 0.5, y: shelfRect.minY + s * 0.006),
            width: s * 0.44,
            height: s * 0.06,
            alpha: 0.30
        )

        // Composite the hand-painted calico sit_idle_0 PNG sprite cleanly on the shelf.
        MochiSpriteAtlas.drawSprite(
            in: ctx,
            breed: .calico,
            clip: .sit,
            frameIndex: 0,
            origin: CGPoint(x: s * 0.5, y: shelfRect.minY + s * 0.012),
            logicalWidth: s * 0.76,
            facing: 1.0
        )

        // Tiny cozy sparkle accents
        ParticleVFXRenderer.drawSparkle(in: ctx, center: CGPoint(x: s * 0.74, y: s * 0.27), radius: s * 0.032)
        ParticleVFXRenderer.drawSparkle(in: ctx, center: CGPoint(x: s * 0.25, y: s * 0.33), radius: s * 0.020, color: MochiRGBA(hex: 0xFFF7D6))

        ctx.restoreGState()

        ParticleVFXRenderer.strokePath(in: ctx, path: squircle, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.42), width: s * 0.008)

        return ctx.makeImage()
    }
}
