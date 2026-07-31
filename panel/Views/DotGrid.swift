import SwiftUI

/// Dotted paper: a dot at every intersection of a roughly-square cell grid
/// sized to whatever area it's given. Each dot fades individually by its
/// distance from the centre — measured against an ellipse fitted to the area's
/// own aspect ratio, with the axes normalized separately rather than as a plain
/// circle, so a dot at the midpoint of any edge reaches the same minimum
/// however wide or narrow the area is.
///
/// Passing a `glyph` lights a subset of those dots in `glyphTone` at full
/// strength, the way an LCD leaves its dead segments visible. The field itself
/// is drawn identically either way — lit dots differ only in colour, never in
/// size, spacing, or placement.
struct DotGrid: View {
    var tone: Color
    var cellSize: CGFloat = 14
    var dotDiameter: CGFloat = 3
    var minOpacity: CGFloat = 0.5
    var maxOpacity: CGFloat = 1

    /// Rows of equal-length strings; `#` lights a dot. Centred on the field.
    var glyph: [String]? = nil
    var glyphTone: Color? = nil
    /// Lit dots can carry a little more weight than the field they sit in.
    /// Defaults to `dotDiameter`, leaving the lattice completely uniform.
    var glyphDotDiameter: CGFloat? = nil

    var body: some View {
        Canvas { context, size in
            Self.draw(
                in: context,
                size: size,
                tone: tone,
                cellSize: cellSize,
                dotDiameter: dotDiameter,
                minOpacity: minOpacity,
                maxOpacity: maxOpacity,
                glyph: glyph,
                glyphTone: glyphTone,
                glyphDotDiameter: glyphDotDiameter
            )
        }
    }

    /// Nearest even cell count, never below two — so the dot count across
    /// (cells + 1) is always odd and always at least three.
    private static func evenCount(_ raw: CGFloat) -> Int {
        max(2, Int((raw / 2).rounded()) * 2)
    }

