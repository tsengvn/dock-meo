import CoreGraphics
import Foundation

public enum AppIconIllustrator {
    public static func renderIcon(pixelSize: Int = 1024) -> CGImage? {
        let s = CGFloat(pixelSize)
        let colorSpace = MochiVectorGouacheBrush.makeColorSpace()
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
            MochiRGBA(hex: 0x30294F).cgColor,
            MochiRGBA(hex: 0x5C3D5E).cgColor,
            MochiRGBA(hex: 0xDF9C88).cgColor
        ] as CFArray
        let bgLocs: [CGFloat] = [0.0, 0.56, 1.0]
        if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: bgLocs) {
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: iconRect.minX, y: iconRect.minY),
                end: CGPoint(x: iconRect.maxX, y: iconRect.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        let glowColors = [MochiRGBA(hex: 0xFFF2DC, alpha: 0.55).cgColor, MochiRGBA(hex: 0xFFF2DC, alpha: 0).cgColor] as CFArray
        if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: s * 0.5, y: s * 0.44),
                startRadius: s * 0.05,
                endCenter: CGPoint(x: s * 0.5, y: s * 0.44),
                endRadius: s * 0.42,
                options: [.drawsAfterEndLocation]
            )
        }

        // Frosted Tahoe Liquid Glass Dock shelf
        let shelfW = iconRect.width * 0.78
        let shelfH = iconRect.height * 0.145
        let shelfRect = CGRect(x: iconRect.midX - shelfW * 0.5, y: iconRect.maxY - shelfH - iconRect.height * 0.11, width: shelfW, height: shelfH)
        let shelfPath = CGPath(roundedRect: shelfRect, cornerWidth: shelfH * 0.36, cornerHeight: shelfH * 0.36, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(MochiRGBA(hex: 0xFFFFFF, alpha: 0.24).cgColor)
        ctx.addPath(shelfPath)
        ctx.fillPath()
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: shelfPath, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.52), width: s * 0.006)
        ctx.restoreGState()

        // Style A Calico Mochi Cat sitting perched cleanly on top of the glass shelf!
        ctx.saveGState()
        let catScale = (s / 1024.0) * 11.4
        ctx.translateBy(x: s * 0.5, y: shelfRect.minY)
        ctx.scaleBy(x: catScale, y: catScale)
        MochiCatIllustrator.draw(
            in: ctx,
            breed: .calico,
            clip: .sit,
            frameIndex: 0,
            origin: .zero,
            includeBakedFX: false
        )
        ctx.restoreGState()

        // Tiny cozy sparkle accents
        MochiVectorGouacheBrush.drawSparkle(in: ctx, center: CGPoint(x: s * 0.72, y: s * 0.28), radius: s * 0.032)
        MochiVectorGouacheBrush.drawSparkle(in: ctx, center: CGPoint(x: s * 0.27, y: s * 0.33), radius: s * 0.020, color: MochiRGBA(hex: 0xFFF7D6))

        ctx.restoreGState()

        // Crisp Liquid Glass outer rim highlight
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: squircle, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.42), width: s * 0.008)

        return ctx.makeImage()
    }
}
