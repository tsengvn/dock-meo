import CoreGraphics

public struct CoordinateConverter: Sendable {
    public let primaryScreenHeight: CGFloat

    public init(primaryScreenHeight: CGFloat) {
        self.primaryScreenHeight = primaryScreenHeight
    }

    public func appKitToQuartz(point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenHeight - point.y)
    }

    public func quartzToAppKit(point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenHeight - point.y)
    }

    public func appKitToQuartz(rect: CGRect) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryScreenHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    public func quartzToAppKit(rect: CGRect) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryScreenHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    public func quartzToDisplayLocal(point: CGPoint, in display: DisplayMetrics) -> CGPoint {
        CGPoint(
            x: point.x - display.quartzFrame.minX,
            y: display.quartzFrame.maxY - point.y
        )
    }

    public func quartzToDisplayLocal(rect: CGRect, in display: DisplayMetrics) -> CGRect {
        CGRect(
            x: rect.origin.x - display.quartzFrame.minX,
            y: display.quartzFrame.maxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }
}
