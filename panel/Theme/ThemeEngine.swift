import SwiftUI

/// The tonal ramp derived from a single theme color: background is the base hue,
/// containers step lighter, nested/active elements lighter still. No greys, no borders.
struct ThemeRamp {
    let background: Color      // s0 — the base color itself
    let surface: Color         // s1 — widget tiles, list rows
    let surfaceRaised: Color   // s2 — nested elements inside a surface
    let surfaceHigh: Color     // s3 — selected/most-raised nested elements
    let deepBox: Color         // sD — small icon-button backgrounds (mixed toward black)
    let deepBoxForeground: Color
    let foreground: Color      // t1 — primary text
    let foregroundDim: Color   // t2 — secondary text
    let foregroundFaint: Color // t3 — tertiary/label text
    let scrim: Color
    let isDark: Bool
}

enum ThemeEngine {
    static func ramp(hex: String) -> ThemeRamp {
        let base = OKColor(hex: hex)
        let L = base.oklab.L
        let chroma = (base.oklab.a * base.oklab.a + base.oklab.b * base.oklab.b).squareRoot()

        // Text stays black against every theme color; only dark bases (like Ink)
        // flip to white text, since black-on-black would be unreadable. The
        // threshold sits well clear of Ink's L (~0.22) on one side and of the
        // darkest chromatic presets, Lilac and Fern (~0.47), on the other.
        let isDark = L < 0.3

        // Surfaces always mix toward white by a percentage of the base. Very close to either
        // extreme that percentage moves the lightness by very little relative to the headroom
        // available, so give both ends a small nudge — enough to stay clearly visible without
        // turning the surface into a washed-out near-white card or an oversized dark-mode
        // jump. Saturated colors need less help since hue alone already separates the surface
        // from the background. Ink no longer qualifies for the near-black nudge now that it
        // starts off the floor; it gets its separation from the plain percentages.
        let nearWhite = max(0, 0.32 - (1 - L))
        let nearBlack = max(0, 0.18 - L)
        let chromaDamping = max(0.25, 1 - chroma * 3)
        let lift = (nearWhite + nearBlack) * 45 * chromaDamping

        func towardWhite(_ pct: Double) -> Color {
            base.mixed(towardL: 1, amount: min(1, (pct + lift) / 100))
        }
        func towardBlack(_ pct: Double) -> Color {
            base.mixed(towardL: 0, amount: pct / 100)
        }

        // Each step is a percentage of the headroom left between the base and white, so the
        // same percentage travels much further the further the base sits from it — Ink has
        // roughly 0.78 of headroom where Sky has half that and Bone has almost none. Left
        // alone, that makes a tile leap off a dark page and barely lift off a pale one.
        // Scaling the steps by how much headroom there is to spend evens the gap out: the
        // pale bases keep the full step because they need every bit of it, and everything
        // else takes less of a much larger allowance. `nearWhite` is already exactly the
        // "is this base close to white" test, so it does the sorting. Text steps stay
        // untouched — those want all the contrast the headroom allows.
        let surfaceStep: Double = nearWhite > 0 ? 1.0 : (isDark ? 0.3 : 0.42)

        let s0 = base.color
        let s1 = towardWhite(14 * surfaceStep)
        let s2 = towardWhite(28 * surfaceStep)
        let s3 = towardWhite(46 * surfaceStep)
        // Mixing toward black is proportional to the base, so a fixed percentage
        // drops a light theme much further in absolute terms than a dark one.
        // Light themes get the smaller percentage so the step reads as the same
        // shade darker everywhere, rather than as a hole in the brighter themes.
        // Both are kept shallow: this is the page the config panel is cut from,
        // and it wants to read as the same colour a shade down, not as a
        // separate dark object sitting on top of the background.
        let deep = towardBlack(isDark ? 8 : 4.5)

        if isDark {
            return ThemeRamp(
                background: s0, surface: s1, surfaceRaised: s2, surfaceHigh: s3,
                deepBox: deep, deepBoxForeground: towardWhite(96),
                foreground: towardWhite(90), foregroundDim: towardWhite(62), foregroundFaint: towardWhite(42),
                scrim: Color.black.opacity(0.6), isDark: true
            )
        } else {
            return ThemeRamp(
                background: s0, surface: s1, surfaceRaised: s2, surfaceHigh: s3,
                deepBox: deep, deepBoxForeground: s0,
                foreground: towardBlack(88), foregroundDim: towardBlack(30), foregroundFaint: towardBlack(46),
                scrim: Color.black.opacity(0.28), isDark: false
            )
        }
    }
}

struct ThemePreset: Identifiable, Equatable {
    let id: String
    let name: String
    let hex: String
}

enum ThemePresets {
    static let all: [ThemePreset] = [
        ThemePreset(id: "citrus", name: "CITRUS", hex: "#D9C400"),
        ThemePreset(id: "coral", name: "CORAL", hex: "#DD4A2F"),
        ThemePreset(id: "fern", name: "FERN", hex: "#2F7A44"),
        ThemePreset(id: "sky", name: "SKY", hex: "#2F6FA8"),
        ThemePreset(id: "clay", name: "CLAY", hex: "#B9682F"),
        ThemePreset(id: "lilac", name: "LILAC", hex: "#7B52AB"),
        ThemePreset(id: "bone", name: "BONE", hex: "#D8D1BD"),
        // Deliberately not #000000. The background is the floor of the ramp, and
        // components that need to sit *below* it — deepBox, and anything else
        // reading as recessed — have nowhere to go from true black. Starting a
        // little off the floor keeps that headroom.
        ThemePreset(id: "ink", name: "INK", hex: "#1A1A1A"),
    ]
}

private struct ThemeRampKey: EnvironmentKey {
    static let defaultValue = ThemeEngine.ramp(hex: "#2F6FA8")
}

extension EnvironmentValues {
    var theme: ThemeRamp {
        get { self[ThemeRampKey.self] }
        set { self[ThemeRampKey.self] = newValue }
    }
}
