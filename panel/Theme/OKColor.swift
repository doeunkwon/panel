import SwiftUI
import UIKit

struct OKLab {
    var L: Double
    var a: Double
    var b: Double
}

struct OKColor {
    let oklab: OKLab
    let color: Color

    nonisolated init(hex: String) {
        let rgb = OKColor.parseHex(hex)
        oklab = OKColor.toOklab(rgb)
        color = Color(red: rgb.0, green: rgb.1, blue: rgb.2)
    }

    /// Mixes toward `targetL` (1 = white, 0 = black), scaling chroma down by the same amount —
    /// mathematically equivalent to CSS `color-mix(in oklch, white/black X%, base)` since the
    /// mix target is achromatic, so hue is preserved and only lightness/chroma move.
    func mixed(towardL targetL: Double, amount: Double) -> Color {
        let t = min(max(amount, 0), 1)
        let mixed = OKLab(
            L: oklab.L + (targetL - oklab.L) * t,
            a: oklab.a * (1 - t),
            b: oklab.b * (1 - t)
        )
        let rgb = OKColor.toRGB(mixed)
        return Color(red: rgb.0, green: rgb.1, blue: rgb.2)
    }

    /// sRGB components for a colour named in OKLCh — the polar form of OKLab,
    /// where chroma is distance from grey and hue is an angle. That's the colour
    /// wheel's own geometry, so the picker can hand its radius and angle
    /// straight in without a second colour model in between.
    ///
    /// Out-of-gamut combinations clamp per channel on the way to sRGB, which
    /// shifts the hue slightly; keeping chroma modest avoids it.
    nonisolated static func srgb(L: Double, chroma: Double, hueTurns: Double) -> (Double, Double, Double) {
        let angle = hueTurns * 2 * .pi
        return toRGB(OKLab(L: L, a: chroma * cos(angle), b: chroma * sin(angle)))
    }

    /// The most chroma this hue can carry at this lightness and still land
    /// inside sRGB. It varies enormously between hues — yellows and greens hold
    /// far more than blues and violets — so a single flat ceiling has to be low
    /// enough for the narrowest hue, which leaves every other one washed out.
    ///
    /// Found by bisection because the gamut boundary has no closed form: the
    /// test is just whether the linear components come back within 0...1.
    nonisolated static func maxChroma(L: Double, hueTurns: Double) -> Double {
        var inside = 0.0
        var outside = 0.4
        for _ in 0..<20 {
            let mid = (inside + outside) / 2
            if isInGamut(L: L, chroma: mid, hueTurns: hueTurns) {
                inside = mid
            } else {
                outside = mid
            }
        }
        return inside
    }

    nonisolated private static func isInGamut(L: Double, chroma: Double, hueTurns: Double) -> Bool {
        let angle = hueTurns * 2 * .pi
        let (r, g, b) = toLinearRGB(OKLab(L: L, a: chroma * cos(angle), b: chroma * sin(angle)))
        return r >= 0 && r <= 1 && g >= 0 && g <= 1 && b >= 0 && b <= 1
    }

    nonisolated static func hex(L: Double, chroma: Double, hueTurns: Double) -> String {
        let (r, g, b) = srgb(L: L, chroma: chroma, hueTurns: hueTurns)
        return String(
            format: "#%02X%02X%02X",
            Int((r * 255).rounded()),
            Int((g * 255).rounded()),
            Int((b * 255).rounded())
        )
    }

    nonisolated private static func parseHex(_ hex: String) -> (Double, Double, Double) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        guard cleaned.count == 6 else { return (0, 0, 0) }
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        return (r, g, b)
    }

    nonisolated private static func srgbToLinear(_ c: Double) -> Double {
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    nonisolated private static func linearToSrgb(_ c: Double) -> Double {
        let clamped = min(max(c, 0), 1)
        return clamped <= 0.0031308 ? clamped * 12.92 : 1.055 * pow(clamped, 1 / 2.4) - 0.055
    }

    nonisolated private static func toOklab(_ rgb: (Double, Double, Double)) -> OKLab {
        let r = srgbToLinear(rgb.0), g = srgbToLinear(rgb.1), b = srgbToLinear(rgb.2)
        let l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
        let m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
        let s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
        let l_ = cbrt(l), m_ = cbrt(m), s_ = cbrt(s)
        return OKLab(
            L: 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
            a: 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
            b: 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
        )
    }

    /// Left unclamped on purpose — components outside 0...1 are how the gamut
    /// test knows a colour doesn't exist in sRGB.
    nonisolated private static func toLinearRGB(_ lab: OKLab) -> (Double, Double, Double) {
        let l_ = lab.L + 0.3963377774 * lab.a + 0.2158037573 * lab.b
        let m_ = lab.L - 0.1055613458 * lab.a - 0.0638541728 * lab.b
        let s_ = lab.L - 0.0894841775 * lab.a - 1.2914855480 * lab.b
        let l = l_ * l_ * l_, m = m_ * m_ * m_, s = s_ * s_ * s_
        return (
            4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
        )
    }

    nonisolated private static func toRGB(_ lab: OKLab) -> (Double, Double, Double) {
        let (r, g, b) = toLinearRGB(lab)
        return (linearToSrgb(r), linearToSrgb(g), linearToSrgb(b))
    }
}

extension Color {
    init(hex: String) {
        self = OKColor(hex: hex).color
    }

    var hexString: String {
        let ui = UIColor(self)
        guard let components = ui.cgColor.components, components.count >= 3 else { return "#000000" }
        let r = Int((components[0] * 255).rounded())
        let g = Int((components[1] * 255).rounded())
        let b = Int((components[2] * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
