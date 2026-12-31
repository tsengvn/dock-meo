import CoreGraphics
import DockMeoCore
import XCTest

final class MochiArtAtlasTests: XCTestCase {
    func testAllFourBreedsAll24FramesAlphaBaselineAndZeroDarkHalo() {
        let atlas = MochiSpriteAtlas()
        let frameNames = MochiSpriteAtlas.allFrameNames()
        XCTAssertEqual(frameNames.count, 24, "Expected 24 hand-painted frames per breed")

        let baselinePixelY = MochiSpriteAtlas.baselinePixelY()
        XCTAssertEqual(baselinePixelY, 236)

        for breed in CatBreed.allCases {
            for frameName in frameNames {
                guard let cg = atlas.image(breed: breed, frameName: frameName),
                      let provider = cg.dataProvider,
                      let data = provider.data else {
                    XCTFail("Missing frame \(breed.rawValue)/\(frameName)")
                    continue
                }
                XCTAssertEqual(cg.alphaInfo, .premultipliedLast)
                let ptr = CFDataGetBytePtr(data)!
                let bytesPerRow = cg.bytesPerRow
                let width = cg.width
                let height = cg.height

                var opaqueAbove = 0
                var nonZeroBelow = 0
                var darkWhiteHalo = 0

                for y in 0..<height {
                    for x in 0..<width {
                        let off = y * bytesPerRow + x * 4
                        let r = Double(ptr[off])
                        let g = Double(ptr[off + 1])
                        let b = Double(ptr[off + 2])
                        let a = ptr[off + 3]

                        if a > 0 {
                            if y < baselinePixelY {
                                if a > 200 { opaqueAbove += 1 }
                            } else {
                                nonZeroBelow += 1
                            }

                            // Check semi-transparent outer edge composite on #12141F dark background.
                            if a < 245 {
                                let af = Double(a) / 255.0
                                // Premultiplied RGB + dark bg * (1 - alpha)
                                let cr = r + 18.0 * (1.0 - af)
                                let cgVal = g + 20.0 * (1.0 - af)
                                let cb = b + 31.0 * (1.0 - af)
                                let luma = 0.299 * cr + 0.587 * cgVal + 0.114 * cb
                                if luma > 165.0 {
                                    darkWhiteHalo += 1
                                }
                            }
                        }
                    }
                }

                XCTAssertGreaterThan(opaqueAbove, 100, "Empty frame \(breed)/\(frameName)")
                XCTAssertEqual(nonZeroBelow, 0, "Alpha bleed below baselineY for \(breed)/\(frameName)")
                XCTAssertEqual(darkWhiteHalo, 0, "White halo on #12141F for \(breed)/\(frameName)")
            }
        }
    }

    func testAtlasEvictsInactiveBreedImmediately() {
        let atlas = MochiSpriteAtlas()
        XCTAssertNotNil(atlas.image(breed: .calico, frameName: "sit_idle_0"))
        XCTAssertEqual(atlas.activeBreed(), .calico)
        XCTAssertEqual(atlas.cachedEntryCount(), 24)

        XCTAssertNotNil(atlas.image(breed: .scottishFold, frameName: "sleep_loaf_0"))
        XCTAssertEqual(atlas.activeBreed(), .scottishFold)
        XCTAssertEqual(atlas.cachedEntryCount(), 24)
    }

    func testMenuBarTemplateAndAppIconValidity() {
        let icon = MochiSpriteAtlas.makeMenuBarTemplateImage(pointSize: 18)
        XCTAssertTrue(icon.isTemplate)
        XCTAssertEqual(icon.size, NSSize(width: 18, height: 18))

        let appIcon = AppIconIllustrator.renderIcon(pixelSize: 256)
        XCTAssertNotNil(appIcon)
        XCTAssertEqual(appIcon?.width, 256)
        XCTAssertEqual(appIcon?.height, 256)
    }
}
