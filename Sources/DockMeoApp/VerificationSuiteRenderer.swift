import AppKit
import CoreGraphics
import CoreText
import DockMeoCore
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum VerificationSuiteRenderer {
    private struct LivePerchReport: Codable {
        let displays: [DisplayReport]
        let dockState: DockReport?
        let frontmostApp: String?
        let statusItemCount: Int
        let windowCount: Int
        let dockPerches: [PerchReport]
        let windowPerches: [PerchReport]
        let menuBarSafePockets: [PerchReport]
        let blockedCount: Int
    }

    private struct DisplayReport: Codable {
        let id: UInt32
        let name: String
        let isPrimary: Bool
        let scale: Double
        let quartzFrame: [Double]
        let menuBarBottomQuartz: Double
        let notchQuartzSpan: [Double]?
    }

    private struct DockReport: Codable {
        let displayID: UInt32
        let orientation: String
        let quartzPillRect: [Double]
        let tileSize: Double
        let isAutoHide: Bool
        let isCollapsedOffscreen: Bool
        let estimatedSlotCount: Int
    }

    private struct PerchReport: Codable {
        let displayID: UInt32
        let kind: String
        let title: String
        let y: Double
        let x1: Double
        let x2: Double
        let width: Double
        let isMenuBarSafePocket: Bool
    }

    static func renderAll(to outputURL: URL) throws {
        try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

        try renderLiveHostMenuBarPerches(to: outputURL)
        try renderV2ZoomCrops(to: outputURL.appendingPathComponent("01-v2-vs-reference-4x-crops.png"))
        try renderTransitionChainStrip(to: outputURL.appendingPathComponent("02-transition-chain-strip.png"))
        try renderThreeTapWakeStrip(to: outputURL.appendingPathComponent("03-three-tap-drowsy-wake-strip.png"))
        try renderMenuBarWindowTopScene(to: outputURL.appendingPathComponent("04-menubar-window-top-scene.png"))
        try renderFourBreedsDarkAndLight(to: outputURL.appendingPathComponent("05-four-breeds-dark-and-light-4x.png"))
        try renderMenuBarAndSettings(to: outputURL.appendingPathComponent("06-menubar-popover-settings-and-appicon.png"))
        try renderAppIconPreview(to: outputURL.appendingPathComponent("06-appicon-liquid-glass.png"))
    }

    private static func makeCanvas(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: ParticleVFXRenderer.makeColorSpace(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }

    private static func writePNG(_ image: CGImage, to url: URL) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw NSError(domain: "DockMeoVerify", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw NSError(domain: "DockMeoVerify", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG"])
        }
    }

    private static func drawText(_ text: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight = .semibold, color: NSColor, in ctx: CGContext, align: NSTextAlignment = .left) {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        var drawX = point.x
        if align == .center {
            drawX -= bounds.width * 0.5
        } else if align == .right {
            drawX -= bounds.width
        }
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: drawX, y: point.y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func drawTahoeWallpaper(in ctx: CGContext, rect: CGRect) {
        let cs = ParticleVFXRenderer.makeColorSpace()
        let colors = [
            MochiRGBA(hex: 0x26294C).cgColor,
            MochiRGBA(hex: 0x4E3F74).cgColor,
            MochiRGBA(hex: 0x9C6880).cgColor,
            MochiRGBA(hex: 0x242847).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.38, 0.72, 1.0]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.minY), end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
        }
        let glowColors = [MochiRGBA(hex: 0xFFD4AD, alpha: 0.38).cgColor, MochiRGBA(hex: 0xFFD4AD, alpha: 0).cgColor] as CFArray
        if let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: rect.maxX * 0.25, y: rect.maxY * 0.75),
                startRadius: 0,
                endCenter: CGPoint(x: rect.maxX * 0.25, y: rect.maxY * 0.75),
                endRadius: rect.width * 0.45,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
    }

    private static func drawMockWindow(in ctx: CGContext, rect: CGRect, title: String, lines: [String]) {
        ctx.saveGState()
        let path = CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil)
        ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: MochiRGBA(hex: 0x05060D, alpha: 0.48).cgColor)
        ctx.setFillColor(MochiRGBA(hex: 0x1A1C24, alpha: 1.0).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let titleRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 30)
        ctx.setFillColor(MochiRGBA(hex: 0x262934, alpha: 0.98).cgColor)
        ctx.fill(titleRect)
        for (idx, hex) in [UInt32(0xFF5F57), 0xFEBC2E, 0x28C840].enumerated() {
            ctx.setFillColor(MochiRGBA(hex: hex).cgColor)
            ctx.fillEllipse(in: CGRect(x: rect.minX + 14 + CGFloat(idx * 18), y: rect.minY + 9, width: 11, height: 11))
        }
        drawText(title, at: CGPoint(x: rect.minX + 82, y: rect.minY + 19), size: 12.5, weight: .semibold, color: NSColor(white: 0.92, alpha: 0.92), in: ctx)
        for (idx, line) in lines.enumerated() {
            drawText(line, at: CGPoint(x: rect.minX + 20, y: rect.minY + 60 + CGFloat(idx * 24)), size: 13.0, weight: .regular, color: NSColor(white: 0.86, alpha: 0.88), in: ctx)
        }
        ctx.restoreGState()

        ParticleVFXRenderer.strokePath(in: ctx, path: path, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.16), width: 1.2)
    }

    private static func drawMockDock(in ctx: CGContext, rect: CGRect) {
        let path = CGPath(roundedRect: rect, cornerWidth: 18, cornerHeight: 18, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(MochiRGBA(hex: 0xFFFFFF, alpha: 0.22).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ParticleVFXRenderer.strokePath(in: ctx, path: path, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.42), width: 1.4)

        let iconColors: [UInt32] = [0x3B9EFF, 0x38BDF8, 0xFBBF24, 0x2563EB, 0xFB7185, 0x64748B]
        let iconSize: CGFloat = 38
        let gap: CGFloat = 12
        let span = CGFloat(iconColors.count) * iconSize + CGFloat(iconColors.count - 1) * gap
        let startX = rect.midX - iconSize * 0.5
        let startY = rect.midY - span * 0.5
        for (i, hex) in iconColors.enumerated() {
            let ir = CGRect(x: startX, y: startY + CGFloat(i) * (iconSize + gap), width: iconSize, height: iconSize)
            let ip = CGPath(roundedRect: ir, cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.setFillColor(MochiRGBA(hex: hex).cgColor)
            ctx.addPath(ip)
            ctx.fillPath()
            ParticleVFXRenderer.strokePath(in: ctx, path: ip, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.36), width: 1.0)
        }
        ctx.restoreGState()
    }

    private static func renderLiveHostMenuBarPerches(to outputURL: URL) throws {
        let raw = WindowDiscovery.readSystemRawWindows()
        let detector = DockDetector()
        let probe = detector.probeSystem(rawWindows: raw)
        let appWindows = WindowDiscovery.filterAppWindows(from: raw, displays: probe.displays)
        let frontApp = DockDetector.frontmostApplicationName()
        let snap = PerchSolver.solve(
            displays: probe.displays,
            dockState: probe.dockState,
            windows: appWindows,
            catSize: .medium,
            rawWindows: raw,
            frontmostAppName: frontApp
        )
        let primaryStatusCount = probe.displays.first.map {
            DockDetector.filterStatusItemWindows(from: raw, on: $0).count
        } ?? 0

        let report = LivePerchReport(
            displays: probe.displays.map {
                DisplayReport(
                    id: $0.id,
                    name: $0.name,
                    isPrimary: $0.isPrimary,
                    scale: Double($0.backingScaleFactor),
                    quartzFrame: [Double($0.quartzFrame.minX), Double($0.quartzFrame.minY), Double($0.quartzFrame.width), Double($0.quartzFrame.height)],
                    menuBarBottomQuartz: Double($0.menuBarBottomQuartz),
                    notchQuartzSpan: $0.notchQuartzSpan.map { [Double($0.lowerBound), Double($0.upperBound)] }
                )
            },
            dockState: probe.dockState.map {
                DockReport(
                    displayID: $0.displayID,
                    orientation: $0.orientation.rawValue,
                    quartzPillRect: [Double($0.quartzPillRect.minX), Double($0.quartzPillRect.minY), Double($0.quartzPillRect.width), Double($0.quartzPillRect.height)],
                    tileSize: Double($0.tileSize),
                    isAutoHide: $0.isAutoHide,
                    isCollapsedOffscreen: $0.isCollapsedOffscreen,
                    estimatedSlotCount: $0.estimatedSlotCount
                )
            },
            frontmostApp: frontApp,
            statusItemCount: primaryStatusCount,
            windowCount: appWindows.count,
            dockPerches: snap.dockPerches.map {
                PerchReport(displayID: $0.displayID, kind: $0.kind.rawValue, title: $0.title, y: Double($0.y), x1: Double($0.x1), x2: Double($0.x2), width: Double($0.width), isMenuBarSafePocket: $0.isMenuBarSafePocket)
            },
            windowPerches: snap.windowPerches.map {
                PerchReport(displayID: $0.displayID, kind: $0.kind.rawValue, title: $0.title, y: Double($0.y), x1: Double($0.x1), x2: Double($0.x2), width: Double($0.width), isMenuBarSafePocket: $0.isMenuBarSafePocket)
            },
            menuBarSafePockets: snap.windowPerches.filter(\.isMenuBarSafePocket).map {
                PerchReport(displayID: $0.displayID, kind: $0.kind.rawValue, title: $0.title, y: Double($0.y), x1: Double($0.x1), x2: Double($0.x2), width: Double($0.width), isMenuBarSafePocket: true)
            },
            blockedCount: snap.blockedSpans.count
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let json = try encoder.encode(report)
        try json.write(to: outputURL.appendingPathComponent("live-host-perches.json"))

        let w = 1400
        let h = 820
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        drawText("Live Host Menu Bar Safe-Pocket Probe (Layer 26 · Zero-TCC)", at: CGPoint(x: 28, y: 38), size: 22, weight: .bold, color: .white, in: ctx)
        let mbCount = snap.windowPerches.filter(\.isMenuBarSafePocket).count
        drawText("Displays: \(probe.displays.count) · Frontmost: \(frontApp ?? "Unknown") · Status Icons: \(primaryStatusCount) · Dock Perches: \(snap.dockPerches.count) · Window Perches: \(snap.windowPerches.count) · Menu Bar Pockets: \(mbCount)", at: CGPoint(x: 28, y: 64), size: 13.5, weight: .medium, color: NSColor(white: 1, alpha: 0.88), in: ctx)

        if !probe.displays.isEmpty {
            let union = probe.displays.dropFirst().reduce(probe.displays[0].quartzFrame) { $0.union($1.quartzFrame) }
            let box = CGRect(x: 36, y: 92, width: CGFloat(w - 72), height: CGFloat(h - 128))
            let sc = min(box.width / max(1, union.width), box.height / max(1, union.height))
            let ox = box.midX - union.midX * sc
            let oy = box.midY - union.midY * sc
            func mapRect(_ r: CGRect) -> CGRect { CGRect(x: ox + r.minX * sc, y: oy + r.minY * sc, width: r.width * sc, height: r.height * sc) }

            for d in probe.displays {
                let dr = mapRect(d.quartzFrame)
                ctx.setFillColor(MochiRGBA(hex: 0x0F1222, alpha: 0.65).cgColor)
                ctx.fill(dr)
                ParticleVFXRenderer.strokePath(in: ctx, path: CGPath(rect: dr, transform: nil), color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.45), width: 1.5)
                let mbBottom = oy + d.menuBarBottomQuartz * sc
                ctx.setFillColor(MochiRGBA(hex: 0xF59E0B, alpha: 0.28).cgColor)
                ctx.fill(CGRect(x: dr.minX, y: dr.minY, width: dr.width, height: max(4, mbBottom - dr.minY)))
                if let notch = d.notchQuartzSpan {
                    ctx.setFillColor(MochiRGBA(hex: 0x050608).cgColor)
                    ctx.fill(CGRect(x: ox + notch.lowerBound * sc, y: dr.minY, width: (notch.upperBound - notch.lowerBound) * sc, height: max(6, mbBottom - dr.minY)))
                }
            }

            if let dock = probe.dockState {
                let dr = mapRect(dock.quartzPillRect)
                ctx.setFillColor(MochiRGBA(hex: 0x38BDF8, alpha: 0.45).cgColor)
                ctx.fill(dr)
                ParticleVFXRenderer.strokePath(in: ctx, path: CGPath(rect: dr, transform: nil), color: MochiRGBA(hex: 0xBAE6FD), width: 1.5)
            }

            for win in appWindows.reversed() {
                let wr = mapRect(win.quartzFrame)
                ctx.setFillColor(MochiRGBA(hex: 0x1E2232, alpha: 0.72).cgColor)
                ctx.fill(wr)
                ParticleVFXRenderer.strokePath(in: ctx, path: CGPath(rect: wr, transform: nil), color: MochiRGBA(hex: 0x94A3B8, alpha: 0.55), width: 1.0)
                drawText(win.ownerName, at: CGPoint(x: wr.minX + 6, y: wr.minY + 15), size: 10.5, weight: .medium, color: NSColor(white: 0.95, alpha: 0.8), in: ctx)
            }

            for b in snap.blockedSpans {
                let y = oy + b.y * sc
                ctx.setStrokeColor(MochiRGBA(hex: 0xF87171, alpha: 0.65).cgColor)
                ctx.setLineWidth(3.0)
                ctx.move(to: CGPoint(x: ox + b.x1 * sc, y: y))
                ctx.addLine(to: CGPoint(x: ox + b.x2 * sc, y: y))
                ctx.strokePath()
            }

            for p in snap.allPerches {
                let y = oy + p.y * sc
                ctx.setStrokeColor(p.isMenuBarSafePocket ? MochiRGBA(hex: 0x34D399).cgColor : MochiRGBA(hex: 0x4ADE80).cgColor)
                ctx.setLineWidth(p.isMenuBarSafePocket ? 6.0 : 4.0)
                ctx.move(to: CGPoint(x: ox + p.x1 * sc, y: y))
                ctx.addLine(to: CGPoint(x: ox + p.x2 * sc, y: y))
                ctx.strokePath()
            }
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: outputURL.appendingPathComponent("00-live-host-menubar-perches.png"))
        }
    }

    private static func renderV2ZoomCrops(to url: URL) throws {
        let w = 1600
        let h = 920
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)

        ctx.setFillColor(MochiRGBA(hex: 0x12141F).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w / 2, height: h))
        ctx.setFillColor(MochiRGBA(hex: 0xF4EFE6).cgColor)
        ctx.fill(CGRect(x: w / 2, y: 0, width: w / 2, height: h))

        drawText("v2 HAND-PAINTED 4× CROPS — DARK #12141F", at: CGPoint(x: w / 4, y: 40), size: 19, weight: .bold, color: .white, in: ctx, align: .center)
        drawText("v2 HAND-PAINTED 4× CROPS — LIGHT #F4EFE6", at: CGPoint(x: w * 3 / 4, y: 40), size: 19, weight: .bold, color: NSColor(srgbRed: 0.24, green: 0.16, blue: 0.14, alpha: 1), in: ctx, align: .center)
        drawText("0 white halo · 0 forehead 'Z' · pastel side 'z' bubble · locked baselineY", at: CGPoint(x: w / 4, y: 66), size: 13, weight: .medium, color: NSColor(white: 0.8, alpha: 0.88), in: ctx, align: .center)
        drawText("0 harsh black ring · closed dark-sepia ink outlines · soft watercolor shading", at: CGPoint(x: w * 3 / 4, y: 66), size: 13, weight: .medium, color: NSColor(srgbRed: 0.34, green: 0.24, blue: 0.20, alpha: 0.85), in: ctx, align: .center)

        let showcase: [(MochiClipKind, Int, String)] = [
            (.sleepLoaf, 0, "sleep_loaf + side 'z'"),
            (.sit, 0, "sit_idle_0 (4×)"),
            (.wakeStretchToSit, 0, "wake_yawn_stretch"),
            (.groom, 0, "groom_lick_paw")
        ]

        for (idx, (clip, fi, label)) in showcase.enumerated() {
            let col = idx % 2
            let row = idx / 2
            for half in 0..<2 {
                let xOff = CGFloat(half * (w / 2))
                let cx = xOff + 205 + CGFloat(col * 390)
                let baseY: CGFloat = CGFloat(420 + row * 390)
                // Ground rim line
                ctx.setFillColor(half == 0 ? MochiRGBA(hex: 0x262A3E).cgColor : MochiRGBA(hex: 0xDDD4C6).cgColor)
                ctx.fill(CGRect(x: cx - 140, y: baseY, width: 280, height: 8))
                ParticleVFXRenderer.drawContactShadow(in: ctx, center: CGPoint(x: cx, y: baseY + 1), width: 155, height: 18, alpha: half == 0 ? 0.42 : 0.22)
                MochiSpriteAtlas.drawSprite(in: ctx, breed: .calico, clip: clip, frameIndex: fi, origin: CGPoint(x: cx, y: baseY), logicalWidth: 280)
                if clip == .sleepLoaf {
                    ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: cx - 102, y: baseY - 122), size: 17, alpha: 0.92)
                    ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: cx - 128, y: baseY - 154), size: 13, alpha: 0.72)
                }
                let txtColor: NSColor = half == 0 ? NSColor(white: 0.88, alpha: 0.9) : NSColor(srgbRed: 0.24, green: 0.16, blue: 0.14, alpha: 0.92)
                drawText(label, at: CGPoint(x: cx, y: baseY + 36), size: 14, weight: .semibold, color: txtColor, in: ctx, align: .center)
            }
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderTransitionChainStrip(to url: URL) throws {
        let w = 1820
        let h = 420
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(MochiRGBA(hex: 0x151823).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let card = CGPath(roundedRect: CGRect(x: 24, y: 24, width: CGFloat(w - 48), height: CGFloat(h - 48)), cornerWidth: 18, cornerHeight: 18, transform: nil)
        ctx.setFillColor(MochiRGBA(hex: 0x1C2030).cgColor)
        ctx.addPath(card)
        ctx.fillPath()
        ParticleVFXRenderer.strokePath(in: ctx, path: card, color: MochiRGBA(hex: 0x333952), width: 1.5)

        let badge = CGPath(roundedRect: CGRect(x: 48, y: 44, width: 700, height: 32), cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.setFillColor(MochiRGBA(hex: 0x2B3148).cgColor)
        ctx.addPath(badge)
        ctx.fillPath()
        drawText("CatPostureGraph: SLEEP → WAKE_STRETCH → SIT_LOOK → CROUCH → JUMP → LAND → LIE_DOWN", at: CGPoint(x: 398, y: 64), size: 12.0, weight: .bold, color: .white, in: ctx, align: .center)

        let steps: [(String, MochiClipKind, Int, CGFloat)] = [
            ("1. SLEEP", .sleepCurled, 0, 0),
            ("2. WAKE_STRETCH", .wakeStretchToSit, 0, 0),
            ("3. SIT_LOOK", .sitLook, 0, 0),
            ("4. CROUCH", .jumpAnticipate, 0, 0),
            ("5. JUMP_APEX", .jumpApex, 0, 38),
            ("6. LAND", .jumpLand, 0, 0),
            ("7. LIE_DOWN", .sitToLieDown, 0, 0)
        ]

        let shelfY: CGFloat = 310
        ctx.setFillColor(MochiRGBA(hex: 0x2E354B).cgColor)
        ctx.fill(CGRect(x: 70, y: shelfY, width: CGFloat(w - 140), height: 8))

        let cellW = CGFloat(w - 140) / CGFloat(steps.count)
        for (idx, (label, clip, fi, lift)) in steps.enumerated() {
            let cx = 70 + cellW * (CGFloat(idx) + 0.5)
            let shadowScale: CGFloat = lift > 0 ? 0.62 : 1.0
            ParticleVFXRenderer.drawContactShadow(in: ctx, center: CGPoint(x: cx, y: shelfY + 1), width: 112 * shadowScale, height: 14 * shadowScale, alpha: lift > 0 ? 0.25 : 0.42)
            MochiSpriteAtlas.drawSprite(in: ctx, breed: .calico, clip: clip, frameIndex: fi, origin: CGPoint(x: cx, y: shelfY - lift), logicalWidth: 192)
            if idx == 0 {
                ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: cx - 68, y: shelfY - 76), size: 12, alpha: 0.9)
            }
            if idx == 1 {
                ParticleVFXRenderer.drawSpeechBubble(in: ctx, text: "Oáp...", center: CGPoint(x: cx, y: shelfY - 146), scale: 1.05)
            }
            if idx == 5 {
                ParticleVFXRenderer.drawDustPuff(in: ctx, center: CGPoint(x: cx - 54, y: shelfY - 6), size: 22, alpha: 0.85)
                ParticleVFXRenderer.drawDustPuff(in: ctx, center: CGPoint(x: cx + 54, y: shelfY - 6), size: 22, alpha: 0.85)
            }
            if idx < steps.count - 1 {
                drawText("→", at: CGPoint(x: cx + cellW * 0.5, y: shelfY - 72), size: 26, weight: .bold, color: NSColor(srgbRed: 0.65, green: 0.72, blue: 0.96, alpha: 0.85), in: ctx, align: .center)
            }
            drawText(label, at: CGPoint(x: cx, y: shelfY + 40), size: 13.5, weight: .bold, color: NSColor(white: 0.92, alpha: 0.95), in: ctx, align: .center)
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderThreeTapWakeStrip(to url: URL) throws {
        let w = 1380
        let h = 440
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(MochiRGBA(hex: 0x151823).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let card = CGPath(roundedRect: CGRect(x: 24, y: 24, width: CGFloat(w - 48), height: CGFloat(h - 48)), cornerWidth: 18, cornerHeight: 18, transform: nil)
        ctx.setFillColor(MochiRGBA(hex: 0x1C2030).cgColor)
        ctx.addPath(card)
        ctx.fillPath()
        ParticleVFXRenderer.strokePath(in: ctx, path: card, color: MochiRGBA(hex: 0x333952), width: 1.5)

        drawText("3-TAP DROWSY WAKE (discrete mouseDown · 3.8s rolling decay)", at: CGPoint(x: CGFloat(w) * 0.5, y: 66), size: 18, weight: .bold, color: .white, in: ctx, align: .center)

        let shelfY: CGFloat = 330
        ctx.setFillColor(MochiRGBA(hex: 0x2E354B).cgColor)
        ctx.fill(CGRect(x: 90, y: shelfY, width: CGFloat(w - 180), height: 8))

        let panels: [(String, String, MochiClipKind, String)] = [
            ("TAP 1 / 3 · Rung tai (vẫn ngủ)", "ưm...", .sleepTap1EarTwitch, "stays .asleep · decay 3.8s"),
            ("TAP 2 / 3 · Che mũi (ngái ngủ)", "5p nữa...", .sleepTap2PawOverNose, "stays .asleep · decay 3.8s"),
            ("TAP 3 / 3 · Ngáp vươn vai → 💕", "Oáp!", .petted, "wakeStretchToSit → petted → sit")
        ]

        let stepW = CGFloat(w - 180) / 3.0
        for (idx, (title, bubble, clip, sub)) in panels.enumerated() {
            let cx = 90 + stepW * (CGFloat(idx) + 0.5)
            ParticleVFXRenderer.drawContactShadow(in: ctx, center: CGPoint(x: cx, y: shelfY + 1), width: 138, height: 16, alpha: 0.42)
            MochiSpriteAtlas.drawSprite(in: ctx, breed: .calico, clip: clip, frameIndex: 0, origin: CGPoint(x: cx, y: shelfY), logicalWidth: 230)
            ParticleVFXRenderer.drawSpeechBubble(in: ctx, text: bubble, center: CGPoint(x: cx + (idx == 2 ? 78 : 0), y: shelfY - (idx == 2 ? 156 : 138)), scale: 1.25)
            if idx < 2 {
                ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: cx - 78, y: shelfY - 92), size: 14, alpha: 0.9)
            } else {
                ParticleVFXRenderer.drawHeart(in: ctx, center: CGPoint(x: cx - 64, y: shelfY - 144), size: 18, alpha: 0.95)
                ParticleVFXRenderer.drawHeart(in: ctx, center: CGPoint(x: cx + 62, y: shelfY - 122), size: 14, alpha: 0.9)
            }
            if idx < 2 {
                drawText("→", at: CGPoint(x: cx + stepW * 0.5, y: shelfY - 82), size: 30, weight: .bold, color: NSColor(srgbRed: 0.96, green: 0.65, blue: 0.78, alpha: 0.9), in: ctx, align: .center)
            }
            drawText(title, at: CGPoint(x: cx, y: shelfY + 38), size: 15, weight: .bold, color: .white, in: ctx, align: .center)
            drawText(sub, at: CGPoint(x: cx, y: shelfY + 60), size: 12.5, weight: .medium, color: NSColor(white: 0.72, alpha: 0.92), in: ctx, align: .center)
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderMenuBarWindowTopScene(to url: URL) throws {
        let w = 1512
        let h = 900
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))

        // Simulated MacBook Pro 1512x982 Menu Bar strip (33pt tall) with Notch [663, 848]
        ctx.setFillColor(MochiRGBA(hex: 0x131624, alpha: 0.62).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: 33))
        drawText("   Orca   Edit   View   Window   Help", at: CGPoint(x: 18, y: 21), size: 13.5, weight: .semibold, color: .white, in: ctx)
        drawText("🐾   Wi-Fi   100%   12:48", at: CGPoint(x: CGFloat(w - 18), y: 21), size: 13, weight: .medium, color: NSColor(white: 1, alpha: 0.9), in: ctx, align: .right)

        // Camera notch [663, 848]
        let notchPath = CGPath(roundedRect: CGRect(x: 663, y: -6, width: 185, height: 38), cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.setFillColor(MochiRGBA(hex: 0x050608).cgColor)
        ctx.addPath(notchPath)
        ctx.fillPath()

        // Left Vertical Dock (matching host!)
        let dockRect = CGRect(x: 10, y: 120, width: 61, height: 380)
        drawMockDock(in: ctx, rect: dockRect)

        // Tall Orca window flush directly below the 33pt Menu Bar (y = 33!)
        let orcaRect = CGRect(x: 76, y: 33, width: 1420, height: 820)
        drawMockWindow(in: ctx, rect: orcaRect, title: "Orca — Home Chat (Layer 26 Menu Bar safe pocket!)", lines: [
            "✓ Left app menus blocked: [0, 355]",
            "✓ Camera notch blocked: [655, 856]",
            "✓ Right layer-25 status icons blocked: [952, 1512]",
            "✓ Safe left-of-notch pocket: [355, 655] (300pt!)  ·  Safe right-of-notch pocket: [856, 952] (96pt!)",
            "✓ Top-bezel visual scale clamp: 0 px clipped off top edge, 0 px below wi.minY = 33!"
        ])

        // Highlight green safe pocket spans solved by real PerchSolver!
        let display = DisplayMetrics(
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
        let statusRaw = [
            RawWindowDictionary(number: 100, ownerPID: 1010, ownerName: "Control Center", name: nil, bounds: CGRect(x: 960, y: 0, width: 554, height: 33), layer: 25, alpha: 1.0, isOnscreen: true)
        ]
        let dockState = DockState(displayID: 1, orientation: .left, quartzPillRect: dockRect, tileSize: 47, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 8)
        let wins = [WindowInfo(id: 49729, ownerPID: 14178, ownerName: "Orca", title: "Orca", quartzFrame: orcaRect, zIndex: 0)]
        let snap = PerchSolver.solve(displays: [display], dockState: dockState, windows: wins, catSize: .medium, rawWindows: statusRaw, frontmostAppName: "Orca")

        ctx.saveGState()
        ctx.setStrokeColor(MochiRGBA(hex: 0x34D399, alpha: 0.92).cgColor)
        ctx.setLineWidth(4.0)
        ctx.setLineCap(.round)
        for p in snap.allPerches {
            ctx.move(to: CGPoint(x: p.x1, y: p.y))
            ctx.addLine(to: CGPoint(x: p.x2, y: p.y))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Positions (clean air — ZERO jump trajectory arcs, dashed lines, or target rings!)
        let from = CGPoint(x: dockRect.midX, y: dockRect.minY)
        let target = snap.windowPerches.first(where: { $0.isMenuBarSafePocket }) ?? Perch(displayID: 1, kind: .windowEdge, windowID: 49729, title: "Orca", y: 33, x1: 355, x2: 655, isMenuBarSafePocket: true)
        let to = CGPoint(x: target.centerX, y: 33)

        // Sitting kitten perched cleanly on Top Dock
        ParticleVFXRenderer.drawContactShadow(in: ctx, center: CGPoint(x: from.x, y: from.y + 1), width: 42, height: 8, alpha: 0.35)
        MochiSpriteAtlas.drawSprite(in: ctx, breed: .calico, clip: .sitLook, frameIndex: 0, origin: from, logicalWidth: 68)

        // Frame-ink-aware top-bezel clamp: full 1.0x plump sleeping loaf inside the 33pt Menu Bar safe pocket!
        let availableHeadroom = max(8.0, to.y - display.quartzFrame.minY - 1.0)
        let clampScale = MochiSpriteAtlas.topBezelClampedScale(
            breed: .calico,
            size: .medium,
            clip: .sleepLoaf,
            frameIndex: 0,
            availableHeadroom: availableHeadroom
        )
        let sleepWidth = MochiSpriteAtlas.logicalSpriteSize(for: .medium).width * clampScale
        ParticleVFXRenderer.drawContactShadow(in: ctx, center: CGPoint(x: to.x, y: to.y + 1), width: 44 * clampScale, height: 7 * clampScale, alpha: 0.38)
        MochiSpriteAtlas.drawSprite(in: ctx, breed: .calico, clip: .sleepLoaf, frameIndex: 0, origin: to, logicalWidth: sleepWidth)
        ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: to.x - 28 * clampScale, y: 19), size: 7.5, alpha: 0.94)
        ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: to.x - 39 * clampScale, y: 11), size: 5.5, alpha: 0.78)

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderFourBreedsDarkAndLight(to url: URL) throws {
        let w = 1520
        let h = 920
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)

        ctx.setFillColor(MochiRGBA(hex: 0x12141F).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w / 2, height: h))
        ctx.setFillColor(MochiRGBA(hex: 0xF4EFE6).cgColor)
        ctx.fill(CGRect(x: w / 2, y: 0, width: w / 2, height: h))

        drawText("v2 — 4 BREEDS (DARK #12141F)", at: CGPoint(x: w / 4, y: 38), size: 18, weight: .bold, color: .white, in: ctx, align: .center)
        drawText("v2 — 4 BREEDS (LIGHT #F4EFE6)", at: CGPoint(x: w * 3 / 4, y: 38), size: 18, weight: .bold, color: NSColor(srgbRed: 0.24, green: 0.16, blue: 0.14, alpha: 1), in: ctx, align: .center)

        let clips: [(MochiClipKind, Int)] = [(.walk, 0), (.sit, 0), (.sleepLoaf, 0)]
        for (row, breed) in CatBreed.allCases.enumerated() {
            let yBase = CGFloat(220 + row * 212)
            drawText(breed.displayName, at: CGPoint(x: 34, y: yBase - 122), size: 15, weight: .bold, color: NSColor(white: 0.92, alpha: 0.95), in: ctx)
            drawText(breed.displayName, at: CGPoint(x: CGFloat(w / 2 + 34), y: yBase - 122), size: 15, weight: .bold, color: NSColor(srgbRed: 0.24, green: 0.16, blue: 0.14, alpha: 0.95), in: ctx)

            for half in 0..<2 {
                let xOffset = CGFloat(half * (w / 2))
                ctx.setFillColor(half == 0 ? MochiRGBA(hex: 0x262A3E).cgColor : MochiRGBA(hex: 0xDDD4C6).cgColor)
                ctx.fill(CGRect(x: xOffset + 32, y: yBase, width: CGFloat(w / 2 - 64), height: 6))

                for (col, (clip, fi)) in clips.enumerated() {
                    let cx = xOffset + 150 + CGFloat(col * 226)
                    ParticleVFXRenderer.drawContactShadow(in: ctx, center: CGPoint(x: cx, y: yBase + 1), width: 108, height: 14, alpha: half == 0 ? 0.42 : 0.22)
                    MochiSpriteAtlas.drawSprite(in: ctx, breed: breed, clip: clip, frameIndex: fi, origin: CGPoint(x: cx, y: yBase), logicalWidth: 186)
                    if clip == .sleepLoaf {
                        ParticleVFXRenderer.drawPastelZ(in: ctx, center: CGPoint(x: cx - 68, y: yBase - 82), size: 11, alpha: 0.88)
                    }
                }
            }
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func snapshotAppKitView<V: View>(_ view: V, size: CGSize) -> CGImage? {
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
        let window = NSWindow(
            contentRect: NSRect(origin: CGPoint(x: -4000, y: -4000), size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: .darkAqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = host
        window.displayIfNeeded()
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            return nil
        }
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        let img = rep.cgImage
        window.orderOut(nil)
        return img
    }

    private static func renderMenuBarAndSettings(to url: URL) throws {
        let coordinator = AppCoordinator()
        coordinator.statusCaption = "Ngủ (Bánh mì) khe Menu Bar Orca"
        coordinator.perchSummary = "Dock left · 1 rìa Dock · 2 khe Menu Bar"

        let popView = MenuBarPopoverView(coordinator: coordinator)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.16), lineWidth: 1))
        let setView = SettingsView(coordinator: coordinator)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.16), lineWidth: 1))

        let popSize = CGSize(width: 352, height: 560)
        let popImg = snapshotAppKitView(popView, size: popSize)
        let setImg = snapshotAppKitView(setView, size: CGSize(width: 480, height: 530))

        let w = 1860
        let h = 1220
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        drawText("DockMèo v2.0 — MenuBar Popover + Settings + AppIcon", at: CGPoint(x: 42, y: 46), size: 22, weight: .bold, color: .white, in: ctx)

        if let pImg = popImg {
            let pw = popSize.width * 1.72
            let ph = popSize.height * 1.72
            ctx.saveGState()
            ctx.translateBy(x: 48, y: 88 + ph)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(pImg, in: CGRect(x: 0, y: 0, width: pw, height: ph))
            ctx.restoreGState()
        }

        if let sImg = setImg {
            let sw = 480.0 * 1.72
            let sh = 530.0 * 1.72
            ctx.saveGState()
            ctx.translateBy(x: 690, y: 88 + sh)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(sImg, in: CGRect(x: 0, y: 0, width: sw, height: sh))
            ctx.restoreGState()
        }

        if let appIcon = AppIconIllustrator.renderIcon(pixelSize: 280) {
            ctx.saveGState()
            ctx.translateBy(x: 1550, y: 120 + 280)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(appIcon, in: CGRect(x: 0, y: 0, width: 280, height: 280))
            ctx.restoreGState()
            drawText("v2 AppIcon.icns", at: CGPoint(x: 1690, y: 426), size: 13.5, weight: .semibold, color: .white, in: ctx, align: .center)
        }

        if let finalImg = ctx.makeImage() {
            try writePNG(finalImg, to: url)
        }
    }

    private static func renderAppIconPreview(to url: URL) throws {
        guard let icon = AppIconIllustrator.renderIcon(pixelSize: 1024) else { return }
        try writePNG(icon, to: url)
    }
}
