import SwiftUI
import SwiftData
import UIKit

struct SettingsSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [AppSettings]

    /// Hue and saturation come off the wheel, lightness off the slider beneath
    /// it. Keeping them here rather than deriving them back out of the stored
    /// hex means a tap near the middle doesn't lose its hue on the way through
    /// a colour with no saturation left to carry one.
    @State private var hue: Double = 0.58
    @State private var saturation: Double = 0.72
    @State private var brightness: Double = 0.66
    @State private var didLoad = false

    private var settings: AppSettings? { settingsList.first }
    private var selectedHex: String { Self.hex(hue: hue, saturation: saturation, brightness: brightness) }
    private var previewRamp: ThemeRamp { ThemeEngine.ramp(hex: selectedHex) }

    /// The wheel sets the width for everything under it, so the bar lines up
    /// with its edges instead of floating at some other measure.
    private let wheelSize: CGFloat = 208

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

            VStack(spacing: 24) {
                wheel.frame(width: wheelSize, height: wheelSize)
                lightnessSlider.frame(width: wheelSize, height: 26)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .presentationDetents([.height(360)])
        .presentationBackground(theme.surface)
        .presentationDragIndicator(.visible)
        .onAppear(perform: loadStoredColor)
    }

    // MARK: - Wheel

    /// Saturation at the rim. A full-strength wheel puts pure primaries on the
    /// outside, and those make for a harsh theme — the whole ramp is built from
    /// this one colour, so a screaming base gives screaming tiles. Stopping the
    /// wheel partway keeps the palette soft, and costs nothing real: the tones
    /// past this point are ones you'd never want the app painted in.
    private static let rimSaturation: Double = 0.5

    /// Hue runs around the circle, saturation from the centre out to
    /// `rimSaturation`. The white centre is the saturation ramp and the black
    /// overlay is lightness, so what the wheel shows always matches what a tap
    /// on it would produce.
    private var wheel: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let radius = side / 2
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

            ZStack {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: stride(from: 0.0, through: 1.0, by: 1.0 / 24).map {
                                Color(hue: $0, saturation: Self.rimSaturation, brightness: 1)
                            },
                            center: .center
                        )
                    )
                    .overlay {
                        Circle().fill(
                            RadialGradient(
                                colors: [.white, .white.opacity(0)],
                                center: .center,
                                startRadius: 0,
                                endRadius: radius
                            )
                        )
                    }
                    .overlay { Circle().fill(.black.opacity(1 - brightness)) }

                // The handle carries the picked colour, ringed in whichever end
                // of the scale that colour isn't, so it stays visible anywhere
                // on the wheel including dead centre and full black.
                Circle()
                    .fill(Color(hue: hue, saturation: saturation, brightness: brightness))
                    .frame(width: 22, height: 22)
                    .overlay {
                        Circle().strokeBorder(previewRamp.isDark ? .white : .black, lineWidth: 2)
                    }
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

    private func handlePosition(center: CGPoint, radius: CGFloat) -> CGPoint {
        // No quarter-turn offset here: `AngularGradient` puts its first colour
        // at 3 o'clock and sweeps clockwise, which is exactly what an angle of
        // zero means in this coordinate space. Rotating either one to start at
        // 12 o'clock would leave the handle a quarter turn from its own colour.
        let angle = hue * 2 * .pi
        // The rim is `rimSaturation`, not 1, so the radius covers that range
        // rather than the full one — otherwise the handle sits at half the
        // distance out from the colour it actually represents.
        let distance = radius * (saturation / Self.rimSaturation)
        return CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
    }

    private func updateSelection(at point: CGPoint, center: CGPoint, radius: CGFloat) {
        let dx = point.x - center.x
        let dy = point.y - center.y
        // Past the rim the pick clamps to full saturation rather than being
        // ignored, so a drag that runs off the wheel keeps tracking its hue.
        let distance = min((dx * dx + dy * dy).squareRoot(), radius)
        // Matches the gradient's own zero at 3 o'clock, sweeping clockwise.
        var angle = atan2(dy, dx)
        if angle < 0 { angle += 2 * .pi }

        hue = angle / (2 * .pi)
        saturation = radius > 0 ? (distance / radius) * Self.rimSaturation : 0
        apply()
    }

    // MARK: - Lightness

    /// The wheel can only reach hue and saturation; lightness is what decides
    /// whether a theme is dark, so it needs its own control.
    private var lightnessSlider: some View {
        GeometryReader { geo in
            // The handle travels between the bar's inset edges rather than its
            // full width, so at either extreme it sits inside the track instead
            // of hanging off the end of it.
            let knob = geo.size.height
            let travel = max(geo.size.width - knob, 1)

            ZStack(alignment: .leading) {
                LinearGradient(
                    colors: [.black, Color(hue: hue, saturation: saturation, brightness: 1)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .clipShape(Capsule())
                .animation(.default, value: hue)

                Circle()
                    .fill(Color(hue: hue, saturation: saturation, brightness: brightness))
                    .overlay { Circle().strokeBorder(previewRamp.isDark ? .white : .black, lineWidth: 2) }
                    .frame(width: knob, height: knob)
                    .offset(x: travel * brightness)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // Measured against the handle's travel, not the bar's
                        // width, so the point under your finger is the value.
                        brightness = min(max((value.location.x - knob / 2) / travel, 0), 1)
                        apply()
                    }
            )
        }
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

    /// Seeds the controls from the stored colour so the sheet opens on the theme
    /// in use rather than jumping to a default the moment it's shown.
    private func loadStoredColor() {
        guard !didLoad, let hex = settings?.themeColorHex else { return }
        didLoad = true
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(OKColor(hex: hex).color).getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return }
        hue = h
        saturation = s
        brightness = b
    }

    private static func hex(hue: Double, saturation: Double, brightness: Double) -> String {
        let color = UIColor(hue: hue, saturation: saturation, brightness: brightness, alpha: 1)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(
            format: "#%02X%02X%02X",
            Int((r * 255).rounded()),
            Int((g * 255).rounded()),
            Int((b * 255).rounded())
        )
    }
}

#Preview("Settings") {
    SettingsSheet()
        .modelContainer(PreviewSupport.makeContainer())
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F6FA8"))
}
