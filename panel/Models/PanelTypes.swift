import Foundation

enum MeasurementType: String, Codable, CaseIterable, Identifiable {
    case occurrence, amount, level, note
    var id: String { rawValue }

    var label: String {
        switch self {
        case .occurrence: return "Occurrence"
        case .amount: return "Amount"
        case .level: return "Level"
        case .note: return "Note"
        }
    }
}

enum Polarity: String, Codable, CaseIterable {
    case moreBetter, lessBetter, neutral

    var label: String {
        switch self {
        case .moreBetter: return "More is better"
        case .lessBetter: return "Less is better"
        case .neutral: return "Neutral"
        }
    }
}

enum TargetKind: String, Codable, CaseIterable {
    case none, floor, ceiling, window

    var label: String {
        switch self {
        case .none: return "None"
        case .floor: return "Floor"
        case .ceiling: return "Ceiling"
        case .window: return "Window"
        }
    }

}

enum Target: Equatable {
    case none
    case floor(Double)
    case ceiling(Double)
    case window(Double, Double)

    var kind: TargetKind {
        switch self {
        case .none: return .none
        case .floor: return .floor
        case .ceiling: return .ceiling
        case .window: return .window
        }
    }

    var isSet: Bool { kind != .none }
}

enum PeriodKind: String, Codable, CaseIterable {
    case day, week, month, rollingN, allTime
}

enum Period: Equatable {
    case day, week, month
    case rollingN(Int)
    case allTime

    static let rollingDefault = 30

    var kind: PeriodKind {
        switch self {
        case .day: return .day
        case .week: return .week
        case .month: return .month
        case .rollingN: return .rollingN
        case .allTime: return .allTime
        }
    }

    var label: String {
        switch self {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .rollingN(let n): return "Roll \(n)"
        case .allTime: return "All-time"
        }
    }

    var unitNoun: String {
        switch self {
        case .day, .rollingN: return "days"
        case .week: return "weeks"
        case .month: return "months"
        case .allTime: return "all-time"
        }
    }

    static let allKinds: [Period] = [.day, .week, .month, .rollingN(rollingDefault), .allTime]
}

enum ViewType: String, Codable, CaseIterable, Identifiable {
    case tally, streak, elapsed, trend, heatmap, log
    var id: String { rawValue }

    var label: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// One plain sentence each, held to roughly the same length so the cards
    /// that carry them wrap to the same depth and read as a set.
    var detail: String {
        switch self {
        case .tally: return "Your running total so far."
        case .streak: return "How long you've kept it up."
        case .elapsed: return "Time since the last entry."
        case .trend: return "The direction, over time."
        case .heatmap: return "Each day, hit or missed."
        case .log: return "The most recent entries."
        }
    }

    var systemImage: String {
        switch self {
        case .tally: return "number"
        case .streak: return "flame"
        case .elapsed: return "timer"
        case .trend: return "chart.line.uptrend.xyaxis"
        case .heatmap: return "square.grid.3x3.fill"
        case .log: return "list.bullet"
        }
    }
}

extension ViewType {
    /// What a logged entry means relative to the ones before it — the one thing
    /// a view genuinely can't infer for itself. Offered in each view's own
    /// language, and resolved to a stored `MeasurementType` on save, so the
    /// model and every aggregation stay exactly as they were. A single option
    /// means there's nothing to ask.
    var entryModes: [EntryModeOption] {
        switch self {
        case .tally:
            return [.init(mode: .count, label: "Count logs"),
                    .init(mode: .sum, label: "Sum amounts")]
        case .streak:
            return [.init(mode: .count, label: "Logged at all"),
                    .init(mode: .reading, label: "Reading on target")]
        case .trend:
            return [.init(mode: .reading, label: "Each reading"),
                    .init(mode: .sum, label: "Daily total")]
        case .heatmap, .elapsed, .log:
            // A heatmap shades days by how much happened in them, and a tap on
            // one logs a bare occurrence — there is no amount to sum, so there
            // is no second way to read an entry.
            return [.init(mode: .count, label: "Count logs")]
        }
    }

    /// Which target shapes this view can actually honour, given how it's reading
    /// entries. A view that can't act on a shape doesn't offer it, rather than
    /// accepting one and quietly doing something else with it.
    func targetKinds(for mode: EntryMode) -> [TargetKind] {
        switch self {
        case .tally, .trend:
            // Both draw against a bound directly — a floor or ceiling as a line,
            // a window as a band — so every shape means something.
            return TargetKind.allCases
        case .heatmap:
            // A cell asks one question: did this day reach the bar? That is a
            // floor by construction. A ceiling would light the day brightest
            // exactly when it was blown, and a window's upper bound has nowhere
            // to be read, leaving it to behave as a floor under another name.
            return [.none, .floor]
        case .streak:
            // Counting logs never consults the target at all. Testing a reading
            // consults nothing else — so a target isn't optional there, since
            // without one every logged period trivially passes and the mode
            // collapses into the other one.
            return mode == .reading ? [.floor, .ceiling, .window] : []
        case .elapsed, .log:
            // Elapsed reads only the last timestamp; log only lists entries.
            return []
        }
    }

    func usesTarget(for mode: EntryMode) -> Bool {
        !targetKinds(for: mode).isEmpty
    }

    /// A period is the window a target is scored over, so it only means
    /// something where a target is actually scored. Trend and heatmap plot
    /// history *across* periods rather than inside one — both size their own
    /// window from the tile — and elapsed and log never look at it.
    var usesPeriod: Bool {
        switch self {
        case .tally, .streak: return true
        case .trend, .heatmap, .elapsed, .log: return false
        }
    }
}

struct EntryModeOption: Identifiable {
    let mode: EntryMode
    let label: String
    var id: EntryMode { mode }
}

enum EntryMode: Hashable {
    case count, sum, reading

    var measurement: MeasurementType {
        switch self {
        case .count: return .occurrence
        case .sum: return .amount
        case .reading: return .level
        }
    }

    /// A bare count is just "it happened" — there's no quantity to name.
    var needsUnit: Bool { self != .count }
}

enum WidgetSize: String, Codable, CaseIterable {
    case small, wide, large

    var label: String {
        switch self {
        case .small: return "1×1"
        case .wide: return "2×1"
        case .large: return "2×2"
        }
    }

    var colSpan: Int { self == .small ? 1 : 2 }
    var rowSpan: Int { self == .large ? 2 : 1 }
}
