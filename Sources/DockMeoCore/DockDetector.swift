import AppKit
import CoreGraphics
import Foundation

public struct RawScreenDescriptor: Equatable, Sendable {
    public let id: UInt32
    public let name: String
    public let backingScaleFactor: CGFloat
    public let frame: CGRect
    public let visibleFrame: CGRect
    public let safeAreaTop: CGFloat
    public let auxiliaryTopLeftArea: CGRect?
    public let auxiliaryTopRightArea: CGRect?

    public init(
        id: UInt32,
        name: String,
        backingScaleFactor: CGFloat,
        frame: CGRect,
        visibleFrame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryTopLeftArea: CGRect? = nil,
        auxiliaryTopRightArea: CGRect? = nil
    ) {
        self.id = id
        self.name = name
        self.backingScaleFactor = backingScaleFactor
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.safeAreaTop = safeAreaTop
        self.auxiliaryTopLeftArea = auxiliaryTopLeftArea
        self.auxiliaryTopRightArea = auxiliaryTopRightArea
    }
}

public struct DockPreferencesSnapshot: Equatable, Sendable {
    public let orientation: DockOrientation
    public let tileSize: CGFloat
    public let isAutoHide: Bool
    public let persistentAppCount: Int
    public let pinnedBundleIDs: Set<String>
    public let persistentOtherCount: Int
    public let showRecents: Bool
    public let recentAppCount: Int

    public init(
        orientation: DockOrientation,
        tileSize: CGFloat,
        isAutoHide: Bool,
        persistentAppCount: Int,
        pinnedBundleIDs: Set<String> = [],
        persistentOtherCount: Int,
        showRecents: Bool,
        recentAppCount: Int
    ) {
        self.orientation = orientation
        self.tileSize = tileSize
        self.isAutoHide = isAutoHide
        self.persistentAppCount = persistentAppCount
        self.pinnedBundleIDs = Set(pinnedBundleIDs.map { $0.lowercased() }.filter { $0 != "com.apple.finder" })
        self.persistentOtherCount = persistentOtherCount
        self.showRecents = showRecents
        self.recentAppCount = recentAppCount
    }
}

public struct RawWindowDictionary: Sendable {
    public let number: UInt32
    public let ownerPID: Int32
    public let ownerName: String
    public let name: String?
    public let bounds: CGRect
    public let layer: Int
    public let alpha: Double
    public let isOnscreen: Bool

    public init(
        number: UInt32,
        ownerPID: Int32,
        ownerName: String,
        name: String?,
        bounds: CGRect,
        layer: Int,
        alpha: Double,
        isOnscreen: Bool
    ) {
        self.number = number
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.name = name
        self.bounds = bounds
        self.layer = layer
        self.alpha = alpha
        self.isOnscreen = isOnscreen
    }
}

public final class DockDetector: @unchecked Sendable {
    public static let tahoeRimOutset: CGFloat = 4.0
    public static let minVisibleDockInset: CGFloat = 8.0

    public var overrideDockState: DockState?

    public init(overrideDockState: DockState? = nil) {
        self.overrideDockState = overrideDockState
    }

    public static func isFullScreenDockContainer(_ rect: CGRect, on display: DisplayMetrics) -> Bool {
        rect.width >= display.quartzFrame.width * 0.9 && rect.height >= display.quartzFrame.height * 0.9
    }

