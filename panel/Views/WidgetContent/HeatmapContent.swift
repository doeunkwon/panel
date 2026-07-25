import SwiftUI

struct HeatmapContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var cells: [GoalMetrics.HeatCell] { GoalMetrics.heatmapCells(goal) }
    private var columnCount: Int { Int(ceil(Double(cells.count) / 7.0)) }

    private var rangeLabel: String {
        guard let first = cells.first?.date, let last = cells.last?.date else { return "" }
        let df = DateFormatter()
        df.dateFormat = "d MMM"
        return "\(df.string(from: first)) – \(df.string(from: last))"
    }

    private var hitCount: Int { cells.filter { $0.level > 0 }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(rangeLabel.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(theme.foregroundFaint)

            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                ForEach(0..<7, id: \.self) { row in
                    GridRow {
                        ForEach(0..<columnCount, id: \.self) { col in
                            let idx = col * 7 + row
                            if idx < cells.count {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(color(for: cells[idx].level))
                                    .aspectRatio(1, contentMode: .fit)
                            } else {
                                Color.clear.aspectRatio(1, contentMode: .fit)
                            }
                        }
                    }
                }
            }

            HStack {
                Text("\(hitCount) of \(cells.count) days")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.foregroundDim)
                Spacer()
                Text("\(cells.count - hitCount) gaps")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.foregroundDim)
            }
        }
    }

    private func color(for level: Int) -> Color {
        switch level {
        case 2: return theme.foreground
        case 1: return theme.foregroundFaint
        default: return theme.surfaceRaised
        }
    }
}
