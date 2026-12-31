import CoreGraphics
import Foundation

public struct MochiRGBA: Sendable {
    public let r: CGFloat
    public let g: CGFloat
    public let b: CGFloat
    public let a: CGFloat

    public init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.r = CGFloat((hex >> 16) & 0xFF) / 255.0
        self.g = CGFloat((hex >> 8) & 0xFF) / 255.0
        self.b = CGFloat(hex & 0xFF) / 255.0
        self.a = alpha
    }

    public var cgColor: CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    public func withAlpha(_ alpha: CGFloat) -> MochiRGBA {
        MochiRGBA(r, g, b, alpha)
    }

    public func mixed(with other: MochiRGBA, amount: CGFloat) -> MochiRGBA {
        let t = max(0, min(1, amount))
        return MochiRGBA(
            r + (other.r - r) * t,
            g + (other.g - g) * t,
            b + (other.b - b) * t,
            a + (other.a - a) * t
        )
    }
}

public struct MochiPalette: Sendable {
    public let breed: CatBreed
    public let ink: MochiRGBA
    public let base: MochiRGBA
    public let belly: MochiRGBA
    public let rimHighlight: MochiRGBA
    public let shade: MochiRGBA
    public let farLimbTint: MochiRGBA
    public let patchA: MochiRGBA
    public let patchB: MochiRGBA
    public let earInner: MochiRGBA
    public let blush: MochiRGBA
    public let nose: MochiRGBA
    public let tongue: MochiRGBA
    public let mouthInside: MochiRGBA
    public let toeBean: MochiRGBA
    public let eyeDark: MochiRGBA
    public let eyeIrisWarm: MochiRGBA
    public let tailTip: MochiRGBA
    public let whisker: MochiRGBA
    public let shadowColor: MochiRGBA
    public let hasFoldedEars: Bool
    public let hasStripes: Bool
    public let isTuxedo: Bool
    public let isCalico: Bool

