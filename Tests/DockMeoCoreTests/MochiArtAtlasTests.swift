import CoreGraphics
import DockMeoCore
import XCTest

final class MochiArtAtlasTests: XCTestCase {
    func testAllBreedsAndClipsRenderNonEmptyWithZeroPixelsBelowBaseline() {
        let scale: CGFloat = 2.0
        let baselinePixelY = Int((MochiCatIllustrator.baselineY * scale).rounded())

        for breed in CatBreed.allCases {
            for clip in MochiClipKind.allCases {
                for frameIndex in 0..<clip.frameCount {
                    let image = MochiCatIllustrator.renderSprite(
                        breed: breed,
                        clip: clip,
                        frameIndex: frameIndex,
                        scale: scale,
                        sizeScale: 1.0,
                        includeBakedFX: false
                    )
                    XCTAssertNotNil(image, "Failed for \(breed) / \(clip) #\(frameIndex)")
                    guard let cg = image, let provider = cg.dataProvider, let data = provider.data else { continue }
                    XCTAssertEqual(cg.alphaInfo, .premultipliedLast)

                    let ptr = CFDataGetBytePtr(data)!
                    let bytesPerRow = cg.bytesPerRow
                    let width = cg.width
                    let height = cg.height

                    var nonZeroAbove = 0
                    var nonZeroBelow = 0
                    for y in 0..<height {
                        for x in 0..<width {
                            let a = ptr[y * bytesPerRow + x * 4 + 3]
                            if a > 0 {
                                if y < baselinePixelY {
                                    nonZeroAbove += 1
                                } else {
                                    nonZeroBelow += 1
                                }
                            }
                        }
                    }
                    XCTAssertGreaterThan(nonZeroAbove, 100, "Empty sprite for \(breed) / \(clip) #\(frameIndex)")
                    XCTAssertEqual(nonZeroBelow, 0, "Alpha bleed below baselineY for \(breed) / \(clip) #\(frameIndex)")
                }
            }
        }
    }

    func testAtlasEvictsInactiveBreedAndSize() {
        let atlas = MochiSpriteAtlas()
        _ = atlas.image(breed: .calico, size: .medium, scale: 2, clip: .sit, frameIndex: 0)
        _ = atlas.image(breed: .calico, size: .medium, scale: 2, clip: .walk, frameIndex: 0)
        XCTAssertEqual(atlas.cachedEntryCount(), 2)

        _ = atlas.image(breed: .tuxedo, size: .large, scale: 2, clip: .sleepCurled, frameIndex: 0)
        XCTAssertEqual(atlas.cachedEntryCount(), 1)
    }

    func testMenuBarTemplateAndAppIconValidity() {
        let icon = MochiCatIllustrator.makeMenuBarTemplateImage(pointSize: 18)
        XCTAssertTrue(icon.isTemplate)
        XCTAssertEqual(icon.size, NSSize(width: 18, height: 18))

        let appIcon = AppIconIllustrator.renderIcon(pixelSize: 256)
        XCTAssertNotNil(appIcon)
        XCTAssertEqual(appIcon?.width, 256)
        XCTAssertEqual(appIcon?.height, 256)
    }
}
