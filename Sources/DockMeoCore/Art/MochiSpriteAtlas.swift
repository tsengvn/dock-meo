import CoreGraphics
import Foundation

public struct MochiAtlasKey: Hashable, Sendable {
    public let breed: CatBreed
    public let size: CatSize
    public let scaleMilli: Int
    public let clip: MochiClipKind
    public let frameIndex: Int
}

public final class MochiSpriteAtlas: @unchecked Sendable {
    public static let shared = MochiSpriteAtlas()

    private let lock = NSLock()
    private var cache: [MochiAtlasKey: CGImage] = [:]
    private var activeBreed: CatBreed?
    private var activeSize: CatSize?

    public init() {}

    public func image(
        breed: CatBreed,
        size: CatSize,
        scale: CGFloat,
        clip: MochiClipKind,
        frameIndex: Int
    ) -> CGImage? {
        let clampedScale = max(1.0, min(3.0, scale.rounded()))
        let scaleMilli = Int((clampedScale * 1000).rounded())
        let safeFrame = max(0, frameIndex % max(1, clip.frameCount))
        let key = MochiAtlasKey(
            breed: breed,
            size: size,
            scaleMilli: scaleMilli,
            clip: clip,
            frameIndex: safeFrame
        )

        lock.lock()
        defer { lock.unlock() }

        if activeBreed != breed || activeSize != size {
            cache = cache.filter { $0.key.breed == breed && $0.key.size == size }
            activeBreed = breed
            activeSize = size
        }

        if let hit = cache[key] {
            return hit
        }

        guard let baked = MochiCatIllustrator.renderSprite(
            breed: breed,
            clip: clip,
            frameIndex: safeFrame,
            scale: clampedScale,
            sizeScale: size.scale,
            includeBakedFX: false
        ) else {
            return nil
        }

        if cache.count >= 96 {
            cache.removeAll(keepingCapacity: true)
        }
        cache[key] = baked
        return baked
    }

    public func cachedEntryCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return cache.count
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        cache.removeAll()
        activeBreed = nil
        activeSize = nil
    }

    public static func logicalSpriteSize(for size: CatSize) -> CGSize {
        CGSize(
            width: MochiCatIllustrator.canvasSize.width * size.scale,
            height: MochiCatIllustrator.canvasSize.height * size.scale
        )
    }

    public static func logicalBaselineFromBottom(for size: CatSize) -> CGFloat {
        (MochiCatIllustrator.canvasSize.height - MochiCatIllustrator.baselineY) * size.scale
    }
}
