import CoreGraphics
import Foundation

public struct PerchSolver: Sendable {
    public static let trafficLightReserveWidth: CGFloat = 78.0
    public static let windowBaseLeftInset: CGFloat = 80.0
    public static let windowBaseRightInset: CGFloat = 16.0
    public static let menuBarWindowLeftInset: CGFloat = 12.0
    public static let windowBlockerPad: CGFloat = 14.0
    public static let dockBlockerPad: CGFloat = 12.0
    public static let menuBarSafetyGap: CGFloat = 2.0
    public static let menuBarNotchPad: CGFloat = 8.0
    public static let menuBarStatusPad: CGFloat = 8.0
    public static let menuBarClockMinReserve: CGFloat = 110.0
    public static let frontOccluderDepthBelowTop: CGFloat = 18.0
    public static let bottomEdgeSafetyGap: CGFloat = 8.0
    public static let headroomToleranceDown: CGFloat = 4.0

    public init() {}

    public static func subtractIntervals(
        baseStart: CGFloat,
        baseEnd: CGFloat,
        blockers: [(CGFloat, CGFloat)]
    ) -> [(CGFloat, CGFloat)] {
        guard baseEnd > baseStart else { return [] }
        var segments: [(CGFloat, CGFloat)] = [(baseStart, baseEnd)]
        for (b1, b2) in blockers where b2 > b1 {
            var next: [(CGFloat, CGFloat)] = []
            for (s1, s2) in segments {
                if b2 <= s1 || b1 >= s2 {
                    next.append((s1, s2))
                } else {
                    if b1 > s1 {
                        next.append((s1, b1))
                    }
                    if b2 < s2 {
                        next.append((b2, s2))
                    }
                }
            }
            segments = next
            if segments.isEmpty { break }
        }
        return segments
    }

    public static func containingDisplay(for rect: CGRect, in displays: [DisplayMetrics]) -> DisplayMetrics? {
        guard !displays.isEmpty else { return nil }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        if let exact = displays.first(where: { $0.quartzFrame.contains(center) }) {
            return exact
        }
        var best: DisplayMetrics?
        var bestArea: CGFloat = 0
        for display in displays {
            let intersection = rect.intersection(display.quartzFrame)
            if !intersection.isNull {
                let area = intersection.width * intersection.height
                if area > bestArea {
                    bestArea = area
                    best = display
                }
            }
        }
        return best
    }

