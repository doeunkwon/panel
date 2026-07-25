import SwiftUI

struct LogContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var limit: Int { widget.size == .large ? 8 : 2 }
    private var entries: [Entry] { Array(GoalMetrics.sortedDescending(goal).prefix(limit)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if entries.isEmpty {
                Text("No entries on record")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.foregroundDim)
            } else {
                ForEach(entries) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(timeLabel(entry.timestamp))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(theme.foregroundFaint)
                            .frame(width: 52, alignment: .leading)
                            .monospacedDigit()
                        Text(describe(entry))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.foregroundDim)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(theme.surfaceRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }

    private func timeLabel(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        let df = DateFormatter()
        df.dateFormat = "EEE HH:mm"
        return df.string(from: date)
    }

    private func describe(_ entry: Entry) -> String {
        if let note = entry.note, !note.isEmpty { return note }
        if let value = entry.value {
            let unit = goal.unit.map { " \($0.lowercased())" } ?? ""
            return "\(PanelFormat.number(value))\(unit)"
        }
        return "Logged"
    }
}
