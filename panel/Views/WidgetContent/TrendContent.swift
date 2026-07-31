import SwiftUI

struct TrendContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var wide: Bool { widget.size != .small }
    private var series: [Double] { GoalMetrics.trendSeries(goal) }
    /// The wide tile gives the chart the room its shrunken headline gives up —
    /// a trend is about the shape of the line, so the line should take it. Only
    /// as far as the tile allows, though: rows are locked to the column width so
    /// 1x1 tiles stay square, and content taller than that slot overruns the gap
    /// to the row beneath instead of the tile growing to hold it.
    private var chartHeight: CGFloat { widget.size == .large ? 140 : (wide ? 60 : 36) }

    /// Three layers, ordered from structural to headline. The two scaffolding
    /// layers are pushed to opposite sides of the tile they sit on so neither
    /// has to fight the narrow gaps inside the surface family: the paper is the
    /// lightest surface step, and the target is a diluted text tone, darker.
    /// The reading line then takes the foreground at full weight.
    ///
    /// The top of the surface family rather than the middle of it — the ramp's
    /// surface steps sit close together, so a lower one leaves the paper barely
    /// distinguishable from the tile it's drawn on.
    private var gridTone: Color { theme.surfaceHigh }
    /// One tone for every form the target takes — a window's band and a
    /// floor/ceiling's line are the same idea drawn two ways, so they read as
    /// the same thing. Taken from the text family rather than the surface one,
    /// which now sits too close to the tile to carry a diluted fill, and which
    /// the paper has already claimed.
    private var targetTone: Color { theme.foregroundFaint.opacity(0.3) }
    private var lineTone: Color { theme.foreground }

    private var targetBounds: [Double] {
        switch goal.target {
        case .none: return []
        case .floor(let v), .ceiling(let v): return [v]
        case .window(let lo, let hi): return [lo, hi]
        }
    }

    /// The data range, padded proportionally rather than by a fixed amount, and
    /// widened to include the target — otherwise a target outside the data's
    /// own range would be clipped off-canvas entirely.
    private var chartRange: (lo: Double, hi: Double) {
        let values = series + targetBounds
        guard let rawLo = values.min(), let rawHi = values.max() else { return (0, 1) }
        let span = rawHi - rawLo
        let pad = span > 0 ? span * 0.12 : max(abs(rawHi) * 0.1, 1)
        return (rawLo - pad, rawHi + pad)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                let bigFont = Font.system(size: widget.size == .large ? 48 : (wide ? 34 : 38), weight: .medium)
                if let last = series.last {
                    let split = PanelFormat.splitNumber(last)
                    Text(split.whole)
                        .font(bigFont)
                        .foregroundStyle(theme.foreground)
                        .monospacedDigit()
                    if !split.fraction.isEmpty {
                        Text(split.fraction)
                            .font(bigFont)
                            .foregroundStyle(theme.foregroundFaint)
                            .monospacedDigit()
                    }
                } else {
                    Text("—").font(bigFont).foregroundStyle(theme.foreground)
                }
                if let unit = goal.unit, !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(theme.foregroundFaint)
                }
                Spacer(minLength: 0)
            }
            if series.count > 1 {
                chart.frame(height: chartHeight)
            }
        }
    }

    private var chart: some View {
        Canvas { context, size in
            let (lo, hi) = chartRange
            let range = max(hi - lo, 0.0001)
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (v - lo) / range) }
            func x(_ i: Int) -> CGFloat { series.count > 1 ? size.width * CGFloat(i) / CGFloat(series.count - 1) : 0 }

            // 1. Grid — dotted paper, drawn before the target so it reads as a
            // backdrop rather than competing.
            // A shallower fade at the edges: the vignette should shape the
            // paper, not erase half of it.
            DotGrid.draw(in: context, size: size, tone: gridTone, minOpacity: 0.7)

            // 2. Target — a fixed reference. A window is the zone you're aiming
            // to stay inside, so it's a flat fill; a floor/ceiling is a single
            // boundary, so it's a line. The fill is translucent rather than
            // opaque specifically so the grid drawn beneath it keeps showing —
            // otherwise the band would just blot out a rectangle of graph paper.
            switch goal.target {
            case .none:
                break
            case .floor(let v), .ceiling(let v):
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y(v)))
                line.addLine(to: CGPoint(x: size.width, y: y(v)))
                context.stroke(line, with: .color(targetTone), lineWidth: 2)
            case .window(let lo2, let hi2):
                let band = CGRect(x: 0, y: y(hi2), width: size.width, height: max(0, y(lo2) - y(hi2)))
                context.fill(Path(band), with: .color(targetTone))
            }

            // 3. The readings themselves — full prominence, drawn last so it's
            // never obscured by anything beneath it. Every logged value is on
            // the line; the curve is geometric smoothing only, so nothing is
            // averaged away or invented between points.
            let points = series.enumerated().map { CGPoint(x: x($0.offset), y: y($0.element)) }
            context.stroke(
                Self.smoothPath(through: points, clampedTo: 0...size.height),
                with: .color(lineTone),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            )
        }
    }

    /// A Catmull-Rom spline through every point, expressed as cubic Béziers.
    /// Each segment's control points are offset along the vector between the
    /// point's two neighbours, which rounds the corners while still passing
    /// exactly through the data. Control points are clamped vertically so an
    /// aggressive zigzag can't make the curve overshoot outside the chart.
    private static func smoothPath(through points: [CGPoint], clampedTo bounds: ClosedRange<CGFloat>) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count > 2 else {
            points.dropFirst().forEach { path.addLine(to: $0) }
            return path
        }

        for i in 0..<(points.count - 1) {
            let p1 = points[i]
            let p2 = points[i + 1]
            let p0 = i > 0 ? points[i - 1] : p1
            let p3 = i < points.count - 2 ? points[i + 2] : p2

            let control1 = CGPoint(
                x: p1.x + (p2.x - p0.x) / 6,
                y: min(max(p1.y + (p2.y - p0.y) / 6, bounds.lowerBound), bounds.upperBound)
            )
            let control2 = CGPoint(
                x: p2.x - (p3.x - p1.x) / 6,
                y: min(max(p2.y - (p3.y - p1.y) / 6, bounds.lowerBound), bounds.upperBound)
            )
            path.addCurve(to: p2, control1: control1, control2: control2)
        }
        return path
    }
}
