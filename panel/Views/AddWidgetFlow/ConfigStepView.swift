import SwiftUI

/// Step two: only the fields the chosen view actually reads at render time.
/// Nothing is asked "just in case" — if a view never consults a value, its
/// control is absent and a neutral value is stored on save.
///
/// Laid out as a bento of instrument panels rather than a form. Every control
/// is a solid block of `deepBox` — the base hue taken a step *darker* than the
/// background, never black — sitting in a `surface` card with its name set small
/// and faint underneath. The block is the readout, the caption only says what it
/// belongs to. Choices with a handful of options are knobs that
/// advance on tap, the pointer showing position in the set; a two-way choice is
/// a switch whose filled block throws between two fixed positions.
struct ConfigStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    private var view: ViewType { draft.view ?? .tally }
    private var modes: [EntryModeOption] { view.entryModes }
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    /// Lets the switch's filled block travel between positions as one moving
    /// object rather than fading out of one slot and into the other.
    @Namespace private var switchThumb

    var body: some View {
        HStack(spacing: 8) {
            blockField("Pull-ups", text: $draft.name)
            if draft.mode.needsUnit {
                blockField("Unit", text: $draft.unit)
                    .frame(width: 96)
            }
        }

        LazyVGrid(columns: columns, spacing: 8) {
            // A single mode means the view can only read entries one way, so
            // there is nothing to put to the user.
            if modes.count > 1 {
                switchCard(
                    options: modes.map(\.label),
                    selection: modes.firstIndex { $0.mode == draft.mode } ?? 0
                ) { draft.mode = modes[$0].mode }
            }

            if view.usesTarget {
                knobCard(
                    label: "Target",
                    values: TargetKind.allCases.map(\.label),
                    selection: TargetKind.allCases.firstIndex(of: draft.targetKind) ?? 0
                ) { draft.targetKind = TargetKind.allCases[$0] }
            }

            if view.usesPeriod {
                knobCard(
                    label: "Per",
                    values: Period.allKinds.map(\.label),
                    selection: Period.allKinds.firstIndex { $0.kind == draft.period.kind } ?? 0
                ) { draft.period = Period.allKinds[$0] }
            }

            knobCard(
                label: "Size",
                values: WidgetSize.allCases.map(\.label),
                selection: WidgetSize.allCases.firstIndex(of: draft.size) ?? 0
            ) { draft.size = WidgetSize.allCases[$0] }
        }

        if view.usesTarget, draft.hasTarget {
            HStack(spacing: 8) {
                blockField(draft.targetKind == .window ? "Lower" : "Value", text: $draft.targetValue)
                    .keyboardType(.decimalPad)
                if draft.targetKind == .window {
                    blockField("Upper", text: $draft.targetHigh)
                        .keyboardType(.decimalPad)
                }
            }
        }
    }

    // MARK: - Instruments

    /// A knob that steps to its next value on tap. The pointer's angle is the
    /// only thing reporting position in the set, so a five-way and a three-way
    /// knob look different at a glance even before the readout is read.
    private func knobCard(
        label: String,
        values: [String],
        selection: Int,
        select: @escaping (Int) -> Void
    ) -> some View {
        Button {
            select((selection + 1) % max(values.count, 1))
        } label: {
            card(label: label) {
                GeometryReader { geo in
                    let side = min(geo.size.width, geo.size.height)
                    let pointerRadius: CGFloat = 4
                    let orbit = side / 2 - pointerRadius - 8
                    let angle = -Double.pi / 2 + 2 * .pi * Double(selection) / Double(max(values.count, 1))

                    ZStack {
                        Circle().fill(theme.deepBox)

                        Text(values.indices.contains(selection) ? values[selection] : "—")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(theme.foreground)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .padding(.horizontal, 20)

                        Circle()
                            .fill(theme.foreground)
                            .frame(width: pointerRadius * 2, height: pointerRadius * 2)
                            .position(
                                x: geo.size.width / 2 + cos(angle) * orbit,
                                y: geo.size.height / 2 + sin(angle) * orbit
                            )
                    }
                }
                .aspectRatio(1, contentMode: .fit)
            }
        }
        .buttonStyle(.plain)
    }

    /// A switch. Both options hold fixed positions in the card, and the filled
    /// block is a thumb that travels to whichever one is live — so the card
    /// shows the current state and the throw it would take to change it. The
    /// labels double as the caption, which is why this card carries no name of
    /// its own: what it chooses between is already written on it.
    private func switchCard(
        options: [String],
        selection: Int,
        select: @escaping (Int) -> Void
    ) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.18)) {
                select((selection + 1) % max(options.count, 1))
            }
        } label: {
            VStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    let isSelected = index == selection
                    Text(option)
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(isSelected ? theme.background : theme.foregroundFaint)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                        .padding(.vertical, isSelected ? 0 : 8)
                        .frame(maxWidth: .infinity)
                        // The live position takes the card's slack, so the thumb
                        // is a block and the idle position is only its label.
                        .frame(maxHeight: isSelected ? .infinity : nil)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(theme.foreground)
                                    .matchedGeometryEffect(id: "switchThumb", in: switchThumb)
                            }
                        }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    /// The shared shell: instrument on top, its name small and faint beneath.
    private func card<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 8) {
            content()
            Text(label)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(theme.foregroundFaint)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    /// Text entry as one of the same solid blocks, so a typed value and a
    /// dialled one read as the same kind of thing.
    private func blockField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundColor(theme.foreground.opacity(0.45)))
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(theme.foreground)
            .padding(.horizontal, 14)
            .frame(height: 56)
            .frame(maxWidth: .infinity)
            .background(theme.deepBox)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
