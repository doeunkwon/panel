import Foundation

/// Every number on a tile is derived from its entries at render time — nothing
/// is cached or stored. The day is the only window in the app: totals reset at
/// midnight and a streak is a run of consecutive days.
enum Metrics {
    static func entriesOn(_ widget: Widget, date: Date = Date(), calendar: Calendar = .current) -> [Entry] {
        widget.entryList.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }

    /// What a tally shows: how many times it has happened, ever. A tap is worth
    /// one, always — there is no other kind.
    static func totalCount(_ widget: Widget) -> Int {
        widget.entryList.count
    }

    /// How many times it happened today. Only the two views built around the
    /// day ask this — the heatmap for its headline, and the streak for whether
    /// today counts. Everything else reads its entries without a calendar.
    static func todayCount(_ widget: Widget, now: Date = Date()) -> Int {
        entriesOn(widget, date: now).count
    }

    static func latestEntry(_ widget: Widget) -> Entry? {
        widget.entryList.max(by: { $0.timestamp < $1.timestamp })
    }

    static func sortedAscending(_ widget: Widget) -> [Entry] {
        widget.entryList.sorted { $0.timestamp < $1.timestamp }
    }

    static func sortedDescending(_ widget: Widget) -> [Entry] {
        widget.entryList.sorted { $0.timestamp > $1.timestamp }
    }

    static func targetSatisfied(_ target: Target, value: Double) -> Bool {
        switch target {
        case .none: return true
        case .floor(let f): return value >= f
        case .ceiling(let c): return value <= c
        case .window(let lo, let hi): return value >= lo && value <= hi
        }
    }

    // MARK: - Streak

    /// A day counts if anything was logged in it. Nothing more to test — a
    /// streak tile has no target, because "did you show up" is the whole idea.
    static func dayMet(_ widget: Widget, on date: Date, calendar: Calendar = .current) -> Bool {
        !entriesOn(widget, date: date, calendar: calendar).isEmpty
    }

    static func currentStreak(_ widget: Widget, now: Date = Date(), calendar: Calendar = .current) -> Int {
        var cursor = calendar.startOfDay(for: now)

        // A day still in progress can't break a run. Counting from today would
        // read zero every morning until the first entry — the streak looking
        // broken, then springing back the moment you logged. It only ends once a
        // whole day has passed with nothing in it, so an empty today starts the
        // walk at yesterday instead.
        if !dayMet(widget, on: cursor, calendar: calendar) {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = previous
        }

        var count = 0
        var guardCount = 0
        while dayMet(widget, on: cursor, calendar: calendar) {
            count += 1
            guardCount += 1
            guard guardCount < 100_000, let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    static func allTimeStreakTotal(_ widget: Widget, calendar: Calendar = .current) -> Int {
        guard let earliest = widget.entryList.map(\.timestamp).min() else { return 0 }

        // Both ends normalized to midnight before comparing. Against raw
        // timestamps a cursor at 09:00 today falls below an earliest entry made
        // at 10:00 yesterday, so the loop stops a day early and drops the oldest
        // day — and with only one day on record, that's the whole total.
        let earliestDay = calendar.startOfDay(for: earliest)
        var cursor = calendar.startOfDay(for: Date())

        var count = 0
        var guardCount = 0
        while cursor >= earliestDay, guardCount < 100_000 {
            if dayMet(widget, on: cursor, calendar: calendar) { count += 1 }
            guardCount += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    static func metToday(_ widget: Widget, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        dayMet(widget, on: now, calendar: calendar)
    }

    // MARK: - Trend

    /// The last `count` readings, oldest first. Each entry is one reading, so
    /// the series is the entries themselves — nothing is bucketed or averaged.
    static func trendSeries(_ widget: Widget, count: Int = 30) -> [Double] {
        sortedAscending(widget).suffix(count).compactMap(\.value)
    }

    // MARK: - Heatmap

    /// `progress` is how far the day got toward its target, clamped to 0...1 —
    /// a continuous fraction rather than a bucket, so the shading can be a ramp.
    /// Exactly 0 means nothing was logged at all, which is worth distinguishing
    /// from "logged, but barely moved the needle".
    struct HeatCell { let date: Date; let progress: Double }

    static func heatmapCells(_ widget: Widget, days: Int = 126, calendar: Calendar = .current) -> [HeatCell] {
        let today = calendar.startOfDay(for: Date())
        // With no target the threshold is a single log, so doing the thing once
        // fills the day outright — the point of an untargeted heatmap is "did I,
        // or didn't I". Floored above zero so a target of 0 can't divide by it.
        let threshold = max(widget.target.isSet ? (widget.targetValue ?? 1) : 1, 0.0001)

        var cells: [HeatCell] = []
        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let total = Double(entriesOn(widget, date: dayStart, calendar: calendar).count)
            cells.append(HeatCell(date: dayStart, progress: total <= 0 ? 0 : min(1, total / threshold)))
        }
        return cells
    }
}
