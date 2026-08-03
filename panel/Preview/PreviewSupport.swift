import Foundation
import SwiftData

enum PreviewSupport {
    @MainActor
    static func makeContainer(themeHex: String = panelDefaultThemeHex) -> ModelContainer {
        let container = try! ModelContainer(
            for: Widget.self, Entry.self, AppSettings.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        context.insert(AppSettings(themeColorHex: themeHex))

        let now = Date()
        func days(_ n: Double) -> Date { now.addingTimeInterval(n * 86400) }

        func tile(_ name: String, _ view: ViewType, _ size: WidgetSize, unit: String? = nil, target: Target = .none, sortIndex: Int) -> Widget {
            let widget = Widget(name: name, viewType: view, size: size, unit: unit, target: target, sortIndex: sortIndex)
            context.insert(widget)
            return widget
        }

        let pullUps = tile("Pull-ups", .tally, .small, unit: "Reps", target: .floor(20), sortIndex: 0)
        for i in 0..<15 {
            context.insert(Entry(timestamp: now.addingTimeInterval(Double(-i) * 120), widget: pullUps))
        }

        let drink = tile("Last drink", .elapsed, .small, sortIndex: 1)
        context.insert(Entry(timestamp: days(-6.17), widget: drink))

        // Window chosen so the seeded series straddles it — early readings miss
        // high and later ones land inside, so the chart shows the line crossing
        // into the band rather than running clear of it the whole way.
        let weight = tile("Weight", .trend, .wide, unit: "kg", target: .window(81, 82), sortIndex: 2)
        let series: [Double] = [82.4, 82.1, 82.6, 82.2, 81.9, 82.3, 82.0, 81.7, 82.1, 81.8,
                                82.2, 81.6, 81.9, 82.0, 81.5, 81.8, 81.4, 81.9, 81.6, 81.3,
                                81.7, 81.5, 81.2, 81.6, 81.3, 81.1, 81.5, 81.2, 81.6, 81.4]
        for (i, v) in series.enumerated() {
            context.insert(Entry(timestamp: days(Double(i - series.count)), value: v, widget: weight))
        }

        let run = tile("Run", .heatmap, .large, target: .floor(2), sortIndex: 3)
        for i in stride(from: 0, to: 126, by: 3) {
            context.insert(Entry(timestamp: days(Double(-i)), widget: run))
            if i.isMultiple(of: 6) {
                context.insert(Entry(timestamp: days(Double(-i) + 0.2), widget: run))
            }
        }

        let journal = tile("Journal", .streak, .wide, sortIndex: 4)
        for i in 0..<14 {
            context.insert(Entry(timestamp: days(Double(-i)), widget: journal))
        }

        let notes = tile("Notes", .log, .large, sortIndex: 5)
        let entryTexts = [
            "Left knee fine on the stairs today.",
            "Weighed before coffee, as usual.",
            "Phone out of the bedroom. Lights off 23:40.",
            "Slept 5h40. Cut the morning run to 3km.",
        ]
        for (i, text) in entryTexts.enumerated() {
            context.insert(Entry(timestamp: days(Double(-i) * 0.4), note: text, widget: notes))
        }

        return container
    }
}