    public static func solve(
        displays: [DisplayMetrics],
        dockState: DockState?,
        windows: [WindowInfo],
        catSize: CatSize = .medium,
        rawWindows: [RawWindowDictionary] = [],
        frontmostAppName: String? = nil,
        ownPID: Int32 = getpid()
    ) -> PerchSnapshot {
        guard !displays.isEmpty else {
            return PerchSnapshot(
                displays: [],
                dockState: dockState,
                dockPerches: [],
                windowPerches: [],
                blockedSpans: [],
                trafficLights: []
            )
        }

        let catHeight = catSize.catHeight
        var dockPerches: [Perch] = []
        var windowPerches: [Perch] = []
        var blockedSpans: [BlockedSpan] = []
        var trafficLights: [TrafficLightSpan] = []

        if let dock = dockState,
           !dock.isCollapsedOffscreen,
           let dockDisplay = displays.first(where: { $0.id == dock.displayID }) ?? containingDisplay(for: dock.quartzPillRect, in: displays) {
            let pill = dock.quartzPillRect
            let y = pill.minY

            switch dock.orientation {
            case .bottom:
                let baseStart = max(dockDisplay.quartzFrame.minX, pill.minX + 20.0)
                let baseEnd = min(dockDisplay.quartzFrame.maxX, pill.maxX - 20.0)
                if y - catHeight < dockDisplay.menuBarBottomQuartz + menuBarSafetyGap {
                    if baseEnd > baseStart {
                        blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: baseStart, x2: baseEnd, reason: .menuBar))
                    }
                } else {
                    var blockers: [(CGFloat, CGFloat)] = []
                    for w in windows {
                        let wf = w.quartzFrame
                        if wf.maxY >= y - catHeight && wf.minY <= y + headroomToleranceDown {
                            blockers.append((wf.minX - dockBlockerPad, wf.maxX + dockBlockerPad))
                        }
                    }
                    let freeSegments = subtractIntervals(baseStart: baseStart, baseEnd: baseEnd, blockers: blockers)
                    for (s1, s2) in freeSegments {
                        if s2 - s1 >= catSize.minDockWidth {
                            dockPerches.append(
                                Perch(
                                    displayID: dockDisplay.id,
                                    kind: .dockBottom,
                                    windowID: nil,
                                    title: "Dock",
                                    y: y,
                                    x1: s1,
                                    x2: s2
                                )
                            )
                        } else if s2 - s1 > 3.0 {
                            blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: s1, x2: s2, reason: .narrow))
                        }
                    }
                    for (b1, b2) in blockers {
                        let c1 = max(baseStart, b1)
                        let c2 = min(baseEnd, b2)
                        if c2 > c1 {
                            blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: c1, x2: c2, reason: .occluded))
                        }
                    }
                }

            case .left, .right:
                var x1 = pill.minX + 6.0
                var x2 = pill.maxX - 6.0

                if y - catHeight < dockDisplay.menuBarBottomQuartz + menuBarSafetyGap {
                    if x2 > x1 {
                        blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: x1, x2: x2, reason: .menuBar))
                    }
                } else if y > dockDisplay.quartzFrame.maxY - bottomEdgeSafetyGap {
                    if x2 > x1 {
                        blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: x1, x2: x2, reason: .offscreen))
                    }
                } else {
                    var isOverlapped = false
                    for w in windows {
                        let wf = w.quartzFrame
                        let verticalOverlap = wf.maxY >= y - catHeight && wf.minY <= y + headroomToleranceDown
                        guard verticalOverlap else { continue }
                        if dock.orientation == .left {
                            if wf.minX >= pill.maxX - 6.0 {
                                x2 = min(x2, wf.minX - 3.0)
                            } else if wf.minX < pill.maxX - 4.0 && wf.maxX > pill.minX + 4.0 {
                                isOverlapped = true
                                break
                            }
                        } else {
                            if wf.maxX <= pill.minX + 6.0 {
                                x1 = max(x1, wf.maxX + 3.0)
                            } else if wf.minX < pill.maxX - 4.0 && wf.maxX > pill.minX + 4.0 {
                                isOverlapped = true
                                break
                            }
                        }
                    }

                    let clampedWidth = x2 - x1
                    if isOverlapped {
                        blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: pill.minX + 6.0, x2: pill.maxX - 6.0, reason: .occluded))
                    } else if clampedWidth < catSize.minTopCapWidth {
                        if clampedWidth > 0 {
                            blockedSpans.append(BlockedSpan(displayID: dockDisplay.id, y: y, x1: x1, x2: x2, reason: .narrow))
                        }
                    } else {
                        dockPerches.append(
                            Perch(
                                displayID: dockDisplay.id,
                                kind: .dockTop,
                                windowID: nil,
                                title: "Top Dock",
                                y: y,
                                x1: x1,
                                x2: x2
                            )
                        )
                    }
                }
            }
        }

        // Precompute layer-25 status icon bounds per display once.
        var statusItemsByDisplay: [UInt32: [CGRect]] = [:]
        for d in displays {
            statusItemsByDisplay[d.id] = DockDetector.filterStatusItemWindows(from: rawWindows, on: d, ownPID: ownPID)
        }

        for wi in windows {
            let wf = wi.quartzFrame
            guard let display = containingDisplay(for: wf, in: displays) else { continue }
            let y = wf.minY

            let lightX1 = max(display.quartzFrame.minX, wf.minX)
            let lightX2 = min(wf.maxX, wf.minX + trafficLightReserveWidth)
            if lightX2 > lightX1 {
                trafficLights.append(
                    TrafficLightSpan(displayID: display.id, windowID: wi.id, y: y, x1: lightX1, x2: lightX2)
                )
            }

            // P0-2: Relative to display.quartzFrame.minY so negative-Y secondary displays work identically!
            let minEligibleY = max(display.quartzFrame.minY + 26.0, display.menuBarBottomQuartz - 1.0)
            let inMenuBarBand = (y - catHeight) < (display.menuBarBottomQuartz + menuBarSafetyGap)
            let leftInset = inMenuBarBand ? menuBarWindowLeftInset : windowBaseLeftInset
            let baseStart = max(display.quartzFrame.minX, wf.minX + leftInset)
            let baseEnd = min(display.quartzFrame.maxX, wf.maxX - windowBaseRightInset)
            guard baseEnd > baseStart else { continue }

            if y < minEligibleY {
                blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: baseStart, x2: baseEnd, reason: .menuBar))
                continue
            }
            if y > display.quartzFrame.maxY - bottomEdgeSafetyGap {
                blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: baseStart, x2: baseEnd, reason: .offscreen))
                continue
            }

            var blockers: [(CGFloat, CGFloat)] = []

            // P1: Front-occluder-only z-order subtraction (wj.zIndex < wi.zIndex overlapping [y - catHeight, y + 18]).
            for wj in windows where wj.id != wi.id && wj.zIndex < wi.zIndex {
                let of = wj.quartzFrame
                if of.maxY >= y - catHeight && of.minY <= y + frontOccluderDepthBelowTop {
                    let b1 = of.minX - windowBlockerPad
                    let b2 = of.maxX + windowBlockerPad
                    blockers.append((b1, b2))
                    let c1 = max(baseStart, b1)
                    let c2 = min(baseEnd, b2)
                    if c2 > c1 {
                        blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: c1, x2: c2, reason: .occluded))
                    }
                }
            }

            // Subtract 3 Menu Bar 1D blockers whenever the cat's head enters the System Menu Bar band.
            if inMenuBarBand {
                // 1. Left App Menus (dynamic width clamped inside auxL.maxX when notched).
                let leftMenuWidth = DockDetector.leftAppMenuReserveWidth(frontmostAppName: frontmostAppName, display: display)
                let leftBlock = (display.quartzFrame.minX, display.quartzFrame.minX + leftMenuWidth)
                blockers.append(leftBlock)
                let lc1 = max(baseStart, leftBlock.0)
                let lc2 = min(baseEnd, leftBlock.1)
                if lc2 > lc1 {
                    blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: lc1, x2: lc2, reason: .appMenu))
                }

                // 2. Hardware Camera Notch (omitted cleanly on non-notched displays).
                if let notch = display.notchQuartzSpan {
                    let notchBlock = (notch.lowerBound - menuBarNotchPad, notch.upperBound + menuBarNotchPad)
                    blockers.append(notchBlock)
                    let nc1 = max(baseStart, notchBlock.0)
                    let nc2 = min(baseEnd, notchBlock.1)
                    if nc2 > nc1 {
                        blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: nc1, x2: nc2, reason: .notch))
                    }
                }

                // 3. Right layer-25 Status Bar Icons unioned with trailing clock/control reserve.
                var statusSpans: [(CGFloat, CGFloat)] = [
                    (display.quartzFrame.maxX - menuBarClockMinReserve, display.quartzFrame.maxX)
                ]
                for rect in statusItemsByDisplay[display.id] ?? [] {
                    statusSpans.append((rect.minX - menuBarStatusPad, rect.maxX + menuBarStatusPad))
                }
                for sb in statusSpans {
                    blockers.append(sb)
                    let sc1 = max(baseStart, sb.0)
                    let sc2 = min(baseEnd, sb.1)
                    if sc2 > sc1 {
                        blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: sc1, x2: sc2, reason: .statusIcon))
                    }
                }
            }

            if let dock = dockState,
               !dock.isCollapsedOffscreen,
               dock.displayID == display.id {
                let df = dock.quartzPillRect
                if df.maxY >= y - catHeight && df.minY <= y + headroomToleranceDown {
                    let b1 = df.minX - dockBlockerPad
                    let b2 = df.maxX + dockBlockerPad
                    blockers.append((b1, b2))
                    let c1 = max(baseStart, b1)
                    let c2 = min(baseEnd, b2)
                    if c2 > c1 {
                        blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: c1, x2: c2, reason: .dockOverlap))
                    }
                }
            }

            let freeSegments = subtractIntervals(baseStart: baseStart, baseEnd: baseEnd, blockers: blockers)
            for (s1, s2) in freeSegments {
                if s2 - s1 >= catSize.minSleepWidth {
                    windowPerches.append(
                        Perch(
                            displayID: display.id,
                            kind: .windowEdge,
                            windowID: wi.id,
                            title: wi.displayTitle,
                            y: y,
                            x1: s1,
                            x2: s2,
                            windowOriginX: wf.minX,
                            isMenuBarSafePocket: inMenuBarBand
                        )
                    )
                } else if s2 - s1 > 3.0 {
                    blockedSpans.append(BlockedSpan(displayID: display.id, y: y, x1: s1, x2: s2, reason: .narrow))
                }
            }
        }

        return PerchSnapshot(
            displays: displays,
            dockState: dockState,
            dockPerches: dockPerches,
            windowPerches: windowPerches,
            blockedSpans: blockedSpans,
            trafficLights: trafficLights
        )
    }
}
