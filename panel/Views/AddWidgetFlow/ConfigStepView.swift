import SwiftUI

struct ConfigStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    private var needsUnit: Bool { draft.measurement == .amount || draft.measurement == .level }

    var body: some View {
        if needsUnit {
            VStack(alignment: .leading, spacing: 4) {
                sectionLabel("UNIT")
                TextField("reps, mg, km, h", text: $draft.unit)
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(theme.surface)
                    .foregroundStyle(theme.foreground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            sectionLabel("POLARITY")
            segmentedRow(Polarity.allCases.filter { $0 != .neutral }, selection: $draft.polarity) { $0.label }
        }

        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("TARGET")
            segmentedRow(TargetKind.allCases, selection: $draft.targetKind) { $0.label }

            if draft.hasTarget {
                HStack(spacing: 4) {
                    TextField(draft.targetKind == .window ? "Lower" : "Value", text: $draft.targetValue)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(theme.surface)
                        .foregroundStyle(theme.foreground)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    if draft.targetKind == .window {
                        TextField("Upper", text: $draft.targetHigh)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(theme.surface)
                            .foregroundStyle(theme.foreground)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            sectionLabel("PERIOD")
            let columns = [GridItem(.adaptive(minimum: 70), spacing: 3)]
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(Period.allKinds, id: \.label) { p in
                    Button {
                        draft.period = p
                    } label: {
                        Text(p.label)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(isSelected(p) ? theme.background : theme.foregroundDim)
                            .padding(.horizontal, 8)
                            .frame(height: 38)
                            .frame(maxWidth: .infinity)
                            .background(isSelected(p) ? theme.foreground : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(3)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }

        Text(draft.semanticSummary)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(theme.foregroundDim)
    }

    private func isSelected(_ p: Period) -> Bool { p.kind == draft.period.kind }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(theme.foregroundFaint)
    }

    private func segmentedRow<T: Hashable>(_ options: [T], selection: Binding<T>, label: @escaping (T) -> String) -> some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.self) { option in
                Button {
                    selection.wrappedValue = option
                } label: {
                    Text(label(option))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(selection.wrappedValue == option ? theme.background : theme.foregroundDim)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(selection.wrappedValue == option ? theme.foreground : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .padding(3)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
