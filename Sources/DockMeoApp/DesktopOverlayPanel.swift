import AppKit
import CoreGraphics
import DockMeoCore
import QuartzCore

@MainActor
final class OverlayInteractiveView: NSView {
    var onTapCat: (() -> Void)?
    var onStrokeCat: (() -> Void)?
    var onContextMenu: ((NSEvent) -> Void)?
    var currentHitRectLocal: CGRect = .zero

    override var isFlipped: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        if currentHitRectLocal.contains(local) {
            return self
        }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        onTapCat?()
    }

    override func mouseDragged(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        if currentHitRectLocal.insetBy(dx: -8, dy: -8).contains(local) {
            onStrokeCat?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onContextMenu?(event)
    }
}

@MainActor
final class DesktopOverlayPanel: NSPanel {
    let displayID: UInt32
    let overlayView: OverlayInteractiveView
    let rootLayer: CALayer
    let debugGreenLayer: CAShapeLayer
    let debugHeadroomLayer: CAShapeLayer
    let debugBlockedLayer: CAShapeLayer
    let debugTrafficLayer: CAShapeLayer
    let fireflyHaloLayer: CAShapeLayer
    let fireflyCoreLayer: CAShapeLayer
    let groundShadowLayer: CALayer
    let catLayer: CALayer
    let speechBubbleLayer: CALayer

    private var particleLayers: [UInt64: CALayer] = [:]
    private var displayMetrics: DisplayMetrics
    private var primaryScreenHeight: CGFloat
    private var lastDebugPerchSnapshot: PerchSnapshot?
    private var lastDebugVisible: Bool?
    private var lastSpriteKey: String?
    private var lastBubbleText: String?
    private var lastRenderSignature: String?

    init(display: DisplayMetrics, primaryScreenHeight: CGFloat) {
        self.displayID = display.id
        self.displayMetrics = display
        self.primaryScreenHeight = primaryScreenHeight

        self.overlayView = OverlayInteractiveView(frame: NSRect(origin: .zero, size: display.appKitFrame.size))
        self.rootLayer = CALayer()
        self.debugGreenLayer = CAShapeLayer()
        self.debugHeadroomLayer = CAShapeLayer()
        self.debugBlockedLayer = CAShapeLayer()
        self.debugTrafficLayer = CAShapeLayer()
        self.fireflyHaloLayer = CAShapeLayer()
        self.fireflyCoreLayer = CAShapeLayer()
        self.groundShadowLayer = CALayer()
        self.catLayer = CALayer()
        self.speechBubbleLayer = CALayer()

        super.init(
            contentRect: display.appKitFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Layer 26 (statusBar + 1): floats cleanly above macOS Menu Bar strip while staying 100% click-through outside cat hit-box.
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        ignoresMouseEvents = true
        isMovable = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]

        overlayView.wantsLayer = true
        overlayView.layer = rootLayer
        overlayView.autoresizingMask = [.width, .height]
        contentView = overlayView

        rootLayer.backgroundColor = CGColor.clear
        rootLayer.contentsScale = display.backingScaleFactor
        configureLayers()
    }