    /// Callable directly by anything already drawing into a `Canvas`, so a view
    /// that layers other content over the texture doesn't need a second one.
    static func draw(
        in context: GraphicsContext,
        size: CGSize,
        tone: Color,
        cellSize: CGFloat = 14,
        dotDiameter: CGFloat = 3,
        minOpacity: CGFloat = 0.5,
        maxOpacity: CGFloat = 1,
        glyph: [String]? = nil,
        glyphTone: Color? = nil,
        glyphDotDiameter: CGFloat? = nil
    ) {
        guard size.width > 0, size.height > 0 else { return }
        // Dots span edge to edge, so a lattice of N cells carries N+1 dots. Cell
        // counts are rounded to even numbers to make those dot counts odd: an
        // odd row has a true middle dot, which is the only way a glyph of odd
        // width lands dead centre instead of half a pitch off. Rounding to the
        // *nearest* even keeps the pitch within half a cell of the target, so
        // dots stay the size they were — only their spacing gives.
        let cols = Self.evenCount(size.width / cellSize)
        let rows = Self.evenCount(size.height / cellSize)

        // One pitch drives both axes. Deriving each axis from its own dimension
        // would stretch the lattice to fill the area exactly, but that only
        // gives square cells when the area happens to divide evenly both ways —
        // otherwise the cells come out as rectangles. Taking the smaller of the
        // two keeps the lattice square and inside the area; the remainder
        // becomes an even margin rather than distortion.
        let pitch = min(size.width / CGFloat(cols), size.height / CGFloat(rows))
        let originX = (size.width - pitch * CGFloat(cols)) / 2
        let originY = (size.height - pitch * CGFloat(rows)) / 2
        let centerX = size.width / 2
        let centerY = size.height / 2

        // Both the lattice and the glyph are odd, so this offset divides
        // exactly. It goes negative when the field is smaller than the glyph,
        // which clips it rather than knocking it off centre.
        let glyphRows = glyph?.count ?? 0
        let glyphCols = glyph?.map(\.count).max() ?? 0
        let colOffset = (cols + 1 - glyphCols) / 2
        let rowOffset = (rows + 1 - glyphRows) / 2

        func isLit(col: Int, row: Int) -> Bool {
            guard let glyph else { return false }
            let gr = row - rowOffset, gc = col - colOffset
            guard gr >= 0, gr < glyph.count else { return false }
            let line = Array(glyph[gr])
            guard gc >= 0, gc < line.count else { return false }
            return line[gc] == "#"
        }

        for ci in 0...cols {
            let gx = originX + pitch * CGFloat(ci)
            let nx = centerX > 0 ? (gx - centerX) / centerX : 0
            for ri in 0...rows {
                let gy = originY + pitch * CGFloat(ri)
                let ny = centerY > 0 ? (gy - centerY) / centerY : 0

                let color: Color
                let diameter: CGFloat
                if isLit(col: ci, row: ri), let glyphTone {
                    color = glyphTone
                    diameter = glyphDotDiameter ?? dotDiameter
                } else {
                    let distanceFromCenter = min(1, (nx * nx + ny * ny).squareRoot())
                    let opacity = minOpacity + (maxOpacity - minOpacity) * (1 - distanceFromCenter)
                    color = tone.opacity(opacity)
                    diameter = dotDiameter
                }

                let rect = CGRect(
                    x: gx - diameter / 2,
                    y: gy - diameter / 2,
                    width: diameter,
                    height: diameter
                )
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
    }
}


extension ViewType {
    /// Each view's icon as a loop of 7×7 frames, kept coarse on purpose — at
    /// this size a shape has to survive being reduced to seven dots across, so
    /// each one is a single clear idea rather than a miniature illustration.
    ///
    /// Frames are swapped whole, with no interpolation between them. The jump
    /// is the point: it reads as a segment display flipping state rather than
    /// as something gliding, which is the era the look is borrowed from.
    ///
    /// The first frame is the resting pose — an unselected card holds it and
    /// never animates, so it has to be the shape at full extent rather than a
    /// stage part-way through the loop.
    var dotGlyphFrames: [[String]] {
        switch self {
        case .tally:
            // A plus growing outward, one ring at a time, starting from full.
            return [["...#...",
                     "...#...",
                     "...#...",
                     "#######",
                     "...#...",
                     "...#...",
                     "...#..."],
                    [".......",
                     ".......",
                     "...#...",
                     "..###..",
                     "...#...",
                     ".......",
                     "......."],
                    [".......",
                     "...#...",
                     "...#...",
                     ".#####.",
                     "...#...",
                     "...#...",
                     "......."]]
        case .streak:
            // A flame with a wandering tip — the base holds, the top kindles,
            // and every so often a single dot breaks off and rises away.
            return [["...#...",
                     "...#...",
                     "..###..",
                     "..###..",
                     ".#####.",
                     ".#####.",
                     "..###.."],
                    ["..#....",
                     "..##...",
                     "..###..",
                     ".####..",
                     ".#####.",
                     ".#####.",
                     "..###.."],
                    ["...#...",
                     "...#.#.",
                     "..###..",
                     "..###..",
                     ".#####.",
                     ".#####.",
                     "..###.."],
                    [".....#.",
                     "...#...",
                     "..###..",
                     "..###..",
                     ".#####.",
                     ".#####.",
                     "..###.."],
                    ["....#..",
                     "...##..",
                     "..###..",
                     "..####.",
                     ".#####.",
                     ".#####.",
                     "..###.."]]
        case .elapsed:
            // A fixed face with the long hand stepping around it, quarter by
            // quarter. The short hand — the single dot below and right of
            // centre — is held still in every frame, so the two never read as
            // one shape and the face keeps an orientation to turn against.
            return [["..###..",
                     ".#.#.#.",
                     "#..#..#",
                     "#..#..#",
                     "#...#.#",
                     ".#...#.",
                     "..###.."],
                    ["..###..",
                     ".#...#.",
                     "#.....#",
                     "#..####",
                     "#...#.#",
                     ".#...#.",
                     "..###.."],
                    ["..###..",
                     ".#...#.",
                     "#.....#",
                     "#..#..#",
                     "#..##.#",
                     ".#.#.#.",
                     "..###.."],
                    ["..###..",
                     ".#...#.",
                     "#.....#",
                     "####..#",
                     "#...#.#",
                     ".#...#.",
                     "..###.."]]
        case .trend:
            // A line drawing itself upward from the corner, starting from full.
            return [["......#",
                     ".....#.",
                     "....#..",
                     "...#...",
                     "..#....",
                     ".#.....",
                     "#......"],
                    [".......",
                     ".......",
                     ".......",
                     ".......",
                     "..#....",
                     ".#.....",
                     "#......"],
                    [".......",
                     ".......",
                     "....#..",
                     "...#...",
                     "..#....",
                     ".#.....",
                     "#......"]]
        case .heatmap:
            // Blocks of days, flickering between hit and missed.
            return [["###.###",
                     "###.###",
                     "###.###",
                     ".......",
                     "###.###",
                     "###.###",
                     "###.###"],
                    ["##..###",
                     "###.#.#",
                     "#.#.###",
                     ".......",
                     "###.##.",
                     "#.#.###",
                     "###..##"],
                    ["###.#.#",
                     "#.#.###",
                     "###.##.",
                     ".......",
                     "##..###",
                     "###.#.#",
                     "#.#.###"]]
        case .log:
            // Rows ticking upward as a newer entry arrives.
            return [[".......",
                     "#######",
                     ".......",
                     "#######",
                     ".......",
                     "#######",
                     "......."],
                    ["#######",
                     ".......",
                     "#######",
                     ".......",
                     "#######",
                     ".......",
                     "#######"]]
        }
    }

    /// Each icon keeps its own tempo — a flame flickers, a clock ticks — so the
    /// six cards never fall into lockstep with each other.
    var dotGlyphInterval: TimeInterval {
        switch self {
        case .tally: return 0.70
        case .streak: return 0.45
        case .elapsed: return 1.00
        case .trend: return 0.80
        case .heatmap: return 0.85
        case .log: return 0.90
        }
    }
}
