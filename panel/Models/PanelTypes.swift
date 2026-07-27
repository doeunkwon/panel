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

    var detail: String {
        switch self {
        case .occurrence: return "A timestamp. It happened, and when."
        case .amount: return "A number that adds up over a period, with a unit."
        case .level: return "A snapshot reading that replaces the last one."
        case .note: return "Text or a photo, kept verbatim."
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
        case .tally: return "The total for this period."
        case .streak: return "Periods met, back to back."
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
        case .heatmap:
            return [.init(mode: .count, label: "Count logs"),
                    .init(mode: .sum, label: "Sum amounts")]
        case .elapsed, .log:
            return [.init(mode: .count, label: "Count logs")]
        }
    }

    /// Elapsed reads only the last timestamp and log only lists entries, so
    /// neither has anything to compare a target against.
    var usesTarget: Bool {
        switch self {
        case .tally, .streak, .trend, .heatmap: return true
        case .elapsed, .log: return false
        }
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
