import Foundation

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

/// What one logged entry is. Not stored and never asked — it follows from the
/// tile's view type, which is the whole simplification: you pick a tile, and
/// how it records things is settled by that choice.
enum EntryKind {
    /// The tile itself is the button. Tapping it records that it happened.
    case tap
    /// A number typed in — the thing being tracked has a magnitude.
    case reading
    /// Text typed in.
    case note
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

    /// Menu copy, written per view. The same two underlying actions mean
    /// different things on each tile — taking one off a count, breaking a run of
    /// days, deleting a note — and one generic phrase for all of them names none
    /// of them.
    ///
    /// `nil` where the action doesn't apply: an elapsed clock has nothing to
    /// take back, since restarting it *is* the correction.
    var undoLabel: String? {
        switch self {
        case .tally: return "Undo last count"
        case .streak: return "Undo last check-in"
        case .trend: return "Undo last reading"
        case .heatmap: return "Undo last mark"
        case .log: return "Delete last entry"
        case .elapsed: return nil
        }
    }

    /// Whether undo is confined to entries made today. A tile that records
    /// against the day can only ever log into today, so removing an entry from
    /// an earlier one takes something that can't be put back — the tap that
    /// would replace it lands on today instead, leaving a hole in the history.
    /// Tiles that just accumulate have no such problem: re-tapping restores what
    /// undo took, because when it happened isn't what they report.
    var undoLimitedToToday: Bool {
        switch self {
        case .heatmap, .streak: return true
        case .tally, .trend, .elapsed, .log: return false
        }
    }

    var resetLabel: String {
        switch self {
        case .tally: return "Reset to zero"
        case .streak: return "Reset streak"
        case .elapsed: return "Reset timer"
        case .trend: return "Clear all readings"
        case .heatmap: return "Clear all marks"
        case .log: return "Clear all entries"
        }
    }

    var resetMessage: String {
        switch self {
        case .tally: return "The count returns to zero."
        case .streak: return "The current streak and the all-time total both return to zero."
        case .elapsed: return "The clock starts again from now."
        case .trend: return "Every reading goes, and the chart empties."
        case .heatmap: return "Every day is cleared."
        case .log: return "Every entry goes."
        }
    }

    /// Elapsed restarts by logging a fresh entry — the same thing tapping it
    /// does — so its reset adds rather than deletes. Clearing its history would
    /// leave it nothing to count from, which isn't a reset at all.
    var resetClearsHistory: Bool { self != .elapsed }

    var entryKind: EntryKind {
        switch self {
        case .tally, .streak, .elapsed, .heatmap: return .tap
        case .trend: return .reading
        case .log: return .note
        }
    }

    /// A unit is only worth naming where a number is on screen to attach it to.
    var usesUnit: Bool {
        switch self {
        case .tally, .trend: return true
        case .streak, .elapsed, .heatmap, .log: return false
        }
    }

    /// Which target shapes this view can act on. A view that can't honour a
    /// shape doesn't offer it, rather than accepting one and quietly doing
    /// something else with it.
    var targetKinds: [TargetKind] {
        switch self {
        case .trend:
            // The chart draws a bound directly — a floor or ceiling as a line, a
            // window as a band — so every shape means something.
            return TargetKind.allCases
        case .tally, .heatmap:
            // Both ask one question: did today reach the bar? That's a floor by
            // construction. A ceiling would fill brightest exactly when it was
            // blown, and a window's upper bound has nowhere to be read.
            return [.none, .floor]
        case .streak, .elapsed, .log:
            // A streak counts days you showed up, elapsed reads only the last
            // timestamp, and log just lists. None of them has a number to test.
            return []
        }
    }

    var usesTarget: Bool { !targetKinds.isEmpty }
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