    private func configureLayers() {
        debugHeadroomLayer.fillColor = NSColor(srgbRed: 0.29, green: 0.87, blue: 0.50, alpha: 0.08).cgColor
        debugHeadroomLayer.strokeColor = NSColor(srgbRed: 0.29, green: 0.87, blue: 0.50, alpha: 0.28).cgColor
        debugHeadroomLayer.lineWidth = 1.0

        debugBlockedLayer.fillColor = NSColor(srgbRed: 0.97, green: 0.44, blue: 0.44, alpha: 0.24).cgColor
        debugBlockedLayer.strokeColor = NSColor(srgbRed: 0.97, green: 0.44, blue: 0.44, alpha: 0.72).cgColor
        debugBlockedLayer.lineWidth = 1.2
        debugBlockedLayer.lineDashPattern = [4, 3]

        debugTrafficLayer.strokeColor = NSColor(srgbRed: 0.98, green: 0.75, blue: 0.14, alpha: 0.65).cgColor
        debugTrafficLayer.fillColor = nil
        debugTrafficLayer.lineWidth = 2.0
        debugTrafficLayer.lineDashPattern = [3, 3]

        debugGreenLayer.strokeColor = NSColor(srgbRed: 0.29, green: 0.87, blue: 0.50, alpha: 0.95).cgColor
        debugGreenLayer.fillColor = nil
        debugGreenLayer.lineWidth = 3.0
        debugGreenLayer.lineCap = .round

        fireflyHaloLayer.fillColor = NSColor(srgbRed: 0.99, green: 0.88, blue: 0.28, alpha: 0.35).cgColor
        fireflyHaloLayer.isHidden = true
        fireflyCoreLayer.fillColor = NSColor(srgbRed: 1.0, green: 0.99, blue: 0.92, alpha: 1.0).cgColor
        fireflyCoreLayer.isHidden = true

        groundShadowLayer.isHidden = true
        catLayer.contentsGravity = .resizeAspect
        catLayer.isHidden = true
        speechBubbleLayer.isHidden = true

        rootLayer.addSublayer(debugHeadroomLayer)
        rootLayer.addSublayer(debugBlockedLayer)
        rootLayer.addSublayer(debugTrafficLayer)
        rootLayer.addSublayer(debugGreenLayer)
        rootLayer.addSublayer(fireflyHaloLayer)
        rootLayer.addSublayer(fireflyCoreLayer)
        rootLayer.addSublayer(groundShadowLayer)
        rootLayer.addSublayer(catLayer)
        rootLayer.addSublayer(speechBubbleLayer)
    }

    func updateDisplay(_ display: DisplayMetrics, primaryScreenHeight: CGFloat) {
        self.displayMetrics = display
        self.primaryScreenHeight = primaryScreenHeight
        if frame != display.appKitFrame {
            setFrame(display.appKitFrame, display: false)
        }
        rootLayer.contentsScale = display.backingScaleFactor
    }

    func hitRectInGlobalAppKit(displayID catDisplayID: UInt32, position: CGPoint, state: CatActivityState, size: CatSize) -> CGRect {
        guard catDisplayID == displayID, state != .tuckedOffscreen else {
            return .zero
        }
        let converter = CoordinateConverter(primaryScreenHeight: primaryScreenHeight)
        let local = converter.quartzToDisplayLocal(point: position, in: displayMetrics)
        let box = size.hitBoxSize
        let headroom = max(12.0, position.y - displayMetrics.quartzFrame.minY - 1.0)
        let effectiveH = min(box.height, headroom)
        let localRect = CGRect(
            x: local.x - box.width * 0.5,
            y: local.y,
            width: box.width,
            height: effectiveH
        )
        overlayView.currentHitRectLocal = localRect
        return localRect.offsetBy(dx: displayMetrics.appKitFrame.minX, dy: displayMetrics.appKitFrame.minY)
    }

