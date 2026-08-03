import SwiftUI

/// The tonal ramp derived from a single theme color. The base hue is what
/// containers are made of; the page sits a step *below* it and everything nested
/// inside a container steps above. No greys, no borders.
struct ThemeRamp {
    let background: Color      // the page — the base hue taken down a step
    let surface: Color         // s0 — the base hue itself: widget tiles, cards, list rows
    let surfaceRaised: Color   // s1 — nested elements inside a surface
    let surfaceHigh: Color     // s2 — selected/most-raised nested elements
    let deepBox: Color         // sD — recessed panels, below even the page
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

        // Text stays black against lighter theme colors and flips to white below
        // this, since black-on-dark would be unreadable. Now that any colour can
        // be picked rather than one of a handful, the crossover has to sit where
        // black type genuinely stops holding up — around the middle of the
        // range — rather than only catching the near-black end.
        let isDark = L < 0.5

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

        // The base hue is what a container is made of, not what the page is, so
        // the nested steps climb from it directly and the page drops below it.
        let s0 = base.color
        let s1 = towardWhite(14 * surfaceStep)
        let s2 = towardWhite(28 * surfaceStep)

        // Mixing toward black is proportional to the base, so a fixed percentage
        // drops a light theme much further in absolute terms than a dark one.
        // Light themes get the smaller percentage so the drop reads as the same
        // shade everywhere rather than as a hole in the brighter themes. Kept
        // shallow either way: the page is meant to read as the theme colour
        // sitting one step back, not as a dark surround the tiles float on.
        let pageDrop: Double = isDark ? 7 : 3.5
        let page = towardBlack(pageDrop)
        // A recessed panel takes the page's drop and then a further step, so it
        // always lands below the page however the page itself is tuned. The
        // extra step is small: the panel wants to read as the page pressed in,
        // not as a dark slab laid on top of it.
        let deep = towardBlack(pageDrop + (isDark ? 4 : 2.25))

        if isDark {
            return ThemeRamp(
                background: page, surface: s0, surfaceRaised: s1, surfaceHigh: s2,
                deepBox: deep, deepBoxForeground: towardWhite(96),
                foreground: towardWhite(90), foregroundDim: towardWhite(62), foregroundFaint: towardWhite(42),
                scrim: Color.black.opacity(0.6), isDark: true
            )
        } else {
            return ThemeRamp(
                background: page, surface: s0, surfaceRaised: s1, surfaceHigh: s2,
                deepBox: deep, deepBoxForeground: s0,
                foreground: towardBlack(88), foregroundDim: towardBlack(30), foregroundFaint: towardBlack(46),
                scrim: Color.black.opacity(0.28), isDark: false
            )
        }
    }
}

/// The colour a fresh install opens on, and the fallback when no theme has been
/// stored yet. Any hex works now that the picker is a wheel — this is only a
/// starting point, not one of a fixed set.
let panelDefaultThemeHex = "#2F6FA8"

private struct ThemeRampKey: EnvironmentKey {
    static let defaultValue = ThemeEngine.ramp(hex: "#2F6FA8")
}

extension EnvironmentValues {
    var theme: ThemeRamp {
        get { self[ThemeRampKey.self] }
        set { self[ThemeRampKey.self] = newValue }
    }
}
