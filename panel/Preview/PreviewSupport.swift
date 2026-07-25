import SwiftData
import Foundation

/// Seeds an in-memory ModelContainer with sample goals/entries/widgets so the
/// SwiftUI canvas has something realistic to render — mirrors the design mock's demo data.
@MainActor
enum PreviewSupport {
    static func makeContainer(themeHex: String = "#2F6FA8") -> ModelContainer {
        let container = try! ModelContainer(
            for: Goal.self, Entry.self, Widget.self, AppSettings.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let now = Date()
        func days(_ n: Double) -> Date { now.addingTimeInterval(n * 86400) }

        let pullUps = Goal(name: "PULL-UPS", measurementType: .amount, unit: "REPS", polarity: .moreBetter, target: .floor(20), period: .day)
        context.insert(pullUps)
        context.insert(Entry(timestamp: now, value: 15, goal: pullUps))
        context.insert(Widget(viewType: .tally, size: .small, sortIndex: 0, goal: pullUps))

        let drink = Goal(name: "LAST DRINK", measurementType: .occurrence, polarity: .lessBetter, target: .none, period: .allTime)
        context.insert(drink)
        context.insert(Entry(timestamp: days(-6.17), goal: drink))
        context.insert(Widget(viewType: .elapsed, size: .small, sortIndex: 1, goal: drink))

        // Window chosen so the seeded series straddles it — early readings miss
        // high and later ones land inside, so the trend grid actually shows both
        // the hit and miss dot tones rather than a single flat colour.
        let weight = Goal(name: "WEIGHT", measurementType: .level, unit: "KG", polarity: .lessBetter, target: .window(81, 82), period: .rollingN(30))
        context.insert(weight)
        let series: [Double] = [82.4, 82.1, 82.6, 82.2, 81.9, 82.3, 82.0, 81.7, 82.1, 81.8,
                                 82.2, 81.6, 81.9, 82.0, 81.5, 81.8, 81.4, 81.9, 81.6, 81.3,
                                 81.7, 81.5, 81.2, 81.6, 81.3, 81.1, 81.5, 81.2, 81.6, 81.4]
        for (i, v) in series.enumerated() {
            context.insert(Entry(timestamp: days(Double(i - series.count)), value: v, goal: weight))
        }
        context.insert(Widget(viewType: .trend, size: .wide, sortIndex: 2, goal: weight))

        let run = Goal(name: "RUN", measurementType: .occurrence, polarity: .moreBetter, target: .floor(4), period: .week)
        context.insert(run)
        for i in stride(from: 0, to: 126, by: 3) {
            context.insert(Entry(timestamp: days(Double(-i)), goal: run))
        }
        context.insert(Widget(viewType: .heatmap, size: .large, sortIndex: 3, goal: run))

        let journal = Goal(name: "JOURNAL", measurementType: .occurrence, polarity: .moreBetter, target: .floor(1), period: .day)
        context.insert(journal)
        for i in 0..<14 {
            context.insert(Entry(timestamp: days(Double(-i)), goal: journal))
        }
        context.insert(Widget(viewType: .streak, size: .wide, sortIndex: 4, goal: journal))

        let notes = Goal(name: "FIELD NOTES", measurementType: .note, polarity: .moreBetter, target: .none, period: .allTime)
        context.insert(notes)
        let entryTexts = [
            "Left knee fine on the stairs today.",
            "Weighed before coffee, as usual.",
            "Phone out of the bedroom. Lights off 23:40.",
            "Slept 5h40. Cut the morning run to 3km.",
        ]
        for (i, text) in entryTexts.enumerated() {
            context.insert(Entry(timestamp: days(Double(-i) * 0.3), note: text, goal: notes))
        }
        context.insert(Widget(viewType: .log, size: .large, sortIndex: 5, goal: notes))

        context.insert(AppSettings(themeColorHex: themeHex))
        try? context.save()

        return container
    }
}