    func render(
        catSnapshot: CatSnapshot,
        perchSnapshot: PerchSnapshot,
        breed: CatBreed,
        size: CatSize,
        showDebug: Bool,
        isHiddenByUser: Bool,
        reduceMotion: Bool
    ) {
        let clip = MochiClipKind.clip(for: catSnapshot.state)
        let bubbleSig = catSnapshot.speechBubble.map { "\($0.text):\(Int(($0.age * 20).rounded()))" } ?? ""
        let particleSig = catSnapshot.particles.map { "\($0.id):\(Int(($0.x * 2).rounded())):\(Int(($0.y * 2).rounded())):\(Int(($0.age * 20).rounded()))" }.joined(separator: ",")
        let debugSig = showDebug ? "\(perchSnapshot.allPerches.count):\(perchSnapshot.blockedSpans.count):\(perchSnapshot.trafficLights.count)" : "0"
        let renderSig = "\(isHiddenByUser)|\(breed.rawValue)|\(size.rawValue)|\(clip.rawValue)|\(catSnapshot.frameIndex)|\(Int((catSnapshot.position.x * 4).rounded()))|\(Int((catSnapshot.position.y * 4).rounded()))|\(Int((catSnapshot.groundY * 4).rounded()))|\(Int(catSnapshot.facing))|\(Int((catSnapshot.squashX * 100).rounded()))|\(Int((catSnapshot.squashY * 100).rounded()))|\(Int((catSnapshot.rotation * 100).rounded()))|\(catSnapshot.firefly.isActive ? Int((catSnapshot.firefly.phase * 10).rounded()) : -1)|\(bubbleSig)|\(particleSig)|\(debugSig)|\(reduceMotion)"
        if renderSig == lastRenderSignature && lastDebugVisible == (showDebug && !isHiddenByUser) && lastDebugPerchSnapshot == perchSnapshot {
            return
        }
        lastRenderSignature = renderSig

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let converter = CoordinateConverter(primaryScreenHeight: primaryScreenHeight)
        let scale = displayMetrics.backingScaleFactor

        updateDebugLayers(perchSnapshot: perchSnapshot, converter: converter, showDebug: showDebug && !isHiddenByUser, catHeight: size.catHeight)

        guard !isHiddenByUser, catSnapshot.displayID == displayID, catSnapshot.state != .tuckedOffscreen else {
            catLayer.isHidden = true
            groundShadowLayer.isHidden = true
            speechBubbleLayer.isHidden = true
            fireflyHaloLayer.isHidden = true
            fireflyCoreLayer.isHidden = true
            overlayView.currentHitRectLocal = .zero
            clearUnusedParticles(keep: [])
            return
        }

        // Firefly
        if catSnapshot.firefly.isActive && catSnapshot.firefly.displayID == displayID {
            let fp = converter.quartzToDisplayLocal(point: CGPoint(x: catSnapshot.firefly.x, y: catSnapshot.firefly.y), in: displayMetrics)
            let pulse = CGFloat(0.75 + 0.25 * sin(catSnapshot.firefly.phase * 2.2))
            let hr = 12 * pulse
            fireflyHaloLayer.path = CGPath(ellipseIn: CGRect(x: fp.x - hr, y: fp.y - hr, width: hr * 2, height: hr * 2), transform: nil)
            fireflyCoreLayer.path = CGPath(ellipseIn: CGRect(x: fp.x - 2.8, y: fp.y - 2.8, width: 5.6, height: 5.6), transform: nil)
            fireflyHaloLayer.isHidden = false
            fireflyCoreLayer.isHidden = false
        } else {
            fireflyHaloLayer.isHidden = true
            fireflyCoreLayer.isHidden = true
        }

        // Cat sprite
        let spriteKey = "\(breed.rawValue):\(clip.rawValue):\(catSnapshot.frameIndex)"
        if spriteKey != lastSpriteKey {
            lastSpriteKey = spriteKey
            catLayer.contents = MochiSpriteAtlas.shared.image(
                breed: breed,
                size: size,
                scale: scale,
                clip: clip,
                frameIndex: catSnapshot.frameIndex
            )
            catLayer.contentsScale = scale
        }

        let localPos = converter.quartzToDisplayLocal(point: catSnapshot.position, in: displayMetrics)
        let baseSpriteSize = MochiSpriteAtlas.logicalSpriteSize(for: size)
        let inkRatio = MochiSpriteAtlas.shared.inkHeightAboveBaselineRatio(
            breed: breed,
            frameName: clip.frameName(at: catSnapshot.frameIndex)
        )
        let unscaledVisualHeight = baseSpriteSize.height * inkRatio

        // Frame-ink-aware top-bezel dynamic scale clamp (1.0x plump sleep poses in 33pt Menu Bar pocket!).
        let availableHeadroom = max(8.0, catSnapshot.position.y - displayMetrics.quartzFrame.minY - 1.0)
        let topClampScale = MochiSpriteAtlas.topBezelClampedScale(
            breed: breed,
            size: size,
            clip: clip,
            frameIndex: catSnapshot.frameIndex,
            availableHeadroom: availableHeadroom
        )

        let effectiveSpriteSize = CGSize(
            width: baseSpriteSize.width * topClampScale,
            height: baseSpriteSize.height * topClampScale
        )
        let baselineFromBottom = MochiSpriteAtlas.logicalBaselineFromBottom(for: size) * topClampScale
        let anchorY = baselineFromBottom / max(1.0, effectiveSpriteSize.height)

        // Dynamic soft oval contact shadow pinned to groundY (shrinks & fades while airborne).
        let airHeight = max(0, catSnapshot.groundY - catSnapshot.position.y)
        let shadowFactor = max(0.28, 1.0 - airHeight / 140.0)
        let shadowW = (clip == .sleepBelly ? 44.0 : 38.0) * size.scale * topClampScale * shadowFactor
        let shadowH = 7.5 * size.scale * topClampScale * shadowFactor
        let shadowPos = converter.quartzToDisplayLocal(
            point: CGPoint(x: catSnapshot.position.x, y: catSnapshot.groundY),
            in: displayMetrics
        )
        groundShadowLayer.bounds = CGRect(x: 0, y: 0, width: shadowW + 8, height: shadowH + 6)
        groundShadowLayer.position = shadowPos
        groundShadowLayer.contentsScale = scale
        if groundShadowLayer.contents == nil {
            groundShadowLayer.contents = makeContactShadowImage(width: 96, height: 24)
        }
        groundShadowLayer.opacity = Float(0.36 * shadowFactor)
        groundShadowLayer.isHidden = false

        catLayer.bounds = CGRect(origin: .zero, size: effectiveSpriteSize)
        catLayer.anchorPoint = CGPoint(x: 0.5, y: anchorY)
        catLayer.position = localPos
        catLayer.isHidden = false

        var transform = CATransform3DIdentity
        if !reduceMotion {
            transform = CATransform3DRotate(transform, -catSnapshot.rotation, 0, 0, 1)
        }
        let sx = catSnapshot.facing * (reduceMotion ? 1.0 : catSnapshot.squashX)
        let sy = reduceMotion ? 1.0 : catSnapshot.squashY
        transform = CATransform3DScale(transform, sx, sy, 1.0)
        catLayer.transform = transform

        // Hit-box strictly around cat body above baselineY, clamped within top bezel.
        let box = size.hitBoxSize
        let effBoxW = box.width * topClampScale
        let effBoxH = min(box.height * topClampScale, max(14.0, availableHeadroom - 1.0))
        overlayView.currentHitRectLocal = CGRect(
            x: localPos.x - effBoxW * 0.5,
            y: localPos.y,
            width: effBoxW,
            height: effBoxH
        )

        // Speech bubble ("ưm...", "5p nữa...", "Oáp...")
        if let bubble = catSnapshot.speechBubble {
            if lastBubbleText != bubble.text {
                lastBubbleText = bubble.text
                speechBubbleLayer.contents = makeSpeechBubbleImage(text: bubble.text, scale: scale)
                let bSize = speechBubbleLayer.contents.map { CGSize(width: CGFloat(($0 as! CGImage).width) / scale, height: CGFloat(($0 as! CGImage).height) / scale) } ?? CGSize(width: 68, height: 28)
                speechBubbleLayer.bounds = CGRect(origin: .zero, size: bSize)
                speechBubbleLayer.contentsScale = scale
            }
            let alpha = Float(max(0, min(1, (bubble.lifetime - bubble.age) / 0.35)))
            let bubbleYOffset = unscaledVisualHeight * topClampScale + 14.0
            let qBubbleY = catSnapshot.position.y - bubbleYOffset
            let useSidePlacement = qBubbleY < displayMetrics.quartzFrame.minY + 14.0
            let bPoint = useSidePlacement
                ? CGPoint(
                    x: catSnapshot.position.x + (effBoxW * 0.65 + 26.0) * (catSnapshot.position.x > displayMetrics.quartzFrame.midX ? -1 : 1),
                    y: max(displayMetrics.quartzFrame.minY + 14.0, catSnapshot.position.y - 14.0)
                )
                : CGPoint(x: catSnapshot.position.x, y: qBubbleY)
            speechBubbleLayer.position = converter.quartzToDisplayLocal(point: bPoint, in: displayMetrics)
            speechBubbleLayer.opacity = alpha
            speechBubbleLayer.isHidden = false
        } else {
            speechBubbleLayer.isHidden = true
            lastBubbleText = nil
        }

        // Particles (clamped clear of top screen bezel)
        var keepIDs = Set<UInt64>()
        for particle in catSnapshot.particles {
            keepIDs.insert(particle.id)
            let layer = particleLayers[particle.id] ?? makeParticleLayer(for: particle)
            let clampedY = max(displayMetrics.quartzFrame.minY + 6.0, particle.y)
            let pLocal = converter.quartzToDisplayLocal(point: CGPoint(x: particle.x, y: clampedY), in: displayMetrics)
            let progress = particle.age / max(0.01, particle.lifetime)
            let alpha = Float(max(0, min(1, 1.0 - progress)))
            layer.position = pLocal
            layer.opacity = alpha
            if layer.superlayer == nil {
                rootLayer.addSublayer(layer)
                particleLayers[particle.id] = layer
            }
        }
        clearUnusedParticles(keep: keepIDs)
    }

