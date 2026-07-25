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

    var availableViewCount: Int {
        ViewType.allCases.filter { ViewRules.availability(for: self, view: $0, hasTarget: true).isAvailable }.count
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

    var detail: String {
        switch self {
        case .tally: return "Count or sum for the current period, against target."
        case .streak: return "Consecutive periods met, beside the all-time total."
        case .elapsed: return "Live time since the last occurrence, counting up."
        case .trend: return "Direction over time; noise held back."
        case .heatmap: return "Calendar density — gaps as legible as hits."
        case .log: return "Recent entries, newest first."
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

enum ViewAvailability {
    case available
    case unavailable(reason: String)

    var isAvailable: Bool { if case .available = self { return true }; return false }
    var reason: String? { if case .unavailable(let r) = self { return r }; return nil }
}

enum ViewRules {
    static func availability(for measurement: MeasurementType, view: ViewType, hasTarget: Bool) -> ViewAvailability {
        switch (measurement, view) {
        case (.occurrence, .trend):
            return .unavailable(reason: "No magnitude to trend — an occurrence carries only a time.")
        case (.amount, .elapsed):
            return .unavailable(reason: "Elapsed reads bare occurrences, not quantities.")
        case (.level, .tally):
            return .unavailable(reason: "Levels are snapshots — they do not sum.")
        case (.level, .streak):
            return hasTarget ? .available : .unavailable(reason: "Streak needs a target to test each period against — set one in step 2.")
        case (.level, .elapsed):
            return .unavailable(reason: "Elapsed reads bare occurrences, not readings.")
        case (.level, .heatmap):
            return .unavailable(reason: "Density needs discrete events; a level has none.")
        case (.note, .trend):
            return .unavailable(reason: "No number in a note to trend.")
        default:
            return .available
        }
    }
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
