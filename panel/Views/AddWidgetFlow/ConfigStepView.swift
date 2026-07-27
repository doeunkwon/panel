import SwiftUI

/// Step two: only the fields the chosen view actually reads at render time.
/// Nothing is asked "just in case" — if a view never consults a value, its
/// control is absent and a neutral value is stored on save.
///
/// Every choice is named rather than drawn. Text fields carry their meaning in
/// the placeholder, so those go unlabelled; every segmented row gets a label
/// above it, since a row of words needs to say what it is choosing between.
struct ConfigStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    private var view: ViewType { draft.view ?? .tally }
    private var modes: [EntryModeOption] { view.entryModes }

    var body: some View {
        textField("Pull-ups", text: $draft.name)

        // A single mode means the view can only read entries one way, so there
        // is nothing to put to the user.
        if modes.count > 1 {
            labelled("Each log") {
                segmented(modes, isSelected: { $0.mode == draft.mode }, select: { draft.mode = $0.mode }) { option in
                    optionText(option.label)
                }
            }
        }

        if draft.mode.needsUnit {
            textField("Reps, mg, km, h", text: $draft.unit)
        }

        if view.usesTarget {
            labelled("Target") {
                VStack(spacing: 6) {
                    segmented(TargetKind.allCases, isSelected: { $0 == draft.targetKind }, select: { draft.targetKind = $0 }) { kind in
                        optionText(kind.label)
                    }
                    if draft.hasTarget {
                        HStack(spacing: 4) {
                            numberField(draft.targetKind == .window ? "Lower" : "Value", text: $draft.targetValue)
                            if draft.targetKind == .window {
                                numberField("Upper", text: $draft.targetHigh)
                            }
                        }
                    }
                }
            }
        }

        if view.usesPeriod {
            labelled("Per") {
                segmented(Period.allKinds, isSelected: { $0.kind == draft.period.kind }, select: { draft.period = $0 }) { period in
                    optionText(period.label)
                }
            }
        }

        labelled("Size") {
            segmented(WidgetSize.allCases, isSelected: { $0 == draft.size }, select: { draft.size = $0 }) { size in
                optionText(size.label)
            }
        }
    }

    // MARK: - Building blocks

    private func labelled<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(theme.foregroundFaint)
            content()
        }
    }

    private func optionText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 4)
    }

    private func textField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(.system(size: 14, weight: .semibold))
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(theme.surface)
            .foregroundStyle(theme.foreground)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func numberField(_ placeholder: String, text: Binding<String>) -> some View {
        textField(placeholder, text: text)
            .keyboardType(.decimalPad)
    }

    private func segmented<T, Content: View>(
        _ options: [T],
        isSelected: @escaping (T) -> Bool,
        select: @escaping (T) -> Void,
        @ViewBuilder content: @escaping (T) -> Content
    ) -> some View {
        HStack(spacing: 3) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                Button {
                    select(option)
                } label: {
                    content(option)
                        .foregroundStyle(isSelected(option) ? theme.background : theme.foregroundDim)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(isSelected(option) ? theme.foreground : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
