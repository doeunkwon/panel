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
}

enum ThemeEngine {
    static func ramp(hex: String) -> ThemeRamp {
        let base = OKColor(hex: hex)
        let L = base.oklab.L
        let chroma = (base.oklab.a * base.oklab.a + base.oklab.b * base.oklab.b).squareRoot()

        // Surfaces mix toward white by a percentage of the base. Close to white that
        // percentage moves the lightness by very little relative to the headroom left, so
        // give that end a nudge — enough to stay clearly visible without turning the surface
        // into a washed-out near-white card. Saturated colors need less help since hue alone
        // already separates the surface from the background. There's no matching nudge at the
        // dark end: the picker builds every theme at one fixed lightness, so no base ever
        // lands near black.
        let nearWhite = max(0, 0.32 - (1 - L))
        let chromaDamping = max(0.25, 1 - chroma * 3)
        let lift = nearWhite * 45 * chromaDamping

        func towardWhite(_ pct: Double) -> Color {
            base.mixed(towardL: 1, amount: min(1, (pct + lift) / 100))
        }
        func towardBlack(_ pct: Double) -> Color {
            base.mixed(towardL: 0, amount: pct / 100)
        }

        // Each step is a percentage of the headroom left between the base and white, so the
        // same percentage travels further the further the base sits from it. Scaling the
        // steps by how much headroom there is to spend evens that out: a base close to white
        // keeps the full step because it needs every bit of it, and everything else takes
        // less of a much larger allowance. `nearWhite` is already exactly the "is this base
        // close to white" test, so it does the sorting. Text steps stay untouched — those
        // want all the contrast the headroom allows.
        let surfaceStep: Double = nearWhite > 0 ? 1.0 : 0.42

        // The base hue is what a container is made of, not what the page is, so
        // the nested steps climb from it directly and the page drops below it.
        let s0 = base.color
        let s1 = towardWhite(14 * surfaceStep)
        let s2 = towardWhite(28 * surfaceStep)

        // Kept shallow: the page is meant to read as the theme colour sitting one
        // step back, not as a dark surround the tiles float on.
        let pageDrop: Double = 3.5
        let page = towardBlack(pageDrop)
        // A recessed panel takes the page's drop and then a further step, so it
        // always lands below the page however the page itself is tuned. The
        // extra step is small: the panel wants to read as the page pressed in,
        // not as a dark slab laid on top of it.
        let deep = towardBlack(pageDrop + 2.25)

        // Type is always black — mixed toward it rather than set to it, so it
        // carries the theme's hue like everything else. There is no light-text
        // counterpart: the picker builds every theme at one fixed lightness, so
        // no base can land dark enough to need one.
        return ThemeRamp(
            background: page, surface: s0, surfaceRaised: s1, surfaceHigh: s2,
            deepBox: deep, deepBoxForeground: s0,
            foreground: towardBlack(88), foregroundDim: towardBlack(30), foregroundFaint: towardBlack(46),
            scrim: Color.black.opacity(0.28)
        )
    }
}

/// The colour a fresh install opens on, and the fallback when no theme has been
/// stored yet. Dead centre of the wheel: saturation zero, so it's a neutral at
/// the picker's default lightness. Opening the sheet on a fresh install finds
/// the handle in the middle with every hue an equal drag away, rather than
/// parked on one the app chose for you.
///
/// `nonisolated` because the project defaults globals to the main actor, and
/// this one is read from places that aren't on it: a model's stored-property
/// default and a default argument, both of which are evaluated outside any
/// actor. It's an immutable `String`, so there's nothing to protect.
nonisolated let panelDefaultThemeHex = "#A8A8A8"

private struct ThemeRampKey: EnvironmentKey {
    static let defaultValue = ThemeEngine.ramp(hex: panelDefaultThemeHex)
}

extension EnvironmentValues {
    var theme: ThemeRamp {
        get { self[ThemeRampKey.self] }
        set { self[ThemeRampKey.self] = newValue }
    }
}