    public static func palette(for breed: CatBreed) -> MochiPalette {
        switch breed {
        case .calico:
            return MochiPalette(
                breed: .calico,
                ink: MochiRGBA(hex: 0x4A352D),
                base: MochiRGBA(hex: 0xFFF8EE),
                belly: MochiRGBA(hex: 0xFFFDF8),
                rimHighlight: MochiRGBA(hex: 0xFFFFFF, alpha: 0.72),
                shade: MochiRGBA(hex: 0xD6B69C, alpha: 0.42),
                farLimbTint: MochiRGBA(hex: 0xE7D5C4),
                patchA: MochiRGBA(hex: 0xF29955),
                patchB: MochiRGBA(hex: 0x6A4B3F),
                earInner: MochiRGBA(hex: 0xF7B2BE),
                blush: MochiRGBA(hex: 0xF88C9F),
                nose: MochiRGBA(hex: 0xEE8699),
                tongue: MochiRGBA(hex: 0xF47296),
                mouthInside: MochiRGBA(hex: 0xC85A72),
                toeBean: MochiRGBA(hex: 0xF4A2B3),
                eyeDark: MochiRGBA(hex: 0x2E201C),
                eyeIrisWarm: MochiRGBA(hex: 0x6E493B),
                tailTip: MochiRGBA(hex: 0x6A4B3F),
                whisker: MochiRGBA(hex: 0x4A352D, alpha: 0.56),
                shadowColor: MochiRGBA(hex: 0x241714, alpha: 0.28),
                hasFoldedEars: false,
                hasStripes: false,
                isTuxedo: false,
                isCalico: true
            )

        case .ginger:
            return MochiPalette(
                breed: .ginger,
                ink: MochiRGBA(hex: 0x56331E),
                base: MochiRGBA(hex: 0xF6A860),
                belly: MochiRGBA(hex: 0xFFF3E2),
                rimHighlight: MochiRGBA(hex: 0xFFE8C8, alpha: 0.70),
                shade: MochiRGBA(hex: 0xC46B2E, alpha: 0.36),
                farLimbTint: MochiRGBA(hex: 0xDE8D48),
                patchA: MochiRGBA(hex: 0xDE7C34),
                patchB: MochiRGBA(hex: 0xE58B43),
                earInner: MochiRGBA(hex: 0xF9BCC4),
                blush: MochiRGBA(hex: 0xF47888),
                nose: MochiRGBA(hex: 0xEA7B8C),
                tongue: MochiRGBA(hex: 0xF47296),
                mouthInside: MochiRGBA(hex: 0xB94C64),
                toeBean: MochiRGBA(hex: 0xF49CA8),
                eyeDark: MochiRGBA(hex: 0x311D13),
                eyeIrisWarm: MochiRGBA(hex: 0x804E2A),
                tailTip: MochiRGBA(hex: 0xDE7C34),
                whisker: MochiRGBA(hex: 0x56331E, alpha: 0.52),
                shadowColor: MochiRGBA(hex: 0x2D1910, alpha: 0.28),
                hasFoldedEars: false,
                hasStripes: true,
                isTuxedo: false,
                isCalico: false
            )

        case .tuxedo:
            return MochiPalette(
                breed: .tuxedo,
                ink: MochiRGBA(hex: 0x22232D),
                base: MochiRGBA(hex: 0x343847),
                belly: MochiRGBA(hex: 0xFCFCFF),
                rimHighlight: MochiRGBA(hex: 0x8A93B2, alpha: 0.44),
                shade: MochiRGBA(hex: 0x181A26, alpha: 0.48),
                farLimbTint: MochiRGBA(hex: 0x282B39),
                patchA: MochiRGBA(hex: 0x232632),
                patchB: MochiRGBA(hex: 0xFCFCFF),
                earInner: MochiRGBA(hex: 0xF3A6B6),
                blush: MochiRGBA(hex: 0xF4829A),
                nose: MochiRGBA(hex: 0xF28FA3),
                tongue: MochiRGBA(hex: 0xF47296),
                mouthInside: MochiRGBA(hex: 0xBE5472),
                toeBean: MochiRGBA(hex: 0xF3A6B6),
                eyeDark: MochiRGBA(hex: 0x1A1B24),
                eyeIrisWarm: MochiRGBA(hex: 0x4E5670),
                tailTip: MochiRGBA(hex: 0xFCFCFF),
                whisker: MochiRGBA(hex: 0xFFFFFF, alpha: 0.68),
                shadowColor: MochiRGBA(hex: 0x0F111A, alpha: 0.34),
                hasFoldedEars: false,
                hasStripes: false,
                isTuxedo: true,
                isCalico: false
            )

        case .scottishFold:
            return MochiPalette(
                breed: .scottishFold,
                ink: MochiRGBA(hex: 0x2C313F),
                base: MochiRGBA(hex: 0xB2BDD0),
                belly: MochiRGBA(hex: 0xF1F4FA),
                rimHighlight: MochiRGBA(hex: 0xF4F7FC, alpha: 0.68),
                shade: MochiRGBA(hex: 0x70809E, alpha: 0.36),
                farLimbTint: MochiRGBA(hex: 0x99A6BC),
                patchA: MochiRGBA(hex: 0x8B9AB2),
                patchB: MochiRGBA(hex: 0x99A8C0),
                earInner: MochiRGBA(hex: 0xF1B3BE),
                blush: MochiRGBA(hex: 0xF290A5),
                nose: MochiRGBA(hex: 0xE68C9D),
                tongue: MochiRGBA(hex: 0xF47296),
                mouthInside: MochiRGBA(hex: 0xB85670),
                toeBean: MochiRGBA(hex: 0xEFAAB8),
                eyeDark: MochiRGBA(hex: 0x232735),
                eyeIrisWarm: MochiRGBA(hex: 0x5B6885),
                tailTip: MochiRGBA(hex: 0x8B9AB2),
                whisker: MochiRGBA(hex: 0x2C313F, alpha: 0.50),
                shadowColor: MochiRGBA(hex: 0x161924, alpha: 0.28),
                hasFoldedEars: true,
                hasStripes: false,
                isTuxedo: false,
                isCalico: false
            )
        }
    }
}