    public static func rawScreensFromSystem() -> [RawScreenDescriptor] {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return [] }
        return screens.compactMap { screen in
            guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            return RawScreenDescriptor(
                id: num.uint32Value,
                name: screen.localizedName,
                backingScaleFactor: max(1.0, screen.backingScaleFactor),
                frame: screen.frame,
                visibleFrame: screen.visibleFrame,
                safeAreaTop: max(0, screen.safeAreaInsets.top),
                auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea,
                auxiliaryTopRightArea: screen.auxiliaryTopRightArea
            )
        }
    }

    public static func frontmostApplicationName() -> String? {
        NSWorkspace.shared.frontmostApplication?.localizedName
    }

    /// Extract layer-25 Menu Bar status item bounds while excluding own overlay and full-screen panels.
    public static func filterStatusItemWindows(
        from rawWindows: [RawWindowDictionary],
        on display: DisplayMetrics,
        ownPID: Int32 = getpid()
    ) -> [CGRect] {
        rawWindows.compactMap { raw in
            guard raw.layer == 25 else { return nil }
            guard raw.isOnscreen, raw.alpha > 0.01 else { return nil }
            guard raw.ownerPID != ownPID else { return nil }
            guard raw.ownerName != "DockMeo", raw.ownerName != "DockMèo" else { return nil }
            guard raw.bounds.width > 1, raw.bounds.height > 1 else { return nil }
            guard raw.bounds.height <= 50.0 else { return nil }
            guard raw.bounds.width < display.quartzFrame.width * 0.9 else { return nil }
            guard raw.bounds.minY < display.menuBarBottomQuartz + 4.0 else { return nil }
            guard raw.bounds.intersects(display.quartzFrame) else { return nil }
            return raw.bounds
        }
    }

    /// Conservative left app-menu reserve width (zero-TCC estimate from frontmost app name).
    public static func leftAppMenuReserveWidth(
        frontmostAppName: String?,
        display: DisplayMetrics
    ) -> CGFloat {
        let nameLen = max(4, (frontmostAppName ?? "Finder").count)
        // Apple icon + bold app name + standard File/Edit/View/Window/Help spacing + generous padding.
        let estimated = 270.0 + CGFloat(nameLen) * 9.5 + 32.0
        if let auxL = display.auxiliaryTopLeftQuartz {
            let maxSafe = max(180.0, auxL.maxX - display.quartzFrame.minX - 8.0)
            return min(maxSafe, max(295.0, estimated))
        }
        return min(display.quartzFrame.width * 0.40, max(310.0, estimated))
    }

    public static func readDockPreferences() -> DockPreferencesSnapshot {
        let defaults = UserDefaults(suiteName: "com.apple.dock")
        let orientationRaw = defaults?.string(forKey: "orientation") ?? "bottom"
        let orientation = DockOrientation(rawValue: orientationRaw) ?? .bottom
        let tile = defaults?.double(forKey: "tilesize") ?? 0
        let tileSize = tile > 0 ? CGFloat(tile) : 48.0
        let isAutoHide = defaults?.bool(forKey: "autohide") ?? false
        let rawPersistentApps = defaults?.array(forKey: "persistent-apps") as? [[String: Any]]
        let persistentAppsCount = rawPersistentApps?.count ?? 8
        var pinnedIDs = Set<String>()
        if let rawPersistentApps {
            for entry in rawPersistentApps {
                if let tileData = entry["tile-data"] as? [String: Any],
                   let bundleID = tileData["bundle-identifier"] as? String {
                    let lower = bundleID.lowercased()
                    if lower != "com.apple.finder" {
                        pinnedIDs.insert(lower)
                    }
                }
            }
        }
        let persistentOthers = (defaults?.array(forKey: "persistent-others") as? [Any])?.count ?? 1
        let showRecents: Bool
        if let rawShow = defaults?.object(forKey: "show-recents") as? NSNumber {
            showRecents = rawShow.boolValue
        } else {
            showRecents = true
        }
        let recentApps = (defaults?.array(forKey: "recent-apps") as? [Any])?.count ?? 0
        return DockPreferencesSnapshot(
            orientation: orientation,
            tileSize: tileSize,
            isAutoHide: isAutoHide,
            persistentAppCount: persistentAppsCount,
            pinnedBundleIDs: pinnedIDs,
            persistentOtherCount: persistentOthers,
            showRecents: showRecents,
            recentAppCount: recentApps
        )
    }

    public static func runningRegularBundleIDsFromSystem() -> [String?] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isTerminated }
            .map(\.bundleIdentifier)
    }

    public static func resolveDisplays(
        screens: [RawScreenDescriptor],
        rawWindows: [RawWindowDictionary]
    ) -> [DisplayMetrics] {
        guard !screens.isEmpty else { return [] }
        let primaryScreen = screens.first(where: { $0.frame.origin == .zero }) ?? screens[0]
        let converter = CoordinateConverter(primaryScreenHeight: primaryScreen.frame.height)

        let menuBarCandidates = rawWindows.filter {
            $0.layer == 24 && $0.ownerName == "Window Server" && $0.bounds.height > 0 && $0.bounds.height <= 60
        }

        return screens.map { screen in
            let quartzFrame = converter.appKitToQuartz(rect: screen.frame)
            let fallbackInset = max(screen.frame.maxY - screen.visibleFrame.maxY, screen.safeAreaTop, 24.0)
            var resolvedBottom = quartzFrame.minY + fallbackInset

            let matchedBar = menuBarCandidates.first { bar in
                guard bar.bounds.width >= quartzFrame.width * 0.5 else { return false }
                let overlap = bar.bounds.intersection(quartzFrame)
                return !overlap.isNull && overlap.width >= quartzFrame.width * 0.5 && bar.bounds.minY <= quartzFrame.minY + 12
            }
            if let matchedBar {
                resolvedBottom = matchedBar.bounds.maxY
            }

            let auxLeftQ = screen.auxiliaryTopLeftArea.map { converter.appKitToQuartz(rect: $0) }
            let auxRightQ = screen.auxiliaryTopRightArea.map { converter.appKitToQuartz(rect: $0) }

            return DisplayMetrics(
                id: screen.id,
                name: screen.name,
                isPrimary: screen.id == primaryScreen.id,
                backingScaleFactor: screen.backingScaleFactor,
                appKitFrame: screen.frame,
                appKitVisibleFrame: screen.visibleFrame,
                safeAreaTop: screen.safeAreaTop,
                quartzFrame: quartzFrame,
                menuBarBottomQuartz: resolvedBottom,
                auxiliaryTopLeftQuartz: auxLeftQ,
                auxiliaryTopRightQuartz: auxRightQ
            )
        }
    }

    public static func computeTileLayout(
        prefs: DockPreferencesSnapshot,
        runningRegularBundleIDs: [String?]
    ) -> (fullTileCount: Int, separatorCount: Int, rawSpan: CGFloat) {
        let unpinnedRunningCount = runningRegularBundleIDs.reduce(into: 0) { count, rawID in
            guard let rawID else {
                count += 1
                return
            }
            let lower = rawID.lowercased()
            if lower == "com.apple.finder" {
                return
            }
            if !prefs.pinnedBundleIDs.contains(lower) {
                count += 1
            }
        }
        let recentCount = (prefs.showRecents && prefs.recentAppCount > 0) ? min(prefs.recentAppCount, 3) : 0
        let fullTileCount = max(3, 1 + prefs.persistentAppCount + unpinnedRunningCount + recentCount + prefs.persistentOtherCount + 1)
        let separatorCount = 1 + (recentCount > 0 ? 1 : 0)
        let effectiveTileSize = max(16.0, prefs.tileSize)
        let tilePitch = effectiveTileSize + 2.0
        let separatorPitch = round(effectiveTileSize * 0.47)
        let rawSpan = CGFloat(fullTileCount) * tilePitch + CGFloat(separatorCount) * separatorPitch + 6.0
        return (fullTileCount, separatorCount, rawSpan)
    }

    public static func estimateDockState(
        displays: [DisplayMetrics],
        prefs: DockPreferencesSnapshot,
        runningRegularBundleIDs: [String?],
        rawWindows: [RawWindowDictionary]
    ) -> DockState? {
        guard !displays.isEmpty else { return nil }

        var chosenDisplay: DisplayMetrics?
        var detectedOrientation = prefs.orientation
        var visibleInset: CGFloat = 0

        for display in displays {
            let leftInset = max(0, display.appKitVisibleFrame.minX - display.appKitFrame.minX)
            let rightInset = max(0, display.appKitFrame.maxX - display.appKitVisibleFrame.maxX)
            let bottomInset = max(0, display.appKitVisibleFrame.minY - display.appKitFrame.minY)

            switch prefs.orientation {
            case .left where leftInset > visibleInset:
                chosenDisplay = display
                detectedOrientation = .left
                visibleInset = leftInset
            case .right where rightInset > visibleInset:
                chosenDisplay = display
                detectedOrientation = .right
                visibleInset = rightInset
            case .bottom where bottomInset > visibleInset:
                chosenDisplay = display
                detectedOrientation = .bottom
                visibleInset = bottomInset
            default:
                break
            }
        }

        if chosenDisplay == nil {
            for display in displays {
                let leftInset = max(0, display.appKitVisibleFrame.minX - display.appKitFrame.minX)
                let rightInset = max(0, display.appKitFrame.maxX - display.appKitVisibleFrame.maxX)
                let bottomInset = max(0, display.appKitVisibleFrame.minY - display.appKitFrame.minY)
                if bottomInset >= minVisibleDockInset && bottomInset >= visibleInset {
                    chosenDisplay = display; detectedOrientation = .bottom; visibleInset = bottomInset
                } else if leftInset >= minVisibleDockInset && leftInset >= visibleInset {
                    chosenDisplay = display; detectedOrientation = .left; visibleInset = leftInset
                } else if rightInset >= minVisibleDockInset && rightInset >= visibleInset {
                    chosenDisplay = display; detectedOrientation = .right; visibleInset = rightInset
                }
            }
        }

        let targetDisplay = chosenDisplay ?? displays.first(where: { $0.isPrimary }) ?? displays[0]
        let isCollapsed = visibleInset < minVisibleDockInset
        let layout = computeTileLayout(prefs: prefs, runningRegularBundleIDs: runningRegularBundleIDs)
        let slots = layout.fullTileCount

        if let tightDockWindow = rawWindows.first(where: {
            $0.layer == 20 &&
            $0.ownerName == "Dock" &&
            $0.isOnscreen &&
            $0.alpha > 0.01 &&
            !isFullScreenDockContainer($0.bounds, on: targetDisplay) &&
            $0.bounds.intersects(targetDisplay.quartzFrame) &&
            $0.bounds.width >= 32 &&
            $0.bounds.height >= 32
        }) {
            return DockState(
                displayID: targetDisplay.id,
                orientation: detectedOrientation,
                quartzPillRect: tightDockWindow.bounds,
                tileSize: prefs.tileSize,
                isAutoHide: prefs.isAutoHide,
                isCollapsedOffscreen: isCollapsed,
                estimatedSlotCount: slots
            )
        }

        let dqf = targetDisplay.quartzFrame
        let edgePad: CGFloat = 10.0

        let pillRect: CGRect
        switch detectedOrientation {
        case .bottom:
            let maxSpan = max(120.0, dqf.width - 24.0)
            let pillWidth = min(maxSpan, layout.rawSpan)
            let thickness = isCollapsed ? 0 : max(44.0, visibleInset - edgePad + tahoeRimOutset)
            let x = floor(dqf.midX - pillWidth * 0.5)
            let y = isCollapsed ? dqf.maxY : (dqf.maxY - edgePad - thickness)
            pillRect = CGRect(x: x, y: y, width: pillWidth, height: thickness)

        case .left:
            let usableSpan = max(120.0, dqf.maxY - targetDisplay.menuBarBottomQuartz)
            let pillHeight = min(max(120.0, usableSpan - 16.0), layout.rawSpan)
            let thickness = isCollapsed ? 0 : max(48.0, visibleInset - edgePad + tahoeRimOutset)
            let centerY = (targetDisplay.menuBarBottomQuartz + dqf.maxY) * 0.5
            let y = max(targetDisplay.menuBarBottomQuartz + 8.0, floor(centerY - pillHeight * 0.5))
            let x = isCollapsed ? (dqf.minX - thickness) : (dqf.minX + edgePad)
            pillRect = CGRect(x: x, y: y, width: thickness, height: pillHeight)

        case .right:
            let usableSpan = max(120.0, dqf.maxY - targetDisplay.menuBarBottomQuartz)
            let pillHeight = min(max(120.0, usableSpan - 16.0), layout.rawSpan)
            let thickness = isCollapsed ? 0 : max(48.0, visibleInset - edgePad + tahoeRimOutset)
            let centerY = (targetDisplay.menuBarBottomQuartz + dqf.maxY) * 0.5
            let y = max(targetDisplay.menuBarBottomQuartz + 8.0, floor(centerY - pillHeight * 0.5))
            let x = isCollapsed ? dqf.maxX : (dqf.maxX - edgePad - thickness)
            pillRect = CGRect(x: x, y: y, width: thickness, height: pillHeight)
        }

        return DockState(
            displayID: targetDisplay.id,
            orientation: detectedOrientation,
            quartzPillRect: pillRect,
            tileSize: prefs.tileSize,
            isAutoHide: prefs.isAutoHide,
            isCollapsedOffscreen: isCollapsed,
            estimatedSlotCount: slots
        )
    }

    public func probeSystem(rawWindows: [RawWindowDictionary]) -> (displays: [DisplayMetrics], dockState: DockState?) {
        let screens = Self.rawScreensFromSystem()
        let displays = Self.resolveDisplays(screens: screens, rawWindows: rawWindows)
        if let overrideDockState {
            return (displays, overrideDockState)
        }
        let prefs = Self.readDockPreferences()
        let runningBundleIDs = Self.runningRegularBundleIDsFromSystem()
        let dockState = Self.estimateDockState(
            displays: displays,
            prefs: prefs,
            runningRegularBundleIDs: runningBundleIDs,
            rawWindows: rawWindows
        )
        return (displays, dockState)
    }
}
