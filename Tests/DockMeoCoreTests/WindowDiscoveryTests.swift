import CoreGraphics
import DockMeoCore
import XCTest

final class WindowDiscoveryTests: XCTestCase {
    func testKeepsNilWindowNameAndFiltersSystemAndOwnPID() {
        let ownPID: Int32 = 4242
        let display = DisplayMetrics(
            id: 1,
            name: "Primary",
            isPrimary: true,
            backingScaleFactor: 2.0,
            appKitFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            appKitVisibleFrame: CGRect(x: 67, y: 0, width: 1445, height: 949),
            safeAreaTop: 32,
            quartzFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarBottomQuartz: 33
        )
        let raw: [RawWindowDictionary] = [
            RawWindowDictionary(number: 1, ownerPID: 100, ownerName: "Google Chrome", name: nil, bounds: CGRect(x: 100, y: 120, width: 800, height: 600), layer: 0, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 2, ownerPID: ownPID, ownerName: "DockMeo", name: "Overlay", bounds: CGRect(x: 0, y: 0, width: 1512, height: 982), layer: 0, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 3, ownerPID: 200, ownerName: "Screenshot", name: nil, bounds: CGRect(x: 0, y: 0, width: 1512, height: 982), layer: 0, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 4, ownerPID: 201, ownerName: "Control Center", name: nil, bounds: CGRect(x: 1200, y: 0, width: 120, height: 60), layer: 25, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 5, ownerPID: 202, ownerName: "Notes", name: "Tiny", bounds: CGRect(x: 200, y: 200, width: 60, height: 40), layer: 0, alpha: 1.0, isOnscreen: true),
            RawWindowDictionary(number: 6, ownerPID: 203, ownerName: "Finder", name: "", bounds: CGRect(x: 300, y: 180, width: 700, height: 500), layer: 0, alpha: 0.0, isOnscreen: true),
            RawWindowDictionary(number: 7, ownerPID: 204, ownerName: "Terminal", name: "zsh", bounds: CGRect(x: 350, y: 200, width: 600, height: 400), layer: 0, alpha: 1.0, isOnscreen: false)
        ]

        let filtered = WindowDiscovery.filterAppWindows(from: raw, ownPID: ownPID, displays: [display])
        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered[0].id, 1)
        XCTAssertEqual(filtered[0].displayTitle, "Google Chrome")
    }
}
