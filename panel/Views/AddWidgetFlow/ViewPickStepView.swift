import SwiftUI

/// Step one: pick what the tile does. Six flat cards in rows of two, separated
/// by tone alone — no icons, no borders, no shadows. Each card is a two-tier
/// block: the name set solid and tracked, the line beneath it dropped to a dim,
/// lighter weight of the same hue, so one card carries a hierarchy without a
/// second color family. Between the two sits an icon built from the same dots
/// the trend chart uses as paper, filling the space the type leaves.
struct ViewPickStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    private let columns = [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(ViewType.allCases) { view in
                let isSelected = draft.view == view
                Button {
                    draft.select(view: view)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(view.label)
                            .font(.system(size: 20, weight: .bold))
                            .tracking(1.4)
                            .foregroundStyle(isSelected ? theme.background : theme.foreground)
                        // The dot field is square, and the card is sized by it
                        // rather than the other way round. A fixed card ratio
                        // can't produce a square here — the type above and below
                        // takes a share of the height that varies with how the
                        // sentence wraps, so whatever was left over for the dots
                        // was never 1:1.
                        animatedGlyph(for: view, isSelected: isSelected)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .padding(.vertical, 8)

                        Text(view.detail)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(isSelected ? theme.background.opacity(0.6) : theme.foregroundDim)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 22)
                    // Rows in a grid take the height of their tallest card, so
                    // this lets the shorter one fill rather than leaving a step
                    // in the row. The square is unaffected — it's fixed by its
                    // own ratio, so the slack goes to the spacer under the text.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(isSelected ? theme.foreground : theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 28))
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Only the selected card's glyph runs. Six loops ticking at once turns the
    /// grid into a wall of movement with nothing to look at; holding the rest on
    /// their first frame makes the animation a property of the choice you've
    /// made rather than ambient decoration.
    @ViewBuilder
    private func animatedGlyph(for view: ViewType, isSelected: Bool) -> some View {
        if isSelected {
            let frames = view.dotGlyphFrames
            let interval = view.dotGlyphInterval
            // Frames advance off absolute time rather than a stored tick, so a
            // card scrolling in or being reselected picks up mid-loop instead of
            // restarting. Nothing is wrapped in `withAnimation`: it should snap.
            TimelineView(.periodic(from: .now, by: interval)) { context in
                let tick = Int(context.date.timeIntervalSinceReferenceDate / interval)
                glyphField(frames[((tick % frames.count) + frames.count) % frames.count], isSelected: true)
            }
        } else {
            glyphField(view.dotGlyphFrames[0], isSelected: false)
        }
    }

    /// The trend chart's dotted paper, held flat — matching min and max opacity
    /// drops the chart's centre-weighted fade, so the field reads as one muted
    /// tone and the only thing drawing the eye is the glyph.
    private func glyphField(_ frame: [String], isSelected: Bool) -> some View {
        DotGrid(
            // A selected card inverts to `foreground`, which puts far more
            // contrast under the paper than `surface` does — the same tone
            // strength that reads as a backdrop on an idle card competes
            // with the glyph on a selected one, so it's pulled well back.
            tone: isSelected ? theme.background.opacity(0.28) : theme.surfaceHigh,
            // Held flat at full strength: matching min and max drops the
            // chart's centre-weighted fade, and anything under 1 on top of
            // that leaves the paper barely there against the card.
            minOpacity: 1,
            maxOpacity: 1,
            glyph: frame,
            glyphTone: isSelected ? theme.background : theme.foreground,
            glyphDotDiameter: 4.5
        )
    }
}
