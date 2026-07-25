import SwiftUI

struct TrendContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var wide: Bool { widget.size != .small }
    private var series: [Double] { GoalMetrics.trendSeries(goal) }
    private var mean: [Double] { GoalMetrics.movingMean(series) }
    private var chartHeight: CGFloat { widget.size == .large ? 120 : (wide ? 34 : 26) }

    private var targetLine: Double? {
        switch goal.target {
        case .none: return nil
        case .floor(let v), .ceiling(let v): return v
        case .window(_, let hi): return hi
        }
    }

    private var deltaLabel: String {
        guard series.count > 1, let first = series.first, let last = series.last else { return "No data" }
        let delta = last - first
        return (delta >= 0 ? "+" : "\u{2212}") + String(format: "%.1f", abs(delta)) + " / 30d"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(series.last.map { String(format: "%.1f", $0) } ?? "—")
                    .font(.system(size: widget.size == .large ? 42 : (wide ? 42 : 33), weight: .medium))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
                if let unit = goal.unit, !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(theme.foregroundFaint)
                }
                Spacer(minLength: 0)
                Text(deltaLabel)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.foregroundFaint)
                    .monospacedDigit()
            }
            if series.count > 1 {
                sparkline.frame(height: chartHeight)
            }
        }
    }

    private var sparkline: some View {
        Canvas { context, size in
            let lo = (series.min() ?? 0) - 0.4
            let hi = (series.max() ?? 1) + 0.4
            let range = max(hi - lo, 0.0001)
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (v - lo) / range) }
            func x(_ i: Int) -> CGFloat { series.count > 1 ? size.width * CGFloat(i) / CGFloat(series.count - 1) : 0 }

            var bandPath = Path()
            for (i, v) in series.enumerated() {
                let point = CGPoint(x: x(i), y: y(v))
                i == 0 ? bandPath.move(to: point) : bandPath.addLine(to: point)
            }
            context.stroke(bandPath, with: .color(theme.surfaceHigh), lineWidth: 1)

            var meanPath = Path()
            for (i, v) in mean.enumerated() {
                let point = CGPoint(x: x(i), y: y(v))
                i == 0 ? meanPath.move(to: point) : meanPath.addLine(to: point)
            }
            context.stroke(meanPath, with: .color(theme.foreground), lineWidth: 2)

            if let target = targetLine {
                let ty = y(target)
                var targetPath = Path()
                targetPath.move(to: CGPoint(x: 0, y: ty))
                targetPath.addLine(to: CGPoint(x: size.width, y: ty))
                context.stroke(targetPath, with: .color(theme.foregroundFaint), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
            }
        }
    }
}