    private func makeContactShadowImage(width: Int, height: Int) -> CGImage? {
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: ParticleVFXRenderer.makeColorSpace(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ParticleVFXRenderer.drawContactShadow(
            in: ctx,
            center: CGPoint(x: CGFloat(width) * 0.5, y: CGFloat(height) * 0.5),
            width: CGFloat(width) * 0.92,
            height: CGFloat(height) * 0.85,
            alpha: 0.52
        )
        return ctx.makeImage()
    }

    private func makeSpeechBubbleImage(text: String, scale: CGFloat) -> CGImage? {
        let logicalW: CGFloat = max(68, CGFloat(text.count) * 9.0 + 30.0)
        let logicalH: CGFloat = 34
        let pxW = Int((logicalW * scale).rounded())
        let pxH = Int((logicalH * scale).rounded())
        guard pxW > 0, pxH > 0,
              let ctx = CGContext(
                data: nil,
                width: pxW,
                height: pxH,
                bitsPerComponent: 8,
                bytesPerRow: pxW * 4,
                space: ParticleVFXRenderer.makeColorSpace(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(pxH))
        ctx.scaleBy(x: scale, y: -scale)
        ParticleVFXRenderer.drawSpeechBubble(in: ctx, text: text, center: CGPoint(x: logicalW * 0.5, y: logicalH * 0.5), scale: 1.0)
        return ctx.makeImage()
    }

    private func makeParticleLayer(for item: ParticleItem) -> CALayer {
        let size = max(14, item.size * 2.8)
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        layer.contentsScale = displayMetrics.backingScaleFactor

        let px = Int((size * displayMetrics.backingScaleFactor).rounded())
        if px > 0, let ctx = CGContext(
            data: nil,
            width: px,
            height: px,
            bitsPerComponent: 8,
            bytesPerRow: px * 4,
            space: ParticleVFXRenderer.makeColorSpace(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.translateBy(x: 0, y: CGFloat(px))
            ctx.scaleBy(x: displayMetrics.backingScaleFactor, y: -displayMetrics.backingScaleFactor)
            let c = CGPoint(x: size * 0.5, y: size * 0.5)
            switch item.kind {
            case .z:
                ParticleVFXRenderer.drawPastelZ(in: ctx, center: c, size: item.size, alpha: 1.0)
            case .heart:
                ParticleVFXRenderer.drawHeart(in: ctx, center: c, size: item.size, alpha: 1.0)
            case .sparkle:
                ParticleVFXRenderer.drawSparkle(in: ctx, center: c, radius: item.size)
            case .dust:
                ParticleVFXRenderer.drawDustPuff(in: ctx, center: CGPoint(x: c.x, y: c.y + item.size * 0.3), size: item.size * 1.4, alpha: 0.9)
            case .alert:
                ParticleVFXRenderer.drawAlertPill(in: ctx, center: c, scale: 0.9)
            }
            layer.contents = ctx.makeImage()
        }
        return layer
    }

    private func clearUnusedParticles(keep: Set<UInt64>) {
        for (id, layer) in particleLayers where !keep.contains(id) {
            layer.removeFromSuperlayer()
            particleLayers.removeValue(forKey: id)
        }
    }

    private func updateDebugLayers(
        perchSnapshot: PerchSnapshot,
        converter: CoordinateConverter,
        showDebug: Bool,
        catHeight: CGFloat
    ) {
        if lastDebugVisible == showDebug && lastDebugPerchSnapshot == perchSnapshot {
            return
        }
        lastDebugVisible = showDebug
        lastDebugPerchSnapshot = perchSnapshot

        guard showDebug else {
            debugGreenLayer.isHidden = true
            debugHeadroomLayer.isHidden = true
            debugBlockedLayer.isHidden = true
            debugTrafficLayer.isHidden = true
            return
        }

        let greenPath = CGMutablePath()
        let headroomPath = CGMutablePath()
        for p in perchSnapshot.allPerches where p.displayID == displayID {
            let p1 = converter.quartzToDisplayLocal(point: CGPoint(x: p.x1, y: p.y), in: displayMetrics)
            let p2 = converter.quartzToDisplayLocal(point: CGPoint(x: p.x2, y: p.y), in: displayMetrics)
            greenPath.move(to: p1)
            greenPath.addLine(to: p2)
            if p.kind != .dockBottom {
                let h = p.isMenuBarSafePocket ? min(30, catHeight * 0.78) : catHeight * 0.78
                headroomPath.addRoundedRect(
                    in: CGRect(x: p1.x, y: p1.y, width: max(0, p2.x - p1.x), height: h),
                    cornerWidth: 4,
                    cornerHeight: 4
                )
            }
        }

        let blockedPath = CGMutablePath()
        for b in perchSnapshot.blockedSpans where b.displayID == displayID && b.x2 > b.x1 + 2 {
            let p1 = converter.quartzToDisplayLocal(point: CGPoint(x: b.x1, y: b.y), in: displayMetrics)
            let p2 = converter.quartzToDisplayLocal(point: CGPoint(x: b.x2, y: b.y), in: displayMetrics)
            blockedPath.addRoundedRect(
                in: CGRect(x: p1.x, y: p1.y - 2, width: max(0, p2.x - p1.x), height: 5),
                cornerWidth: 2.5,
                cornerHeight: 2.5
            )
        }

        let trafficPath = CGMutablePath()
        for t in perchSnapshot.trafficLights where t.displayID == displayID {
            let p1 = converter.quartzToDisplayLocal(point: CGPoint(x: t.x1, y: t.y), in: displayMetrics)
            let p2 = converter.quartzToDisplayLocal(point: CGPoint(x: t.x2, y: t.y), in: displayMetrics)
            trafficPath.move(to: CGPoint(x: p1.x, y: p1.y + 1))
            trafficPath.addLine(to: CGPoint(x: p2.x, y: p2.y + 1))
        }

        debugGreenLayer.path = greenPath
        debugHeadroomLayer.path = headroomPath
        debugBlockedLayer.path = blockedPath
        debugTrafficLayer.path = trafficPath

        debugGreenLayer.isHidden = false
        debugHeadroomLayer.isHidden = false
        debugBlockedLayer.isHidden = false
        debugTrafficLayer.isHidden = false
    }
}
