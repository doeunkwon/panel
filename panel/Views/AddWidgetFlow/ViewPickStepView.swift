import SwiftUI

struct ViewPickStepView: View {
    @Binding var draft: WidgetDraft
    @Environment(\.theme) private var theme

    private var availableCount: Int {
        ViewType.allCases.filter { ViewRules.availability(for: draft.measurement, view: $0, hasTarget: draft.hasTarget).isAvailable }.count
    }

    var body: some View {
        Text("\(availableCount) of 6 views can render \(draft.measurement.label.lowercased()) data\(draft.hasTarget ? " with a \(draft.targetKind.label.lowercased()) target. Unsupported views state their reason." : ". Views this setup cannot support state the reason.")")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(theme.foregroundDim)

        VStack(spacing: 4) {
            ForEach(ViewType.allCases) { view in
                let availability = ViewRules.availability(for: draft.measurement, view: view, hasTarget: draft.hasTarget)
                let isAvailable = availability.isAvailable
                let isSelected = draft.view == view

                Button {
                    if isAvailable { draft.view = view }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .lastTextBaseline) {
                            Text(view.label)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(theme.foreground)
                            Spacer()
                            Text(isAvailable ? (isSelected ? "SELECTED" : "AVAILABLE") : "UNAVAILABLE")
                                .font(.system(size: 9, weight: .semibold))
                                .tracking(1.0)
                                .foregroundStyle(theme.foregroundFaint)
                        }
                        Text(isAvailable ? view.detail : (availability.reason ?? ""))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(theme.foregroundDim)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(isSelected ? theme.surfaceHigh : theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .opacity(isAvailable ? 1 : 0.4)
                }
                .buttonStyle(.plain)
                .disabled(!isAvailable)
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            Text("TILE SIZE")
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(theme.foregroundFaint)
            HStack(spacing: 3) {
                ForEach(WidgetSize.allCases, id: \.self) { size in
                    Button {
                        draft.size = size
                    } label: {
                        Text(size.label)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(draft.size == size ? theme.background : theme.foregroundDim)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(draft.size == size ? theme.foreground : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(3)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }

        VStack(alignment: .leading, spacing: 12) {
            Text(draft.name.isEmpty ? "UNNAMED" : draft.name.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(theme.foregroundFaint)
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text("—")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(theme.surfaceHigh)
                Text(draft.unit.isEmpty ? draft.measurement.label : draft.unit)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(theme.foregroundFaint)
            }
            Text("\((draft.view?.label ?? "No view")) · \(draft.period.label) · no entries")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(theme.foregroundDim)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
