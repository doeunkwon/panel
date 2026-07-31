import SwiftUI

/// Step two: only the fields the chosen view actually reads at render time.
/// Nothing is asked "just in case" — if a view never consults a value, its
/// control is absent and a neutral value is stored on save.
///
/// One panel, not a stack of cards. The whole form is a single rounded block a
/// step darker than the page, scored into cells by thin gaps that let the page
/// show through — so the divisions are cut *out* of the panel rather than drawn
/// on it, which keeps the rule about separation coming from flat colour rather
/// than from strokes. Instruments sit on that panel at the far end of the scale
/// from it: choices with a handful of options are knobs whose pointer angle
/// reports position in the set, and a two-way choice is a switch whose block
/// throws between two positions.
struct ConfigStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    private var view: ViewType { draft.view ?? .tally }
    private var modes: [EntryModeOption] { view.entryModes }
    /// Depends on the mode as well as the view, since how entries are read
    /// decides which target shapes mean anything.
    private var targetKinds: [TargetKind] { view.targetKinds(for: draft.mode) }

    /// Width of the scored gaps. This is the page showing through, not a stroke.
    private let scoreWidth: CGFloat = 3

    /// Lets the switch's filled block travel between positions as one moving
    /// object rather than fading out of one slot and into the other.
    @Namespace private var switchThumb

    private var columns: [GridItem] {
        [GridItem(.flexible(), spacing: scoreWidth), GridItem(.flexible(), spacing: scoreWidth)]
    }

    private enum Instrument: Int, Identifiable {
        case mode, target, period, size, filler
        var id: Int { rawValue }
    }

    /// Target goes last, after the instruments that are fixed for a given view.
    /// It's the only one whose presence depends on the mode — a streak gains it
    /// when set to test readings — so anywhere earlier in the order it would
    /// push everything after it along as the switch is thrown. At the end it
    /// takes the slot the trailing blank was holding and nothing else moves.
    ///
    /// That blank keeps the last row full: an odd count would otherwise leave a
    /// gap in the panel where the page shows through as a notch in its edge.
    private var instruments: [Instrument] {
        var list: [Instrument] = []
        if modes.count > 1 { list.append(.mode) }
        if view.usesPeriod { list.append(.period) }
        list.append(.size)
        if !targetKinds.isEmpty { list.append(.target) }
        if !list.count.isMultiple(of: 2) { list.append(.filler) }
        return list
    }

    var body: some View {
        VStack(spacing: scoreWidth) {
            HStack(spacing: scoreWidth) {
                blockField("Pull-ups", text: $draft.name)
                if draft.mode.needsUnit {
                    blockField("Unit", text: $draft.unit)
                        .frame(width: 108)
                }
            }

            LazyVGrid(columns: columns, spacing: scoreWidth) {
                ForEach(instruments) { instrument in
                    switch instrument {
                    case .mode:
                        switchCard(
                            options: modes.map(\.label),
                            selection: modes.firstIndex { $0.mode == draft.mode } ?? 0
                        ) { draft.select(mode: modes[$0].mode, in: view) }
                    case .target:
                        knobCard(
                            label: "Target",
                            values: targetKinds.map(\.label),
                            selection: targetKinds.firstIndex(of: draft.targetKind) ?? 0
                        ) { draft.targetKind = targetKinds[$0] }
                    case .period:
                        knobCard(
                            label: "Per",
                            values: Period.allKinds.map(\.label),
                            selection: Period.allKinds.firstIndex { $0.kind == draft.period.kind } ?? 0
                        ) { draft.period = Period.allKinds[$0] }
                    case .size:
                        knobCard(
                            label: "Size",
                            values: WidgetSize.allCases.map(\.label),
                            selection: WidgetSize.allCases.firstIndex(of: draft.size) ?? 0
                        ) { draft.size = WidgetSize.allCases[$0] }
                    case .filler:
                        theme.deepBox
                    }
                }
            }

            if draft.hasTarget {
                HStack(spacing: scoreWidth) {
                    blockField(draft.targetKind == .window ? "Lower" : "Value", text: $draft.targetValue)
                        .keyboardType(.decimalPad)
                    if draft.targetKind == .window {
                        blockField("Upper", text: $draft.targetHigh)
                            .keyboardType(.decimalPad)
                    }
                }
            }
        }
        // The page colour sits behind everything, so every gap left between
        // cells reads as a scored line without any of them being drawn.
        .background(theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Instruments

    /// A knob that steps to its next value on tap. The pointer's angle is the
    /// only thing inside it, so a five-way and a three-way knob look different
    /// at a glance; the value itself is reported in the cell's footer.
    private func knobCard(
        label: String,
        values: [String],
        selection: Int,
        select: @escaping (Int) -> Void
    ) -> some View {
        Button {
            select((selection + 1) % max(values.count, 1))
        } label: {
            cell(label: label, value: values.indices.contains(selection) ? values[selection] : "—") {
                GeometryReader { geo in
                    let side = min(geo.size.width, geo.size.height)
                    let pointerRadius: CGFloat = 4
                    let orbit = side / 2 - pointerRadius - 9
                    let angle = -Double.pi / 2 + 2 * .pi * Double(selection) / Double(max(values.count, 1))

                    ZStack {
                        Circle().fill(accent)
                        Circle()
                            .fill(theme.background)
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

    /// A switch. Both options hold fixed positions in the cell, and the filled
    /// block is a thumb that travels to whichever one is live — so it shows the
    /// current state and the throw it would take to change it. The labels double
    /// as the caption, which is why this cell carries no footer of its own.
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
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isSelected ? theme.background : theme.foregroundFaint)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                        .padding(.vertical, isSelected ? 0 : 8)
                        .frame(maxWidth: .infinity)
                        // The live position takes the cell's slack, so the thumb
                        // is a block and the idle position is only its label.
                        .frame(maxHeight: isSelected ? .infinity : nil)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(accent)
                                    .matchedGeometryEffect(id: "switchThumb", in: switchThumb)
                            }
                        }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.deepBox)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Panel parts

    /// The instruments sit at whichever end of the scale the panel isn't, so
    /// they read as hardware set into the surface rather than another tint of
    /// it. Black does that against every theme except Ink, whose panel is
    /// already near the floor — there the same job needs the light end instead.
    private var accent: Color {
        theme.isDark ? theme.foreground : .black
    }

    /// One division of the panel: a header splitting what the control is from
    /// where it currently stands — name faint on the left, value solid on the
    /// right — with the instrument itself beneath. Reading down the panel gives
    /// the configuration as a list of name/value pairs.
    private func cell<Content: View>(
        label: String,
        value: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.foregroundFaint)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let value {
                    Text(value)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.foreground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.deepBox)
    }

    /// Text entry as another division of the same panel, so a typed value and a
    /// dialled one read as the same kind of thing.
    private func blockField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundColor(theme.foreground.opacity(0.4)))
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(theme.foreground)
            .padding(.horizontal, 14)
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .background(theme.deepBox)
    }
}
