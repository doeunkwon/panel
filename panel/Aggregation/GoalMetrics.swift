import Foundation

enum PeriodRange {
    static func interval(for period: Period, now: Date = Date(), calendar: Calendar = .current) -> DateInterval? {
        switch period {
        case .day:
            let start = calendar.startOfDay(for: now)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? now
            return DateInterval(start: start, end: end)
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? now
            return DateInterval(start: start, end: end)
        case .month:
            let start = calendar.dateInterval(of: .month, for: now)?.start ?? calendar.startOfDay(for: now)
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? now
            return DateInterval(start: start, end: end)
        case .rollingN(let n):
            let todayStart = calendar.startOfDay(for: now)
            let start = calendar.date(byAdding: .day, value: -(n - 1), to: todayStart) ?? todayStart
            let end = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? now
            return DateInterval(start: start, end: end)
        case .allTime:
            return nil
        }
    }

    /// The calendar unit used to walk consecutive periods for streaks.
    static func cadence(for period: Period) -> Calendar.Component {
        switch period {
        case .day, .rollingN, .allTime: return .day
        case .week: return .weekOfYear
        case .month: return .month
        }
    }
}

enum GoalMetrics {
    static func periodEntries(_ goal: Goal, now: Date = Date(), calendar: Calendar = .current) -> [Entry] {
        guard let interval = PeriodRange.interval(for: goal.period, now: now, calendar: calendar) else {
            return goal.entryList
        }
        return goal.entryList.filter { interval.contains($0.timestamp) }
    }

    static func occurrenceCount(_ goal: Goal, now: Date = Date()) -> Int {
        periodEntries(goal, now: now).count
    }

    static func amountSum(_ goal: Goal, now: Date = Date()) -> Double {
        periodEntries(goal, now: now).reduce(0) { $0 + ($1.value ?? 0) }
    }

    static func latestEntry(_ goal: Goal) -> Entry? {
        goal.entryList.max(by: { $0.timestamp < $1.timestamp })
    }

    static func sortedAscending(_ goal: Goal) -> [Entry] {
        goal.entryList.sorted { $0.timestamp < $1.timestamp }
    }

    static func sortedDescending(_ goal: Goal) -> [Entry] {
        goal.entryList.sorted { $0.timestamp > $1.timestamp }
    }

    static func targetSatisfied(_ target: Target, value: Double) -> Bool {
        switch target {
        case .none: return true
        case .floor(let f): return value >= f
        case .ceiling(let c): return value <= c
        case .window(let lo, let hi): return value >= lo && value <= hi
        }
    }

    // MARK: - Tally

    static func tallyValue(_ goal: Goal, now: Date = Date()) -> Double {
        switch goal.measurementType {
        case .occurrence, .note: return Double(occurrenceCount(goal, now: now))
        case .amount: return amountSum(goal, now: now)
        case .level: return latestEntry(goal)?.value ?? 0
        }
    }

    // MARK: - Streak

    static func periodMet(_ goal: Goal, at date: Date, calendar: Calendar = .current) -> Bool {
        let component = PeriodRange.cadence(for: goal.period)
        guard let interval = calendar.dateInterval(of: component, for: date) else { return false }
        let entriesIn = goal.entryList.filter { interval.contains($0.timestamp) }
        guard !entriesIn.isEmpty else { return false }
        switch goal.measurementType {
        case .level:
            guard let latest = entriesIn.max(by: { $0.timestamp < $1.timestamp })?.value else { return false }
            return targetSatisfied(goal.target, value: latest)
        case .occurrence, .note, .amount:
            return true
        }
    }

    static func currentStreak(_ goal: Goal, now: Date = Date(), calendar: Calendar = .current) -> Int {
        let component = PeriodRange.cadence(for: goal.period)
        var count = 0
        var cursor = now
        var guardCount = 0
        while periodMet(goal, at: cursor, calendar: calendar) {
            count += 1
            guardCount += 1
            guard guardCount < 100_000, let prev = calendar.date(byAdding: component, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    static func allTimeStreakTotal(_ goal: Goal, calendar: Calendar = .current) -> Int {
        guard let earliest = goal.entryList.map(\.timestamp).min() else { return 0 }
        let component = PeriodRange.cadence(for: goal.period)
        var count = 0
        var cursor = Date()
        var guardCount = 0
        while cursor >= earliest, guardCount < 100_000 {
            if periodMet(goal, at: cursor, calendar: calendar) { count += 1 }
            guardCount += 1
            guard let prev = calendar.date(byAdding: component, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    static func metThisPeriod(_ goal: Goal, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        periodMet(goal, at: now, calendar: calendar)
    }

    // MARK: - Trend

    static func trendSeries(_ goal: Goal, days: Int = 30, calendar: Calendar = .current) -> [Double] {
        switch goal.measurementType {
        case .level:
            return sortedAscending(goal).suffix(days).map { $0.value ?? 0 }
        case .amount:
            let today = calendar.startOfDay(for: Date())
            var buckets: [Double] = []
            for offset in stride(from: days - 1, through: 0, by: -1) {
                guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
                let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
                let sum = goal.entryList
                    .filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }
                    .reduce(0.0) { $0 + ($1.value ?? 0) }
                buckets.append(sum)
            }
            return buckets
        default:
            return []
        }
    }

    static func movingMean(_ series: [Double], window: Int = 7) -> [Double] {
        series.indices.map { i in
            let lower = max(0, i - window + 1)
            let slice = series[lower...i]
            return slice.reduce(0, +) / Double(slice.count)
        }
    }

    // MARK: - Heatmap

    /// `progress` is how far the day got toward its target, clamped to 0...1 —
    /// a continuous fraction rather than a bucket, so the shading can be a ramp.
    /// Exactly 0 means nothing was logged at all, which is worth distinguishing
    /// from "logged, but barely moved the needle".
    struct HeatCell { let date: Date; let progress: Double }

    static func heatmapCells(_ goal: Goal, days: Int = 126, calendar: Calendar = .current) -> [HeatCell] {
        let today = calendar.startOfDay(for: Date())
        var cells: [HeatCell] = []
        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            let entriesIn = goal.entryList.filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }

            // Both kinds of goal reduce the day to one number and measure it
            // against the same threshold: an amount sums its values, anything
            // else counts its entries. With no target the threshold is a single
            // log, so doing the thing once fills the day outright — the point of
            // an untargeted heatmap is "did I, or didn't I".
            let total: Double
            switch goal.measurementType {
            case .amount: total = entriesIn.reduce(0.0) { $0 + ($1.value ?? 0) }
            default: total = Double(entriesIn.count)
            }
            let threshold = max(goal.target.isSet ? (goal.targetValue ?? 1) : 1, 0.0001)
            let progress = total <= 0 ? 0 : min(1, total / threshold)

            cells.append(HeatCell(date: dayStart, progress: progress))
        }
        return cells
    }
}
