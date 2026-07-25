import SwiftUI

struct StreakContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var wide: Bool { widget.size != .small }
    private var streak: Int { GoalMetrics.currentStreak(goal) }
    private var allTime: Int { GoalMetrics.allTimeStreakTotal(goal) }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text("CURRENT")
                    .font(.system(size: 8.5, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(theme.foregroundFaint)
                Text("\(streak)")
                    .font(.system(size: wide ? 58 : 40, weight: .medium))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 5) {
                Text("ALL-TIME")
                    .font(.system(size: 8.5, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(theme.foregroundFaint)
                Text("\(allTime)")
                    .font(.system(size: wide ? 58 : 40, weight: .medium))
                    .foregroundStyle(theme.foregroundFaint)
                    .opacity(0.55)
                    .monospacedDigit()
            }
        }
    }
}
