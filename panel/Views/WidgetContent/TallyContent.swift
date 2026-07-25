import SwiftUI

struct TallyContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var wide: Bool { widget.size != .small }
    private var value: Double { GoalMetrics.tallyValue(goal) }

    /// The bound(s) this target defines — one for floor/ceiling, two for a window.
    private var marks: [Double] {
        switch goal.target {
        case .none: return []
        case .floor(let v), .ceiling(let v): return [v]
        case .window(let lo, let hi): return [lo, hi]
        }
    }

    /// True once the target stops being merely "in progress": a floor reached,
    /// or a ceiling/window bound crossed. Reused for both meanings — the number
    /// and cells simply go from dim to full brightness; floor vs. ceiling context
    /// tells the reader whether that's a reward or a warning.
    private var isNotable: Bool {
        switch goal.target {
        case .none: return false
        case .floor(let v): return value >= v
        case .ceiling(let v): return value > v
        case .window(let lo, let hi): return value < lo || value > hi
        }
    }

    /// Cells are sized off this target — not a scale, so there's no boundary
    /// cell to call out. Reaching the target just means every cell is lit.
    /// The actual count is however many of ~this size fit edge-to-edge across
    /// the widget's measured width, so wider tiles simply get more cells.
    private let targetCellSize: CGFloat = 14
    private let cellSpacing: CGFloat = 3

    private func cellCount(for width: CGFloat) -> Int {
        guard width > 0 else { return 0 }
        let n = Int(((width + cellSpacing) / (targetCellSize + cellSpacing)).rounded(.down))
        return max(n, 1)
    }

    private func filledCount(of total: Int) -> Int {
        guard let denominator = marks.max(), denominator > 0 else { return 0 }
        return min(total, max(0, Int((value / denominator * Double(total)).rounded())))
    }

    private func cellColor(index: Int, filled: Int) -> Color {
        index < filled ? (isNotable ? theme.foreground : theme.foregroundDim) : theme.surfaceHigh
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                let split = PanelFormat.splitNumber(value)
                Text(split.whole)
                    .font(.system(size: wide ? 92 : 72, weight: .medium))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
                if !split.fraction.isEmpty {
                    Text(split.fraction)
                        .font(.system(size: wide ? 92 : 72, weight: .medium))
                        .foregroundStyle(theme.foregroundDim)
                        .monospacedDigit()
                }
                if let unit = goal.unit, !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(theme.foregroundFaint)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)

            if !marks.isEmpty {
                GeometryReader { geo in
                    let count = cellCount(for: geo.size.width)
                    let size = (geo.size.width - cellSpacing * CGFloat(count - 1)) / CGFloat(count)
                    let filled = filledCount(of: count)
                    HStack(spacing: cellSpacing) {
                        ForEach(0..<count, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(cellColor(index: i, filled: filled))
                                .frame(width: size, height: size)
                        }
                    }
                }
                .frame(height: targetCellSize)
            }
        }
    }
}

enum PanelFormat {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return f
    }()

    static func number(_ n: Double) -> String {
        formatter.string(from: NSNumber(value: n)) ?? String(n)
    }

    /// Splits a formatted number into its leading whole-number run (with
    /// grouping separators intact) and its decimal point + fraction, if any,
    /// so callers can render the fraction in a dimmer tone.
    static func splitNumber(_ n: Double) -> (whole: String, fraction: String) {
        let full = number(n)
        guard let separatorIndex = full.firstIndex(of: ".") else { return (full, "") }
        return (String(full[full.startIndex..<separatorIndex]), String(full[separatorIndex...]))
    }
}
