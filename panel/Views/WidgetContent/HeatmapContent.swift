import SwiftUI

struct HeatmapContent: View {
    let goal: Goal
    let widget: Widget
    @Environment(\.theme) private var theme

    /// Cells are square by construction, so the only thing that can give when
    /// the tile changes width is how much history is shown: rows stay at seven
    /// days, and the number of week-columns — and with it the date range — is
    /// whatever fits edge-to-edge. Cells are never stretched to compensate.
    /// Cells hold near this size at every tile size, so the heatmap reads as one
    /// consistent texture rather than changing character between tiles. Exact
    /// squares that also fill the width can't both be honoured at a fixed size,
    /// so the column count — and with it the date range — absorbs the
    /// difference, landing the cell as close to this as the width allows.
    private let targetCellSize: CGFloat = 14
    private let cellSpacing: CGFloat = 3
    private let labelHeight: CGFloat = 15

    /// Where the shading ramp starts once a day has any progress at all.
    private let minimumShade: Double = 0.18

    private struct HeatLayout {
        let cells: [GoalMetrics.HeatCell]
        let columns: Int
        let cellSize: CGFloat
    }

    private func layout(in size: CGSize) -> HeatLayout {
        let width = size.width
        guard width > 0 else { return HeatLayout(cells: [], columns: 0, cellSize: 0) }

        // A short tile still can't grow past the height its seven rows have, so
        // the target gives way to that before anything else.
        let heightCap = (size.height - labelHeight - cellSpacing * 6) / 7
        let target = max(1, min(targetCellSize, heightCap))

        // Round to the *nearest* column count rather than up: it can leave the
        // cell a little over or under target, but it lands closest to it, which
        // is the point. Add a column if that overshoots the height, since the
        // cell may only exceed the target horizontally, never vertically.
        var columns = max(1, Int(((width + cellSpacing) / (target + cellSpacing)).rounded()))
        func fittedCellSize(_ columns: Int) -> CGFloat {
            (width - cellSpacing * CGFloat(columns - 1)) / CGFloat(columns)
        }
        if fittedCellSize(columns) > heightCap { columns += 1 }
        let cellSize = fittedCellSize(columns)
        return HeatLayout(
            cells: GoalMetrics.heatmapCells(goal, days: columns * 7),
            columns: columns,
            cellSize: cellSize
        )
    }

    var body: some View {
        GeometryReader { geo in
            let layout = layout(in: geo.size)
            VStack(alignment: .leading, spacing: 4) {
                // The GeometryReader fills the tile's content area, so the grid
                // needs pushing down to sit on the bottom edge the way it did
                // when this view sized itself to its content.
                Spacer(minLength: 0)

                Text(rangeLabel(for: layout.cells))
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(theme.foregroundFaint)

                VStack(spacing: cellSpacing) {
                    ForEach(0..<7, id: \.self) { row in
                        HStack(spacing: cellSpacing) {
                            ForEach(0..<layout.columns, id: \.self) { col in
                                let idx = col * 7 + row
                                cellShape(progress: idx < layout.cells.count ? layout.cells[idx].progress : nil)
                                    .frame(width: layout.cellSize, height: layout.cellSize)
                            }
                        }
                    }
                }
            }
        }
        // The tile stacks this view under a flexible spacer. A GeometryReader is
        // greedy too, so without a priority bump the two split the free space
        // and the grid floats mid-tile; claiming it first collapses that spacer
        // to its minimum and lets the internal one seat the grid on the bottom.
        .layoutPriority(1)
    }

    private func rangeLabel(for cells: [GoalMetrics.HeatCell]) -> String {
        guard let first = cells.first?.date, let last = cells.last?.date else { return "" }
        let df = DateFormatter()
        df.dateFormat = "d MMM"
        return "\(df.string(from: first)) – \(df.string(from: last))"
    }

    /// What gets laid over a cell to darken it. Black keeps the tile's own hue
    /// showing through at every step — a ramp tone would carry the ramp's
    /// reduced chroma with it and turn the middle of the range grey. Ink has to
    /// invert, since darkening a near-black tile reads as holes punched in it
    /// rather than as days filling up.
    private var shadeTone: Color {
        theme.isDark ? theme.foreground : .black
    }

    /// A day is the empty tone with `shadeTone` laid over it at the day's own
    /// progress, so shading is a continuous ramp rather than three buckets.
    ///
    /// Any progress at all starts partway up that ramp: a day where something
    /// was logged has to be distinguishable from one where nothing was, and at
    /// 1 out of a target of 20 a strictly proportional tint would be invisible.
    private func cellShape(progress: Double?) -> some View {
        let shade: Double = {
            guard let progress, progress > 0 else { return 0 }
            return minimumShade + (1 - minimumShade) * min(1, progress)
        }()
        return RoundedRectangle(cornerRadius: 2)
            .fill(progress == nil ? .clear : theme.surfaceRaised)
            .overlay {
                RoundedRectangle(cornerRadius: 2)
                    .fill(shadeTone.opacity(shade))
            }
    }
}
