import SwiftUI
import SwiftData

struct WidgetDraft {
    var name: String = ""
    var measurement: MeasurementType = .occurrence
    var polarity: Polarity = .moreBetter
    var targetKind: TargetKind = .none
    var targetValue: String = ""
    var targetHigh: String = ""
    var unit: String = ""
    var period: Period = .day
    var view: ViewType?
    var size: WidgetSize = .small

    var hasTarget: Bool { targetKind != .none }

    var semanticSummary: String {
        let namePart = name.isEmpty ? "Unnamed" : name
        let targetPart: String
        switch targetKind {
        case .none: targetPart = "no target"
        case .floor: targetPart = "floor \(targetValue.isEmpty ? "—" : targetValue) \(unit)"
        case .ceiling: targetPart = "ceiling \(targetValue.isEmpty ? "—" : targetValue) \(unit)"
        case .window: targetPart = "window \(targetValue.isEmpty ? "—" : targetValue)–\(targetHigh.isEmpty ? "—" : targetHigh) \(unit)"
        }
        return "\(namePart) — \(measurement.label.lowercased()), \(polarity == .moreBetter ? "more is better" : "less is better"), \(targetPart), per \(period.label.lowercased())."
    }
}

struct AddWidgetFlow: View {
    let nextSortIndex: Int

    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var step = 1
    @State private var draft = WidgetDraft()

    private var nextEnabled: Bool {
        switch step {
        case 1: return !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
        case 2: return !draft.hasTarget || !draft.targetValue.trimmingCharacters(in: .whitespaces).isEmpty
        default: return draft.view != nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 16).padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch step {
                    case 1: MeasurementStepView(draft: $draft)
                    case 2: ConfigStepView(draft: $draft)
                    default: ViewPickStepView(draft: $draft)
                    }
                }
                .padding(16)
            }

            footer.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .background(theme.background)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("NEW WIDGET")
                    .font(.system(size: 15, weight: .bold))
                    .tracking(0.9)
                    .foregroundStyle(theme.foreground)
                Spacer()
                Button("Cancel") { dismiss() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.foregroundFaint)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .frame(height: 32)

            HStack(spacing: 4) {
                ForEach(1...3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(step >= i ? theme.foregroundDim : theme.surfaceRaised)
                        .frame(height: 3)
                }
            }

            HStack {
                Text("MEASURED").foregroundStyle(step == 1 ? theme.foreground : theme.foregroundFaint)
                Spacer()
                Text("MEANING").foregroundStyle(step == 2 ? theme.foreground : theme.foregroundFaint)
                Spacer()
                Text("VIEW").foregroundStyle(step == 3 ? theme.foreground : theme.foregroundFaint)
            }
            .font(.system(size: 9, weight: .semibold))
            .tracking(1.2)
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Button(step == 1 ? "Cancel" : "Back") {
                if step == 1 { dismiss() } else { step -= 1 }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.foregroundDim)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Button(step == 3 ? "Add to panel" : "Continue") {
                if step < 3 { step += 1 } else { commit() }
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(theme.background)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(theme.foreground)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .disabled(!nextEnabled)
            .opacity(nextEnabled ? 1 : 0.35)
        }
    }

    private func commit() {
        guard let view = draft.view else { return }
        let target: Target
        switch draft.targetKind {
        case .none: target = .none
        case .floor: target = .floor(Double(draft.targetValue) ?? 1)
        case .ceiling: target = .ceiling(Double(draft.targetValue) ?? 1)
        case .window: target = .window(Double(draft.targetValue) ?? 0, Double(draft.targetHigh) ?? 0)
        }
        let goal = Goal(
            name: draft.name.trimmingCharacters(in: .whitespaces).uppercased(),
            measurementType: draft.measurement,
            unit: draft.unit.isEmpty ? nil : draft.unit.uppercased(),
            polarity: draft.polarity,
            target: target,
            period: draft.period
        )
        modelContext.insert(goal)
        let widget = Widget(viewType: view, size: draft.size, sortIndex: nextSortIndex, goal: goal)
        modelContext.insert(widget)
        dismiss()
    }
}

#Preview("Add Widget") {
    AddWidgetFlow(nextSortIndex: 0)
        .modelContainer(PreviewSupport.makeContainer())
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F6FA8"))
}
