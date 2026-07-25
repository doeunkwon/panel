import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [AppSettings]

    private var themeHex: String {
        settingsList.first?.themeColorHex ?? "#2F6FA8"
    }

    private var ramp: ThemeRamp { ThemeEngine.ramp(hex: themeHex) }

    var body: some View {
        DashboardView()
            .environment(\.theme, ramp)
            .preferredColorScheme(ramp.isDark ? .dark : .light)
            .onAppear(perform: bootstrapSettings)
    }

    private func bootstrapSettings() {
        guard settingsList.isEmpty else { return }
        modelContext.insert(AppSettings())
    }
}

#Preview("Root — Sky") {
    RootView()
        .modelContainer(PreviewSupport.makeContainer())
}

#Preview("Root — Ink") {
    RootView()
        .modelContainer(PreviewSupport.makeContainer(themeHex: "#000000"))
}

#Preview("Root — Bone") {
    RootView()
        .modelContainer(PreviewSupport.makeContainer(themeHex: "#D8D1BD"))
}
