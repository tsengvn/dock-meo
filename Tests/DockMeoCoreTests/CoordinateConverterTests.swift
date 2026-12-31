import CoreGraphics
import DockMeoCore
import XCTest

final class CoordinateConverterTests: XCTestCase {
    func testSingleDisplayRoundTrip() {
        let converter = CoordinateConverter(primaryScreenHeight: 982)
        let appKitRect = CGRect(x: 67, y: 0, width: 1445, height: 949)
        let quartzRect = converter.appKitToQuartz(rect: appKitRect)
        XCTAssertEqual(quartzRect, CGRect(x: 67, y: 33, width: 1445, height: 949))
        XCTAssertEqual(converter.quartzToAppKit(rect: quartzRect), appKitRect)
    }

    func testSecondaryDisplayAbovePrimaryNegativeQuartzY() {
        let converter = CoordinateConverter(primaryScreenHeight: 982)
        let dellAppKit = CGRect(x: -476, y: 982, width: 2560, height: 1440)
        let dellQuartz = converter.appKitToQuartz(rect: dellAppKit)
        XCTAssertEqual(dellQuartz, CGRect(x: -476, y: -1440, width: 2560, height: 1440))
        XCTAssertEqual(converter.quartzToAppKit(rect: dellQuartz), dellAppKit)

        let winQuartz = CGRect(x: -267, y: -1336, width: 1849, height: 1072)
        let winAppKit = converter.quartzToAppKit(rect: winQuartz)
        XCTAssertEqual(converter.appKitToQuartz(rect: winAppKit), winQuartz)
    }

    func testRetinaDisplayLocalPointMapping() {
        let converter = CoordinateConverter(primaryScreenHeight: 982)
        let dell = DisplayMetrics(
            id: 3,
            name: "DELL",
            isPrimary: false,
            backingScaleFactor: 1.0,
            appKitFrame: CGRect(x: -476, y: 982, width: 2560, height: 1440),
            appKitVisibleFrame: CGRect(x: -476, y: 982, width: 2560, height: 1440),
            safeAreaTop: 0,
            quartzFrame: CGRect(x: -476, y: -1440, width: 2560, height: 1440),
            menuBarBottomQuartz: -1410
        )
        let local = converter.quartzToDisplayLocal(point: CGPoint(x: -476, y: -1440), in: dell)
        XCTAssertEqual(local, CGPoint(x: 0, y: 1440))
        let bottomLocal = converter.quartzToDisplayLocal(point: CGPoint(x: 0, y: 0), in: dell)
        XCTAssertEqual(bottomLocal, CGPoint(x: 476, y: 0))
    }
}
