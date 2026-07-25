import SwiftUI

struct ElapsedContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var wide: Bool { widget.size != .small }
    private var lastEntry: Entry? { GoalMetrics.latestEntry(goal) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let parts = elapsedParts(now: context.date)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(parts.daysNumber)
                        .font(.system(size: wide ? 92 : 72, weight: .medium))
                        .foregroundStyle(theme.foreground)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    if parts.hasDays {
                        Text("DAYS")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(theme.foregroundFaint)
                    }
                }

                // Same trick as the alarm clock reference: one continuous number,
                // fading tone toward the least meaningful (fastest-changing) digits.
                Text("\(parts.hh):\(parts.mm)\(Text(":" + parts.ss).foregroundStyle(theme.foregroundFaint))")
                    .font(.system(size: wide ? 30 : 22, weight: .regular))
                    .foregroundStyle(theme.foregroundDim)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
    }

    private struct ElapsedParts {
        let daysNumber: String
        let hasDays: Bool
        let hh: String
        let mm: String
        let ss: String
    }

    private func elapsedParts(now: Date) -> ElapsedParts {
        guard let last = lastEntry else {
            return ElapsedParts(daysNumber: "—", hasDays: false, hh: "00", mm: "00", ss: "00")
        }
        let seconds = Int(now.timeIntervalSince(last.timestamp))
        guard seconds >= 0 else {
            return ElapsedParts(daysNumber: "—", hasDays: false, hh: "00", mm: "00", ss: "00")
        }
        let days = seconds / 86400
        let rem = seconds % 86400
        let hh = rem / 3600, mm = (rem % 3600) / 60, ss = rem % 60
        return ElapsedParts(
            daysNumber: "\(days)",
            hasDays: true,
            hh: String(format: "%02d", hh),
            mm: String(format: "%02d", mm),
            ss: String(format: "%02d", ss)
        )
    }
}
