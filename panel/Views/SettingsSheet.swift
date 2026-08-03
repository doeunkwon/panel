import SwiftUI
import SwiftData
import CoreGraphics

struct SettingsSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @Query private var settingsList: [AppSettings]

    /// Where the handle sits, in the wheel's own terms: an angle and a distance
    /// from the middle. Held here rather than derived back out of the stored hex,
    /// because a pick near the centre would lose its hue passing through a
    /// colour with no chroma left to carry one. Both start at zero — the centre
    /// of the wheel, which is exactly `panelDefaultThemeHex`, so on a fresh
    /// install the handle agrees with what the app is already painted in.
    @State private var hueTurns: Double = 0
    @State private var chroma: Double = 0
    @State private var didLoad = false
    @State private var wheelImage: CGImage?

    /// The one lightness every theme is built at, taken from the default colour
    /// itself so the wheel's centre and the app's default can't drift apart.
    ///
    /// A slider used to control this, but a second axis on a colour picker is a
    /// second decision to make, and the ramp derives its own light and dark
    /// steps from whatever base it's given — there was nothing the slider
    /// unlocked that the wheel didn't already cover.
    private static let lightness = OKColor(hex: panelDefaultThemeHex).oklab.L

    /// Chroma at the rim. A wheel run to full strength puts pure primaries on
    /// the outside, and those make for a harsh theme — the whole ramp is built
    /// from this one colour, so a screaming base gives screaming tiles. Stopping
    /// partway keeps the palette soft, and keeps every hue inside sRGB at this
    /// lightness, so nothing clips on the way out.
    private static let rimChroma: Double = 0.09

    private let wheelSize: CGFloat = 208
    private let handleSize: CGFloat = 24

    private var settings: AppSettings? { settingsList.first }
    private var selectedHex: String {
        OKColor.hex(L: Self.lightness, chroma: chroma, hueTurns: hueTurns)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Theme")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(theme.foreground)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foreground)
                        .frame(width: panelIconButtonSize, height: panelIconButtonSize)
                }
            }

            Spacer(minLength: 0)

            wheel.frame(width: wheelSize, height: wheelSize)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .presentationDetents([.height(300)])
        .presentationBackground(theme.surface)
        .presentationDragIndicator(.visible)
        .onAppear(perform: loadStoredColor)
        .task(id: displayScale) {
            // Off the main actor: this is a few hundred thousand colour
            // conversions, and it only has to happen once.
            let size = wheelSize
            let scale = displayScale
            wheelImage = await Task.detached(priority: .userInitiated) {
                Self.renderWheel(diameter: size, scale: scale)
            }.value
        }
    }

    // MARK: - Wheel

    /// Hue runs around the circle, chroma from the centre out to `rimChroma`.
    ///
    /// The image is drawn a pixel at a time rather than assembled from gradient
    /// stops. A gradient wheel has three problems at once: too few stops to
    /// blend smoothly, interpolation that runs through sRGB and dulls the colour
    /// between each pair, and HSB hue spacing that is perceptually uneven — the
    /// greens sprawl across a wide arc where little changes, then blue arrives
    /// all at once. Computing each pixel from its own angle and radius in OKLCh
    /// removes all three: there are no stops to interpolate between, and OKLab's
    /// hue angle is perceptually uniform, so the change is spread evenly around.
    ///
    /// It also means the picture and the picker are the same function — what a
    /// pixel shows is what tapping it stores, with no second colour model in the
    /// middle to fall out of step.
    private var wheel: some View {
        GeometryReader { geo in
            let radius = min(geo.size.width, geo.size.height) / 2
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

            ZStack {
                if let wheelImage {
                    // Clipped in SwiftUI rather than in the bitmap so the rim
                    // gets antialiased instead of coming out as stair-steps.
                    Image(decorative: wheelImage, scale: displayScale)
                        .resizable()
                        .clipShape(Circle())
                } else {
                    Circle().fill(theme.surfaceRaised)
                }

                Circle()
                    .fill(Color(hex: selectedHex))
                    .frame(width: handleSize, height: handleSize)
                    .overlay { Circle().strokeBorder(.black, lineWidth: 4) }
                    .position(handlePosition(center: center, radius: radius))
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        updateSelection(at: value.location, center: center, radius: radius)
                    }
            )
        }
    }

    /// Rendered once at the size and scale it will be shown at. Nothing about it
    /// depends on the selection — only the handle moves — so it never needs
    /// redrawing while dragging.
    nonisolated private static func renderWheel(diameter: CGFloat, scale: CGFloat) -> CGImage? {
        let side = Int((diameter * scale).rounded())
        guard side > 0 else { return nil }

        let radius = Double(side) / 2
        var pixels = [UInt8](repeating: 0, count: side * side * 4)

        for y in 0..<side {
            for x in 0..<side {
                let dx = Double(x) + 0.5 - radius
                let dy = Double(y) + 0.5 - radius
                // Clamped rather than skipped past the rim: the corners are
                // clipped away anyway, and clamping keeps the edge pixels a
                // solid colour for the antialiased clip to blend against.
                let distance = min(((dx * dx + dy * dy).squareRoot()) / radius, 1)
                var angle = atan2(dy, dx)
                if angle < 0 { angle += 2 * .pi }

                let (r, g, b) = OKColor.srgb(
                    L: lightness,
                    chroma: distance * rimChroma,
                    hueTurns: angle / (2 * .pi)
                )
                let i = (y * side + x) * 4
                pixels[i] = UInt8((r * 255).rounded())
                pixels[i + 1] = UInt8((g * 255).rounded())
                pixels[i + 2] = UInt8((b * 255).rounded())
                pixels[i + 3] = 255
            }
        }

        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: side,
            height: side,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    private func handlePosition(center: CGPoint, radius: CGFloat) -> CGPoint {
        // Zero is at 3 o'clock, sweeping clockwise — the same convention
        // `renderWheel` uses when it reads a pixel's angle, so the handle always
        // sits on its own colour.
        let angle = hueTurns * 2 * .pi
        let distance = radius * (chroma / Self.rimChroma)
        return CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
    }

    private func updateSelection(at point: CGPoint, center: CGPoint, radius: CGFloat) {
        let dx = point.x - center.x
        let dy = point.y - center.y
        // Past the rim the pick clamps to full chroma rather than being ignored,
        // so a drag that runs off the wheel keeps tracking its hue.
        let distance = min((dx * dx + dy * dy).squareRoot(), radius)
        var angle = atan2(dy, dx)
        if angle < 0 { angle += 2 * .pi }

        hueTurns = angle / (2 * .pi)
        chroma = radius > 0 ? (distance / radius) * Self.rimChroma : 0
        apply()
    }

    // MARK: - Storage

    private func apply() {
        let hex = selectedHex
        if let settings {
            settings.themeColorHex = hex
        } else {
            modelContext.insert(AppSettings(themeColorHex: hex))
        }
    }

    /// Seeds the handle from the stored colour so the sheet opens on the theme
    /// in use rather than jumping to a default the moment it's shown. Read
    /// straight out of OKLab, which is where the wheel's own coordinates live —
    /// lightness is discarded, since it's fixed, so a colour stored at some
    /// other lightness still lands where its hue and chroma say it belongs.
    private func loadStoredColor() {
        guard !didLoad, let hex = settings?.themeColorHex else { return }
        didLoad = true
        let lab = OKColor(hex: hex).oklab
        chroma = min((lab.a * lab.a + lab.b * lab.b).squareRoot(), Self.rimChroma)
        var angle = atan2(lab.b, lab.a)
        if angle < 0 { angle += 2 * .pi }
        hueTurns = angle / (2 * .pi)
    }
}

#Preview("Settings") {
    SettingsSheet()
        .modelContainer(PreviewSupport.makeContainer())
        .environment(\.theme, ThemeEngine.ramp(hex: panelDefaultThemeHex))
}
