import SwiftUI
import SwiftData

struct SettingsSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [AppSettings]

    private var settings: AppSettings? { settingsList.first }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Theme")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(theme.foreground)
                Spacer()
                Button("Close") { dismiss() }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.foregroundDim)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(theme.surfaceRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                ForEach(ThemePresets.all) { preset in
                    ThemeSwatchButton(
                        preset: preset,
                        isSelected: settings?.themeColorHex.uppercased() == preset.hex.uppercased(),
                        action: { select(preset) }
                    )
                }
            }
        }
        .padding(16)
        .presentationDetents([.height(220)])
        .presentationBackground(theme.surface)
        .presentationDragIndicator(.visible)
    }

    private func select(_ preset: ThemePreset) {
        if let settings {
            settings.themeColorHex = preset.hex
        } else {
            modelContext.insert(AppSettings(themeColorHex: preset.hex))
        }
    }
}

#Preview("Settings") {
    SettingsSheet()
        .modelContainer(PreviewSupport.makeContainer())
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F6FA8"))
}

private struct ThemeSwatchButton: View {
    let preset: ThemePreset
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.theme) private var theme
    private var ramp: ThemeRamp { ThemeEngine.ramp(hex: preset.hex) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(ramp.background)
                    .frame(height: 26)
                    .overlay(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(ramp.surfaceRaised)
                            .frame(height: 9)
                            .padding(3)
                    }
                Text(preset.name)
                    .font(.system(size: 8.5, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(isSelected ? theme.foreground : theme.foregroundFaint)
            }
            .padding(8)
            .background(isSelected ? theme.surfaceHigh : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}
