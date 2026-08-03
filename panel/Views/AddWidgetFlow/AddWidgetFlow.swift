import SwiftUI
import SwiftData

/// Everything a new tile needs, which is deliberately almost nothing: a view, a
/// name, a size, and — only where the view can use them — a unit and a target.
struct WidgetDraft {
    var view: ViewType?
    var name: String = ""
    var unit: String = ""
    var targetKind: TargetKind = .none
    var targetValue: String = ""
    var targetHigh: String = ""
    var size: WidgetSize = .small

    var hasTarget: Bool { targetKind != .none }

    /// Drops a target the newly chosen view can't honour, so switching from a
    /// tile that takes one to a tile that doesn't can't leave a stale shape
    /// behind for `commit` to save.
    mutating func select(view: ViewType) {
        self.view = view
        if !view.targetKinds.contains(targetKind) {
            targetKind = view.targetKinds.first ?? .none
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
        if view.usesTarget, draft.hasTarget {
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
                        .foregroundStyle(theme.foreground)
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
                        .foregroundStyle(theme.foreground)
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
        if view.usesTarget {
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
        let widget = Widget(
            name: draft.name.trimmingCharacters(in: .whitespaces),
            viewType: view,
            size: draft.size,
            unit: view.usesUnit && !unit.isEmpty ? unit : nil,
            target: target,
            sortIndex: nextSortIndex
        )
        modelContext.insert(widget)

        // Elapsed counts from its last entry, so with none it has nothing to
        // count from and sits frozen on a placeholder. Every other tile starting
        // empty is correct — you haven't done the thing yet — but "time since"
        // starts the moment you say you're tracking it.
        if view == .elapsed {
            modelContext.insert(Entry(timestamp: .now, widget: widget))
        }

        dismiss()
    }
}

#Preview("Add Widget") {
    AddWidgetFlow(nextSortIndex: 0)
        .modelContainer(PreviewSupport.makeContainer())
        .environment(\.theme, ThemeEngine.ramp(hex: panelDefaultThemeHex))
}
