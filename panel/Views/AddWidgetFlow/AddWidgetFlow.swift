import SwiftUI
import SwiftData

struct WidgetDraft {
    var view: ViewType?
    var name: String = ""
    var mode: EntryMode = .count
    var unit: String = ""
    var targetKind: TargetKind = .none
    var targetValue: String = ""
    var targetHigh: String = ""
    var period: Period = .day
    var size: WidgetSize = .small

    var hasTarget: Bool { targetKind != .none }

    /// Switching views can invalidate the current mode, since each view offers
    /// its own set. Falling back to the new view's first option keeps the draft
    /// coherent rather than leaving a mode the view can't render.
    mutating func select(view: ViewType) {
        self.view = view
        let options = view.entryModes
        if !options.contains(where: { $0.mode == mode }) {
            mode = options[0].mode
        }
        normalizeTarget(for: view)
    }

    /// The mode decides which target shapes are meaningful, so it can't be set
    /// without re-checking the target alongside it.
    mutating func select(mode: EntryMode, in view: ViewType) {
        self.mode = mode
        normalizeTarget(for: view)
    }

    /// Drops a target the current view and mode can't honour. Where a target is
    /// required rather than optional — a streak testing readings — the first
    /// allowed shape stands in, since `.none` isn't on offer there.
    private mutating func normalizeTarget(for view: ViewType) {
        let kinds = view.targetKinds(for: mode)
        if kinds.isEmpty {
            targetKind = .none
        } else if !kinds.contains(targetKind) {
            targetKind = kinds[0]
        }
    }
}

struct AddWidgetFlow: View {
    let nextSortIndex: Int

    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var step = 1
    @State private var draft = WidgetDraft()

    private var canAdvance: Bool {
        guard let view = draft.view else { return false }
        guard step == 2 else { return true }

        if draft.name.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        if view.usesTarget(for: draft.mode), draft.hasTarget {
            if draft.targetValue.trimmingCharacters(in: .whitespaces).isEmpty { return false }
            if draft.targetKind == .window, draft.targetHigh.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        }
        return true
    }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 16).padding(.vertical, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if step == 1 {
                        ViewPickStepView(draft: $draft)
                    } else {
                        ConfigStepView(draft: $draft)
                    }
                }
                .padding(8)
            }

            footer.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .background(theme.background)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top) {
                Text("New Widget")
                    .font(.system(size: 28, weight: .heavy))
                    .tracking(0.9)
                    .foregroundStyle(theme.foreground)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foregroundFaint)
                        .frame(width: panelIconButtonSize, height: panelIconButtonSize)
                }
            }

            // The bar alone marks progress — the step names it used to carry
            // said nothing the current screen doesn't already show.
            HStack(spacing: 4) {
                ForEach(1...2, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(step >= i ? theme.foreground : theme.surfaceRaised)
                        .frame(height: 3)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            if step > 1 {
                Button(action: { step -= 1 }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foregroundDim)
                        .frame(width: 52, height: 46)
                        .background(theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            Button(action: { if step == 1 { step = 2 } else { commit() } }) {
                Image(systemName: step == 1 ? "chevron.right" : "checkmark")
                    .font(.system(size: panelIconGlyphSize, weight: .bold))
                    .foregroundStyle(theme.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(theme.foreground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .disabled(!canAdvance)
            .opacity(canAdvance ? 1 : 0.35)
        }
    }

    private func commit() {
        guard let view = draft.view else { return }

        // Only persist what the chosen view actually reads. Anything it ignores
        // is stored neutral rather than carrying a value the user never set and
        // no rendering path will ever consult.
        let target: Target
        if view.usesTarget(for: draft.mode) {
            switch draft.targetKind {
            case .none: target = .none
            case .floor: target = .floor(Double(draft.targetValue) ?? 1)
            case .ceiling: target = .ceiling(Double(draft.targetValue) ?? 1)
            case .window: target = .window(Double(draft.targetValue) ?? 0, Double(draft.targetHigh) ?? 0)
            }
        } else {
            target = .none
        }

        let unit = draft.unit.trimmingCharacters(in: .whitespaces)
        let goal = Goal(
            name: draft.name.trimmingCharacters(in: .whitespaces),
            measurementType: draft.mode.measurement,
            unit: draft.mode.needsUnit && !unit.isEmpty ? unit : nil,
            polarity: .moreBetter,
            target: target,
            period: view.usesPeriod ? draft.period : .allTime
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
