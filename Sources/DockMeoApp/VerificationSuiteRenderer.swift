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
        let windowCount: Int
        let dockPerches: [PerchReport]
        let windowPerches: [PerchReport]
        let blockedCount: Int
    }

    private struct DisplayReport: Codable {
        let id: UInt32
        let name: String
        let isPrimary: Bool
        let scale: Double
        let quartzFrame: [Double]
        let menuBarBottomQuartz: Double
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
    }

    static func renderAll(to outputURL: URL) throws {
        try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

        try renderLiveHostPerches(to: outputURL)
        try renderBottomDockScene(to: outputURL.appendingPathComponent("01-bottom-dock-scene.png"))
        try renderVerticalDockParkourScene(to: outputURL.appendingPathComponent("02-vertical-dock-parkour-scene.png"))
        try renderFourBreedsDarkAndLight(to: outputURL.appendingPathComponent("03-style-a-4-breeds-dark-and-light.png"))
        try renderAnimationsSheetAndStrips(to: outputURL)
        try renderMenuBarAndSettings(to: outputURL.appendingPathComponent("05-menubar-popover-and-settings.png"))
        try renderAppIconPreview(to: outputURL.appendingPathComponent("06-appicon-liquid-glass.png"))
    }

    private static func makeCanvas(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: MochiVectorGouacheBrush.makeColorSpace(),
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
        let cs = MochiVectorGouacheBrush.makeColorSpace()
        let colors = [
            MochiRGBA(hex: 0x353E6E).cgColor,
            MochiRGBA(hex: 0x5E5285).cgColor,
            MochiRGBA(hex: 0xA87C86).cgColor,
            MochiRGBA(hex: 0x313659).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.38, 0.72, 1.0]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.minY), end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
        }
        let glowColors = [MochiRGBA(hex: 0xFFD4AD, alpha: 0.42).cgColor, MochiRGBA(hex: 0xFFD4AD, alpha: 0).cgColor] as CFArray
        if let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: rect.maxX * 0.78, y: rect.maxY * 0.42),
                startRadius: 0,
                endCenter: CGPoint(x: rect.maxX * 0.78, y: rect.maxY * 0.42),
                endRadius: rect.width * 0.42,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
    }

    private static func drawMockWindow(in ctx: CGContext, rect: CGRect, title: String, lines: [String]) {
        ctx.saveGState()
        let path = CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil)
        ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: MochiRGBA(hex: 0x05060D, alpha: 0.45).cgColor)
        ctx.setFillColor(MochiRGBA(hex: 0x1E2028, alpha: 1.0).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let titleRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 30)
        ctx.setFillColor(MochiRGBA(hex: 0x2B2E3A, alpha: 0.98).cgColor)
        ctx.fill(titleRect)
        for (idx, hex) in [UInt32(0xFF5F57), 0xFEBC2E, 0x28C840].enumerated() {
            ctx.setFillColor(MochiRGBA(hex: hex).cgColor)
            ctx.fillEllipse(in: CGRect(x: rect.minX + 14 + CGFloat(idx * 18), y: rect.minY + 9, width: 11, height: 11))
        }
        drawText(title, at: CGPoint(x: rect.midX, y: rect.minY + 19), size: 12.5, weight: .semibold, color: NSColor(white: 0.92, alpha: 0.9), in: ctx, align: .center)
        for (idx, line) in lines.enumerated() {
            drawText(line, at: CGPoint(x: rect.minX + 18, y: rect.minY + 56 + CGFloat(idx * 22)), size: 12.5, weight: .regular, color: NSColor(white: 0.85, alpha: 0.88), in: ctx)
        }
        ctx.restoreGState()

        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: path, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.16), width: 1.2)
    }

    private static func drawMockDock(in ctx: CGContext, rect: CGRect, vertical: Bool) {
        let path = CGPath(roundedRect: rect, cornerWidth: 18, cornerHeight: 18, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(MochiRGBA(hex: 0xFFFFFF, alpha: 0.22).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: path, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.42), width: 1.4)

        let iconColors: [UInt32] = [0x3B9EFF, 0x38BDF8, 0xFB7185, 0xFBBF24, 0x34D399, 0xA78BFA, 0x64748B, 0x94A3B8]
        let count = vertical ? 6 : 8
        let iconSize: CGFloat = vertical ? 38 : 44
        let gap: CGFloat = vertical ? 12 : 14
        let span = CGFloat(count) * iconSize + CGFloat(count - 1) * gap
        let startX = vertical ? (rect.midX - iconSize * 0.5) : (rect.midX - span * 0.5)
        let startY = vertical ? (rect.midY - span * 0.5) : (rect.midY - iconSize * 0.5)
        for i in 0..<count {
            let x = vertical ? startX : (startX + CGFloat(i) * (iconSize + gap))
            let y = vertical ? (startY + CGFloat(i) * (iconSize + gap)) : startY
            let ir = CGRect(x: x, y: y, width: iconSize, height: iconSize)
            let ip = CGPath(roundedRect: ir, cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.setFillColor(MochiRGBA(hex: iconColors[i % iconColors.count]).cgColor)
            ctx.addPath(ip)
            ctx.fillPath()
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: ip, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.35), width: 1.0)
        }
        ctx.restoreGState()
    }

    private static func drawMenuBar(in ctx: CGContext, width: CGFloat, height: CGFloat, caption: String) {
        ctx.setFillColor(MochiRGBA(hex: 0x161826, alpha: 0.52).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        drawText("   Finder   File   Edit   View   Window   Help", at: CGPoint(x: 16, y: 19), size: 12.5, weight: .semibold, color: .white, in: ctx)
        drawText(caption, at: CGPoint(x: width - 18, y: 19), size: 12, weight: .medium, color: NSColor(white: 1, alpha: 0.9), in: ctx, align: .right)
    }

    private static func renderLiveHostPerches(to outputURL: URL) throws {
        let raw = WindowDiscovery.readSystemRawWindows()
        let detector = DockDetector()
        let probe = detector.probeSystem(rawWindows: raw)
        let appWindows = WindowDiscovery.filterAppWindows(from: raw, displays: probe.displays)
        let snap = PerchSolver.solve(displays: probe.displays, dockState: probe.dockState, windows: appWindows, catSize: .medium)

        let report = LivePerchReport(
            displays: probe.displays.map {
                DisplayReport(
                    id: $0.id,
                    name: $0.name,
                    isPrimary: $0.isPrimary,
                    scale: Double($0.backingScaleFactor),
                    quartzFrame: [Double($0.quartzFrame.minX), Double($0.quartzFrame.minY), Double($0.quartzFrame.width), Double($0.quartzFrame.height)],
                    menuBarBottomQuartz: Double($0.menuBarBottomQuartz)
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
            windowCount: appWindows.count,
            dockPerches: snap.dockPerches.map {
                PerchReport(displayID: $0.displayID, kind: $0.kind.rawValue, title: $0.title, y: Double($0.y), x1: Double($0.x1), x2: Double($0.x2), width: Double($0.width))
            },
            windowPerches: snap.windowPerches.map {
                PerchReport(displayID: $0.displayID, kind: $0.kind.rawValue, title: $0.title, y: Double($0.y), x1: Double($0.x1), x2: Double($0.x2), width: Double($0.width))
            },
            blockedCount: snap.blockedSpans.count
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let json = try encoder.encode(report)
        try json.write(to: outputURL.appendingPathComponent("live-host-perches.json"))

        let w = 1280
        let h = 760
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        drawText("Live Host Perch Probe (Zero-TCC CGWindowList)", at: CGPoint(x: 28, y: 38), size: 22, weight: .bold, color: .white, in: ctx)
        drawText("Displays: \(probe.displays.count) · App Windows: \(appWindows.count) · Dock Perches: \(snap.dockPerches.count) · Window Perches: \(snap.windowPerches.count) · Blocked: \(snap.blockedSpans.count)", at: CGPoint(x: 28, y: 64), size: 13.5, weight: .medium, color: NSColor(white: 1, alpha: 0.85), in: ctx)

        if !probe.displays.isEmpty {
            let union = probe.displays.dropFirst().reduce(probe.displays[0].quartzFrame) { $0.union($1.quartzFrame) }
            let box = CGRect(x: 36, y: 92, width: CGFloat(w - 72), height: CGFloat(h - 128))
            let sx = box.width / max(1, union.width)
            let sy = box.height / max(1, union.height)
            let sc = min(sx, sy)
            let ox = box.midX - union.midX * sc
            let oy = box.midY - union.midY * sc
            func mapRect(_ r: CGRect) -> CGRect { CGRect(x: ox + r.minX * sc, y: oy + r.minY * sc, width: r.width * sc, height: r.height * sc) }

            for d in probe.displays {
                let dr = mapRect(d.quartzFrame)
                ctx.setFillColor(MochiRGBA(hex: 0x0F1222, alpha: 0.65).cgColor)
                ctx.fill(dr)
                MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: CGPath(rect: dr, transform: nil), color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.45), width: 1.5)
                let mbBottom = oy + d.menuBarBottomQuartz * sc
                ctx.setFillColor(MochiRGBA(hex: 0xF59E0B, alpha: 0.35).cgColor)
                ctx.fill(CGRect(x: dr.minX, y: dr.minY, width: dr.width, height: max(2, mbBottom - dr.minY)))
            }

            if let dock = probe.dockState {
                let dr = mapRect(dock.quartzPillRect)
                ctx.setFillColor(MochiRGBA(hex: 0x38BDF8, alpha: 0.42).cgColor)
                ctx.fill(dr)
                MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: CGPath(rect: dr, transform: nil), color: MochiRGBA(hex: 0xBAE6FD), width: 1.5)
            }

            for win in appWindows.reversed() {
                let wr = mapRect(win.quartzFrame)
                ctx.setFillColor(MochiRGBA(hex: 0x1E2232, alpha: 0.72).cgColor)
                ctx.fill(wr)
                MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: CGPath(rect: wr, transform: nil), color: MochiRGBA(hex: 0x94A3B8, alpha: 0.55), width: 1.0)
                drawText(win.ownerName, at: CGPoint(x: wr.minX + 6, y: wr.minY + 14), size: 10, weight: .medium, color: NSColor(white: 0.95, alpha: 0.8), in: ctx)
            }

            for p in snap.allPerches {
                let y = oy + p.y * sc
                ctx.setStrokeColor(MochiRGBA(hex: 0x4ADE80).cgColor)
                ctx.setLineWidth(3.5)
                ctx.move(to: CGPoint(x: ox + p.x1 * sc, y: y))
                ctx.addLine(to: CGPoint(x: ox + p.x2 * sc, y: y))
                ctx.strokePath()
            }

            for d in probe.displays {
                let dr = mapRect(d.quartzFrame)
                let label = "\(d.name) (\(Int(d.quartzFrame.width))×\(Int(d.quartzFrame.height)) @\(Int(d.backingScaleFactor))x)"
                let font = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: label, attributes: [.font: font]))
                let textW = ceil(CTLineGetBoundsWithOptions(line, .useOpticalBounds).width)
                let badgeRect = CGRect(x: dr.minX + 10, y: dr.maxY - 30, width: textW + 22, height: 22)
                let badgePath = CGPath(roundedRect: badgeRect, cornerWidth: 6, cornerHeight: 6, transform: nil)
                ctx.setFillColor(MochiRGBA(hex: 0x0B0E1A, alpha: 0.88).cgColor)
                ctx.addPath(badgePath)
                ctx.fillPath()
                MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: badgePath, color: MochiRGBA(hex: 0xFFFFFF, alpha: 0.25), width: 1.0)
                drawText(label, at: CGPoint(x: badgeRect.minX + 11, y: badgeRect.minY + 15), size: 11.5, weight: .semibold, color: .white, in: ctx)
            }
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: outputURL.appendingPathComponent("00-live-host-perches.png"))
        }
    }

    private static func renderBottomDockScene(to url: URL) throws {
        let w = 1280
        let h = 720
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        drawMenuBar(in: ctx, width: CGFloat(w), height: 28, caption: "DockMèo · Style A · Bottom Dock")

        drawMockWindow(in: ctx, rect: CGRect(x: 150, y: 112, width: 450, height: 300), title: "Code — CatStateMachine.swift", lines: [
            "enum SleepPose: CaseIterable {",
            "    case curled, loaf, belly",
            "}",
            "let snap = PerchSolver.solve(displays, dock, wins)"
        ])
        drawMockWindow(in: ctx, rect: CGRect(x: 660, y: 182, width: 460, height: 270), title: "Notes — DockMèo", lines: [
            "• Zero-TCC window edge detection",
            "• Bottom Dock patrol & firefly chase",
            "• 3 rotating sleep poses on Dock rim"
        ])

        let dockRect = CGRect(x: 340, y: 616, width: 600, height: 76)
        drawMockDock(in: ctx, rect: dockRect, vertical: false)

        // Walking cat on left of bottom Dock rim
        ctx.saveGState()
        ctx.translateBy(x: 470, y: dockRect.minY)
        ctx.scaleBy(x: 1.75, y: 1.75)
        MochiCatIllustrator.draw(in: ctx, breed: .calico, clip: .walk, frameIndex: 2, origin: .zero, includeBakedFX: false)
        ctx.restoreGState()

        // Sleeping curled cat on right of bottom Dock rim
        ctx.saveGState()
        ctx.translateBy(x: 785, y: dockRect.minY)
        ctx.scaleBy(x: 1.75, y: 1.75)
        MochiCatIllustrator.draw(in: ctx, breed: .calico, clip: .sleepCurled, frameIndex: 0, origin: .zero, includeBakedFX: true)
        ctx.restoreGState()

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderVerticalDockParkourScene(to url: URL) throws {
        let w = 1280
        let h = 720
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        drawMenuBar(in: ctx, width: CGFloat(w), height: 28, caption: "DockMèo · Vertical Dock Parkour")

        let dockRect = CGRect(x: 20, y: 206, width: 66, height: 376)
        drawMockDock(in: ctx, rect: dockRect, vertical: true)

        let notesRect = CGRect(x: 560, y: 368, width: 570, height: 240)
        drawMockWindow(in: ctx, rect: notesRect, title: "Notes", lines: [
            "• Nap on the Dock",
            "• Nap on the Notes window (open right half!)"
        ])
        let termRect = CGRect(x: 310, y: 266, width: 410, height: 230)
        drawMockWindow(in: ctx, rect: termRect, title: "Terminal", lines: [
            "hino@mac ~ % dockmeo --style A",
            "Zero-TCC perch solver active.",
            "Left half of Notes occluded -> safe right perch!"
        ])

        let display = DisplayMetrics(
            id: 1, name: "Demo", isPrimary: true, backingScaleFactor: 2,
            appKitFrame: CGRect(x: 0, y: 0, width: w, height: h),
            appKitVisibleFrame: CGRect(x: 90, y: 0, width: w - 90, height: h - 28),
            safeAreaTop: 28,
            quartzFrame: CGRect(x: 0, y: 0, width: w, height: h),
            menuBarBottomQuartz: 28
        )
        let dockState = DockState(displayID: 1, orientation: .left, quartzPillRect: dockRect, tileSize: 47, isAutoHide: false, isCollapsedOffscreen: false, estimatedSlotCount: 8)
        let wins = [
            WindowInfo(id: 1, ownerPID: 100, ownerName: "Terminal", quartzFrame: termRect, zIndex: 0),
            WindowInfo(id: 2, ownerPID: 101, ownerName: "Notes", quartzFrame: notesRect, zIndex: 1)
        ]
        let snap = PerchSolver.solve(displays: [display], dockState: dockState, windows: wins, catSize: .medium)

        // Subtle green valid perch lines proving strict y == wi.minY
        ctx.saveGState()
        ctx.setStrokeColor(MochiRGBA(hex: 0x4ADE80, alpha: 0.72).cgColor)
        ctx.setLineWidth(3.0)
        ctx.setLineCap(.round)
        for p in snap.allPerches {
            ctx.move(to: CGPoint(x: p.x1, y: p.y))
            ctx.addLine(to: CGPoint(x: p.x2, y: p.y))
        }
        ctx.strokePath()
        ctx.restoreGState()

        let from = CGPoint(x: dockRect.midX, y: dockRect.minY)
        let targetPerch = snap.windowPerches.first(where: { $0.windowID == 2 })
        let to = CGPoint(x: targetPerch?.centerX ?? 940, y: notesRect.minY)
        let traj = JumpTrajectory(from: from, to: to, arcHeight: 165, duration: 0.75, targetPerch: targetPerch ?? Perch(displayID: 1, kind: .windowEdge, windowID: 2, title: "Notes", y: notesRect.minY, x1: 734, x2: 1114))

            // Trajectory arc drawn strictly before sleeping cat
            ctx.saveGState()
            ctx.setStrokeColor(MochiRGBA(hex: 0xFFFFFF, alpha: 0.78).cgColor)
            ctx.setLineWidth(3.0)
            ctx.setLineDash(phase: 0, lengths: [10, 9])
            for i in 0...40 {
                let pt = traj.point(at: Double(i) / 40.0)
                let p = CGPoint(x: pt.x, y: pt.y - 24)
                if i == 0 { ctx.move(to: p) } else { ctx.addLine(to: p) }
            }
            ctx.strokePath()
            ctx.restoreGState()

        // Launch cat perched on rounded top dock
        ctx.saveGState()
        ctx.translateBy(x: from.x + 8, y: from.y)
        ctx.scaleBy(x: 1.55, y: 1.55)
        MochiCatIllustrator.draw(in: ctx, breed: .calico, clip: .jumpLaunch, frameIndex: 0, origin: .zero, includeBakedFX: false)
        ctx.restoreGState()

        // Sleeping curled cat strictly on top of open right half of Notes
        ctx.saveGState()
        ctx.translateBy(x: to.x, y: to.y)
        ctx.scaleBy(x: 1.75, y: 1.75)
        MochiCatIllustrator.draw(in: ctx, breed: .calico, clip: .sleepCurled, frameIndex: 0, origin: .zero, includeBakedFX: true)
        ctx.restoreGState()

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderFourBreedsDarkAndLight(to url: URL) throws {
        let w = 1360
        let h = 840
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)

        // Left half dark (#12141F), right half warm light (#F4EFE6)
        ctx.setFillColor(MochiRGBA(hex: 0x12141F).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w / 2, height: h))
        ctx.setFillColor(MochiRGBA(hex: 0xF4EFE6).cgColor)
        ctx.fill(CGRect(x: w / 2, y: 0, width: w / 2, height: h))

        drawText("STYLE A — 4 BREEDS (DARK #12141F)", at: CGPoint(x: w / 4, y: 38), size: 17, weight: .bold, color: .white, in: ctx, align: .center)
        drawText("STYLE A — 4 BREEDS (LIGHT #F4EFE6)", at: CGPoint(x: w * 3 / 4, y: 38), size: 17, weight: .bold, color: NSColor(calibratedRed: 0.24, green: 0.18, blue: 0.16, alpha: 1), in: ctx, align: .center)

        let clips: [MochiClipKind] = [.walk, .sit, .sleepCurled]
        for (row, breed) in CatBreed.allCases.enumerated() {
            let yBase = CGFloat(198 + row * 192)
            drawText(breed.displayName, at: CGPoint(x: 34, y: yBase - 102), size: 14, weight: .semibold, color: NSColor(white: 0.9, alpha: 0.9), in: ctx)
            drawText(breed.displayName, at: CGPoint(x: CGFloat(w / 2 + 34), y: yBase - 102), size: 14, weight: .semibold, color: NSColor(calibratedRed: 0.26, green: 0.19, blue: 0.17, alpha: 1), in: ctx)

            for half in 0..<2 {
                let xOffset = CGFloat(half * (w / 2))
                ctx.setFillColor(half == 0 ? MochiRGBA(hex: 0x262A3A).cgColor : MochiRGBA(hex: 0xDCD3C5).cgColor)
                ctx.fill(CGRect(x: xOffset + 28, y: yBase, width: CGFloat(w / 2 - 56), height: 6))

                for (col, clip) in clips.enumerated() {
                    let cx = xOffset + 145 + CGFloat(col * 195)
                    ctx.saveGState()
                    ctx.translateBy(x: cx, y: yBase)
                    ctx.scaleBy(x: 1.9, y: 1.9)
                    MochiCatIllustrator.draw(in: ctx, breed: breed, clip: clip, frameIndex: 0, origin: .zero, includeBakedFX: (clip == .sleepCurled))
                    ctx.restoreGState()
                }
            }
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: url)
        }
    }

    private static func renderAnimationsSheetAndStrips(to outputURL: URL) throws {
        let w = 1360
        let h = 920
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(MochiRGBA(hex: 0x151822).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let rows: [(String, [(MochiClipKind, Int)])] = [
            ("SLEEP (3 POSES)", [(.sleepCurled, 0), (.sleepLoaf, 0), (.sleepBelly, 0)]),
            ("WALK & TROT", [(.walk, 0), (.walk, 2), (.walk, 4), (.run, 2)]),
            ("SIT & LICK FUR", [(.sit, 0), (.groom, 2), (.groom, 5), (.groom, 6)]),
            ("JUMP ARC", [(.jumpAnticipate, 0), (.jumpLaunch, 0), (.jumpApex, 0), (.jumpLand, 0)])
        ]

        for (rIdx, (title, cells)) in rows.enumerated() {
            let panelRect = CGRect(x: 34, y: CGFloat(28 + rIdx * 222), width: CGFloat(w - 68), height: 198)
            let pPath = CGPath(roundedRect: panelRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
            ctx.setFillColor(MochiRGBA(hex: 0x1E2230).cgColor)
            ctx.addPath(pPath)
            ctx.fillPath()
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: pPath, color: MochiRGBA(hex: 0x353B52), width: 1.4)

            let badge = CGPath(roundedRect: CGRect(x: panelRect.minX + 18, y: panelRect.minY + 14, width: 170, height: 28), cornerWidth: 14, cornerHeight: 14, transform: nil)
            ctx.setFillColor(MochiRGBA(hex: 0x2F3549).cgColor)
            ctx.addPath(badge)
            ctx.fillPath()
            drawText(title, at: CGPoint(x: panelRect.minX + 103, y: panelRect.minY + 33), size: 12.5, weight: .bold, color: NSColor(white: 0.94, alpha: 1), in: ctx, align: .center)

            let shelfY = panelRect.maxY - 26
            ctx.setFillColor(MochiRGBA(hex: 0x343B4F).cgColor)
            ctx.fill(CGRect(x: panelRect.minX + 130, y: shelfY, width: panelRect.width - 260, height: 8))

            let stepX = (panelRect.width - 300) / CGFloat(max(1, cells.count))
            for (cIdx, (clip, frame)) in cells.enumerated() {
                let cx = panelRect.minX + 150 + stepX * (CGFloat(cIdx) + 0.5)
                ctx.saveGState()
                ctx.translateBy(x: cx, y: shelfY)
                ctx.scaleBy(x: 2.25, y: 2.25)
                MochiCatIllustrator.draw(in: ctx, breed: .calico, clip: clip, frameIndex: frame, origin: .zero, includeBakedFX: true)
                ctx.restoreGState()
            }
        }

        if let img = ctx.makeImage() {
            try writePNG(img, to: outputURL.appendingPathComponent("04-style-a-7-animations-sheet.png"))
        }

        // Individual frame strips
        let strips: [(String, [(MochiClipKind, Int)])] = [
            ("clip-01-sleep-curled.png", (0..<8).map { (.sleepCurled, $0) }),
            ("clip-02-sleep-loaf.png", (0..<8).map { (.sleepLoaf, $0) }),
            ("clip-03-sleep-belly.png", (0..<8).map { (.sleepBelly, $0) }),
            ("clip-04-walk-run.png", (0..<4).map { (.walk, $0 * 2) } + (0..<4).map { (.run, $0 * 2) }),
            ("clip-05-sit.png", (0..<6).map { (.sit, $0) }),
            ("clip-06-groom.png", (0..<8).map { (.groom, $0) }),
            ("clip-07-jump-arc.png", [(.jumpAnticipate, 0), (.jumpLaunch, 0), (.jumpApex, 0), (.jumpDescent, 0), (.jumpLand, 0)]),
            ("clip-08-petted-startled.png", (0..<4).map { (.petted, $0) } + [(.startled, 0)])
        ]

        for (fileName, frames) in strips {
            let cellW = 160
            let sh = 176
            let sw = max(320, frames.count * cellW + 40)
            guard let sctx = makeCanvas(width: sw, height: sh) else { continue }
            sctx.translateBy(x: 0, y: CGFloat(sh))
            sctx.scaleBy(x: 1, y: -1)
            sctx.setFillColor(MochiRGBA(hex: 0x181B26).cgColor)
            sctx.fill(CGRect(x: 0, y: 0, width: sw, height: sh))
            sctx.setFillColor(MochiRGBA(hex: 0x3A4158).cgColor)
            sctx.fill(CGRect(x: 20, y: sh - 26, width: sw - 40, height: 5))
            for (idx, (clip, fi)) in frames.enumerated() {
                let cx = CGFloat(20 + idx * cellW + cellW / 2)
                sctx.saveGState()
                sctx.translateBy(x: cx, y: CGFloat(sh - 26))
                sctx.scaleBy(x: 1.85, y: 1.85)
                MochiCatIllustrator.draw(in: sctx, breed: .calico, clip: clip, frameIndex: fi, origin: .zero, includeBakedFX: true)
                sctx.restoreGState()
                drawText("\(clip.rawValue)#\(fi)", at: CGPoint(x: cx, y: 18), size: 10, weight: .medium, color: NSColor(white: 0.78, alpha: 1), in: sctx, align: .center)
            }
            if let simg = sctx.makeImage() {
                try writePNG(simg, to: outputURL.appendingPathComponent(fileName))
            }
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
        coordinator.statusCaption = "Ngủ (Cuộn tròn) trên Notes"
        coordinator.perchSummary = "Dock left · 1 rìa Dock · 2 rìa Window"

        let popView = MenuBarPopoverView(coordinator: coordinator)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.16), lineWidth: 1))
        let setView = SettingsView(coordinator: coordinator)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.16), lineWidth: 1))

        let popSize = CGSize(width: 352, height: 530)
        let popImg = snapshotAppKitView(popView, size: popSize)
        let setImg = snapshotAppKitView(setView, size: CGSize(width: 480, height: 530))

        let w = 1780
        let h = 1180
        guard let ctx = makeCanvas(width: w, height: h) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        drawTahoeWallpaper(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        drawText("MenuBar Popover + Settings Window + Template Icon", at: CGPoint(x: 42, y: 46), size: 22, weight: .bold, color: .white, in: ctx)

        if let pImg = popImg {
            let pw = popSize.width * 1.80
            let ph = popSize.height * 1.80
            ctx.saveGState()
            ctx.translateBy(x: 56, y: 88 + ph)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(pImg, in: CGRect(x: 0, y: 0, width: pw, height: ph))
            ctx.restoreGState()
        }

        if let sImg = setImg {
            let sw = 480.0 * 1.80
            let sh = 530.0 * 1.80
            ctx.saveGState()
            ctx.translateBy(x: 740, y: 88 + sh)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(sImg, in: CGRect(x: 0, y: 0, width: sw, height: sh))
            ctx.restoreGState()
        }

        // Compact dark + light menu bar strip proving isTemplate Mochi cat icon readability
        let templateIcon = MochiCatIllustrator.makeMenuBarTemplateImage(pointSize: 22)
        let stripY: CGFloat = 1074
        let stripW: CGFloat = 380
        let stripH: CGFloat = 46
        for (idx, isDark) in [true, false].enumerated() {
            let sx = CGFloat(56 + idx * 410)
            let sRect = CGRect(x: sx, y: stripY, width: stripW, height: stripH)
            let sPath = CGPath(roundedRect: sRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.setFillColor(isDark ? MochiRGBA(hex: 0x1D1F28, alpha: 0.94).cgColor : MochiRGBA(hex: 0xF3F4F8, alpha: 0.96).cgColor)
            ctx.addPath(sPath)
            ctx.fillPath()
            MochiVectorGouacheBrush.strokeCalligraphy(in: ctx, path: sPath, color: MochiRGBA(hex: isDark ? 0xFFFFFF : 0x000000, alpha: 0.18), width: 1.0)
            let fg: NSColor = isDark ? .white : NSColor(calibratedWhite: 0.12, alpha: 1.0)
            let labelText = isDark ? "Dark Menu Bar · Template Icon" : "Light Menu Bar · Template Icon"
            drawText(labelText, at: CGPoint(x: sx + 16, y: stripY + 28), size: 12.5, weight: .semibold, color: fg, in: ctx)

            let tinted = NSImage(size: NSSize(width: 24, height: 24), flipped: false) { r in
                guard let nsCtx = NSGraphicsContext.current?.cgContext else { return false }
                templateIcon.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1.0)
                nsCtx.setBlendMode(.sourceIn)
                fg.setFill()
                nsCtx.fill(r)
                return true
            }
            if let tCG = tinted.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                ctx.saveGState()
                ctx.translateBy(x: sx + stripW - 44, y: stripY + 11 + 24)
                ctx.scaleBy(x: 1, y: -1)
                ctx.draw(tCG, in: CGRect(x: 0, y: 0, width: 24, height: 24))
                ctx.restoreGState()
            }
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
