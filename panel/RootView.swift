import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [AppSettings]

    private var themeHex: String {
        settingsList.first?.themeColorHex ?? panelDefaultThemeHex
    }

    private var ramp: ThemeRamp { ThemeEngine.ramp(hex: themeHex) }

    var body: some View {
        DashboardView()
            .environment(\.theme, ramp)
            // Paints the window itself. Every other background in the app is
            // applied inside something — a scroll view, a sheet — and stops at
            // that thing's bounds, so anywhere the system opens a gap falls
            // through to its own white. The strip the keyboard leaves under a
            // lifted sheet is one such gap.
            .background(ramp.background.ignoresSafeArea())
            .preferredColorScheme(.light)
            .onAppear(perform: bootstrapSettings)
    }

    private func bootstrapSettings() {
        guard settingsList.isEmpty else { return }
        modelContext.insert(AppSettings())
    }
}

#Preview("Root") {
    RootView()
        .modelContainer(PreviewSupport.makeContainer())
}
