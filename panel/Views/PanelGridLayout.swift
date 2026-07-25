import SwiftUI

/// Shared tap-target size for every small icon-only button in the app — a
/// widget tile's +/−/reset action, and the header's theme/add-widget buttons —
/// so they all read as one consistent family of controls.
let panelIconButtonSize: CGFloat = 24

/// Shared glyph size for those same buttons, sized to fill the tap target
/// rather than float small inside it.
let panelIconGlyphSize: CGFloat = 15

struct GridSpanKey: LayoutValueKey {
    nonisolated static let defaultValue: (Int, Int) = (1, 1)
}

extension View {
    func gridSpan(colSpan: Int, rowSpan: Int) -> some View {
        layoutValue(key: GridSpanKey.self, value: (colSpan, rowSpan))
    }
}

/// Named coordinate space the dashboard grid and its tiles share, so a tile's
/// drag gesture can report positions that line up with every tile's tracked frame.
let panelGridCoordinateSpace = "PanelGrid"

/// Each tile reports its own frame (in `panelGridCoordinateSpace`) here so a
/// drag in progress can be hit-tested against every other tile to reorder.
struct WidgetFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// Two-column grid with auto-placement for spanning tiles (1x1 / 2x1 / 2x2),
/// matching the sparse row-major packing of CSS `grid-auto-flow: row`.
/// Row height always matches column width, so 1x1 tiles render as true squares.
struct PanelGridLayout: Layout {
    var columns: Int = 2
    var spacing: CGFloat = 8

    private func rowHeight(forWidth width: CGFloat) -> CGFloat {
        guard columns > 0 else { return 0 }
        return (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
    }

    private func positions(subviews: Subviews) -> (cells: [(row: Int, col: Int)], rowCount: Int) {
        var occupied = Set<Int>()
        var cells: [(Int, Int)] = []
        var maxRow = 0

        for subview in subviews {
            let (cs, rs) = subview[GridSpanKey.self]
            let clampedCS = min(max(cs, 1), columns)
            var row = 0
            var placed = false
            while !placed {
                for col in 0...(columns - clampedCS) {
                    var fits = true
                    outer: for r in row..<(row + rs) {
                        for c in col..<(col + clampedCS) {
                            if occupied.contains(r * columns + c) { fits = false; break outer }
                        }
                    }
                    if fits {
                        for r in row..<(row + rs) {
                            for c in col..<(col + clampedCS) {
                                occupied.insert(r * columns + c)
                            }
                        }
                        cells.append((row, col))
                        maxRow = max(maxRow, row + rs)
                        placed = true
                        break
                    }
                }
                row += 1
                if row > 10_000 {
                    cells.append((row, 0))
                    placed = true
                }
            }
        }
        return (cells, maxRow)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let rowHeight = rowHeight(forWidth: width)
        let (_, rowCount) = positions(subviews: subviews)
        let height = rowCount == 0 ? 0 : CGFloat(rowCount) * rowHeight + CGFloat(rowCount - 1) * spacing
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (cells, _) = positions(subviews: subviews)
        guard columns > 0 else { return }
        let colWidth = (bounds.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        let rowHeight = colWidth

        for (index, subview) in subviews.enumerated() {
            let (cs, rs) = subview[GridSpanKey.self]
            let clampedCS = min(max(cs, 1), columns)
            let (row, col) = cells[index]
            let width = colWidth * CGFloat(clampedCS) + spacing * CGFloat(clampedCS - 1)
            let height = rowHeight * CGFloat(rs) + spacing * CGFloat(rs - 1)
            let x = bounds.minX + CGFloat(col) * (colWidth + spacing) + width / 2
            let y = bounds.minY + CGFloat(row) * (rowHeight + spacing) + height / 2
            subview.place(at: CGPoint(x: x, y: y), anchor: .center, proposal: ProposedViewSize(width: width, height: height))
        }
    }
}
