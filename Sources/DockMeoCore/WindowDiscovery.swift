import CoreGraphics
import Foundation

public struct WindowDiscovery: Sendable {
    public static let excludedOwners: Set<String> = [
        "Dock",
        "Window Server",
        "Wallpaper",
        "Control Center",
        "Notification Center",
        "SystemUIServer",
        "Spotlight",
        "Screenshot",
        "WindowManager",
        "CoreServicesUIAgent",
        "DockHelper"
    ]

    public static func readSystemRawWindows() -> [RawWindowDictionary] {
        guard let list = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        var result: [RawWindowDictionary] = []
        result.reserveCapacity(list.count)

        for entry in list {
            guard
                let number = (entry[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
                let pid = (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                let ownerName = entry[kCGWindowOwnerName as String] as? String,
                let layer = (entry[kCGWindowLayer as String] as? NSNumber)?.intValue,
                let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
                let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary)
            else {
                continue
            }

            let alpha = (entry[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1.0
            let isOnscreen = (entry[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue ?? true
            let rawName = entry[kCGWindowName as String] as? String

            result.append(
                RawWindowDictionary(
                    number: number,
                    ownerPID: pid,
                    ownerName: ownerName,
                    name: rawName,
                    bounds: rect,
                    layer: layer,
                    alpha: alpha,
                    isOnscreen: isOnscreen
                )
            )
        }

        return result
    }

    public static func filterAppWindows(
        from rawWindows: [RawWindowDictionary],
        ownPID: Int32 = getpid(),
        displays: [DisplayMetrics] = []
    ) -> [WindowInfo] {
        var windows: [WindowInfo] = []
        var zIndex = 0

        for raw in rawWindows {
            guard raw.layer == 0 else { continue }
            guard raw.isOnscreen else { continue }
            guard raw.alpha > 0.01 else { continue }
            guard raw.ownerPID != ownPID else { continue }
            guard !excludedOwners.contains(raw.ownerName) else { continue }
            guard raw.ownerName != "DockMeo", raw.ownerName != "DockMèo" else { continue }
            guard raw.bounds.width >= 100, raw.bounds.height >= 50 else { continue }

            let isFullScreenTransparentOverlay = displays.contains { display in
                raw.bounds.width >= display.quartzFrame.width * 0.99 &&
                raw.bounds.height >= display.quartzFrame.height * 0.99 &&
                raw.alpha < 0.2
            }
            if isFullScreenTransparentOverlay {
                continue
            }

            let trimmedTitle = raw.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let optionalTitle = (trimmedTitle?.isEmpty == false) ? trimmedTitle : nil

            windows.append(
                WindowInfo(
                    id: raw.number,
                    ownerPID: raw.ownerPID,
                    ownerName: raw.ownerName,
                    title: optionalTitle,
                    quartzFrame: raw.bounds,
                    layer: raw.layer,
                    alpha: raw.alpha,
                    zIndex: zIndex
                )
            )
            zIndex += 1
        }

        return windows
    }
}
