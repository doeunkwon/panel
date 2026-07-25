import SwiftUI

struct TrendContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    private var wide: Bool { widget.size != .small }
    private var series: [Double] { GoalMetrics.trendSeries(goal) }
    private var chartHeight: CGFloat { widget.size == .large ? 140 : (wide ? 56 : 36) }

    /// Three layers, deliberately ordered from structural to headline and
    /// colored to match: the surface family (same hue as the background)
    /// carries pure scaffolding — grid, target zone — while the reading line,
    /// the one thing this view actually says, gets the foreground's full weight.
    private var gridTone: Color { theme.surfaceRaised }
    /// One tone for every form the target takes — a window's band and a
    /// floor/ceiling's line are the same idea drawn two ways, so they read as
    /// the same thing.
    private var targetTone: Color { theme.surfaceHigh.opacity(0.3) }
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
                let bigFont = Font.system(size: widget.size == .large ? 48 : (wide ? 48 : 38), weight: .medium)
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

            // 1. Grid — dotted paper, not ruled lines: a dot at every
            // intersection of a roughly-square cell grid sized to the chart's
            // own dimensions, drawn before the target so it reads as a backdrop
            // rather than competing. Each dot fades individually by its distance
            // from the chart's center — an ellipse fitted to the chart's own
            // aspect ratio (axes normalized separately) rather than a plain
            // circle, so a dot at the midpoint of any edge (top, bottom, left,
            // right) reaches the same minimum, however wide or narrow the tile.
            let cellSize: CGFloat = 14
            let cols = max(1, Int((size.width / cellSize).rounded()))
            let rows = max(1, Int((size.height / cellSize).rounded()))
            let dotDiameter: CGFloat = 3
            let centerX = size.width / 2
            let centerY = size.height / 2
            let minDotOpacity: CGFloat = 0.5
            let maxDotOpacity: CGFloat = 1
            for ci in 0...cols {
                let gx = size.width * CGFloat(ci) / CGFloat(cols)
                let nx = centerX > 0 ? (gx - centerX) / centerX : 0
                for ri in 0...rows {
                    let gy = size.height * CGFloat(ri) / CGFloat(rows)
                    let ny = centerY > 0 ? (gy - centerY) / centerY : 0
                    let distanceFromCenter = min(1, (nx * nx + ny * ny).squareRoot())
                    let opacity = minDotOpacity + (maxDotOpacity - minDotOpacity) * (1 - distanceFromCenter)
                    let rect = CGRect(x: gx - dotDiameter / 2, y: gy - dotDiameter / 2, width: dotDiameter, height: dotDiameter)
                    context.fill(Path(ellipseIn: rect), with: .color(gridTone.opacity(opacity)))
                }
            }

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
