import SwiftUI

struct MeasurementStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("NAME")
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(theme.foregroundFaint)
            TextField("Pull-ups", text: $draft.name)
                .font(.system(size: 14, weight: .semibold))
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(theme.surface)
                .foregroundStyle(theme.foreground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }

        VStack(alignment: .leading, spacing: 4) {
            Text("WHAT IS MEASURED")
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(theme.foregroundFaint)

            VStack(spacing: 4) {
                ForEach(MeasurementType.allCases) { measure in
                    Button {
                        draft.measurement = measure
                        draft.view = nil
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .lastTextBaseline) {
                                Text(measure.label)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(theme.foreground)
                                Spacer()
                                Text("\(measure.availableViewCount)/6 views")
                                    .font(.system(size: 9, weight: .semibold))
                                    .tracking(0.6)
                                    .foregroundStyle(theme.foregroundFaint)
                                    .monospacedDigit()
                            }
                            Text(measure.detail)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(theme.foregroundDim)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(draft.measurement == measure ? theme.surfaceHigh : theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
