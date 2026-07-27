import SwiftUI
import SwiftData

struct LogEntrySheet: View {
    let context: LogSheetContext

    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""
    @FocusState private var focused: Bool

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }

    private var title: String {
        switch context.kind {
        case .amount: return "Add amount"
        case .level: return "Log reading"
        case .note: return "Add entry"
        }
    }

    private var placeholder: String {
        switch context.kind {
        case .amount: return "1"
        case .level: return "0.0"
        case .note: return "What happened"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(theme.foreground)
                Spacer()
                Text("\(context.goal.name) · \(Date.now.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(theme.foregroundFaint)
            }

            // The Add Widget flow's block field: the base hue a step darker
            // than the page, never a grey control chrome.
            TextField("", text: $text, prompt: Text(placeholder).foregroundColor(theme.foreground.opacity(0.4)))
                .keyboardType(context.kind == .note ? .default : .decimalPad)
                .focused($focused)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.foreground)
                .padding(.horizontal, 14)
                .frame(height: 60)
                .frame(maxWidth: .infinity)
                .background(theme.deepBox)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            // Same pairing as the flow's footer: a fixed-width secondary action
            // on `surface`, and the primary filling the rest in `foreground`.
            HStack(spacing: 4) {
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foregroundDim)
                        .frame(width: 52, height: 46)
                        .background(theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Button(action: { save() }) {
                    Image(systemName: "checkmark")
                        .font(.system(size: panelIconGlyphSize, weight: .bold))
                        .foregroundStyle(theme.background)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(theme.foreground)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .disabled(isEmpty)
                .opacity(isEmpty ? 0.35 : 1)
            }
        }
        .padding(16)
        .presentationDetents([.height(240)])
        // The flow puts its controls on `background`, so the sheet has to sit
        // there too — on `surface` the secondary button would vanish into it.
        .presentationBackground(theme.background)
        .presentationDragIndicator(.visible)
        .onAppear { focused = true }
    }

    private func save() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        switch context.kind {
        case .amount:
            guard let value = Double(trimmed) else { return }
            modelContext.insert(Entry(timestamp: .now, value: value, goal: context.goal))
        case .level:
            guard let value = Double(trimmed) else { return }
            modelContext.insert(Entry(timestamp: .now, value: value, goal: context.goal))
        case .note:
            modelContext.insert(Entry(timestamp: .now, note: trimmed, goal: context.goal))
        }
        dismiss()
    }
}

#Preview("Log — Amount") {
    let container = try! ModelContainer(
        for: Goal.self, Entry.self, Widget.self, AppSettings.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let goal = Goal(name: "Pull-ups", measurementType: .amount, unit: "Reps", polarity: .moreBetter, target: .floor(20), period: .day)
    container.mainContext.insert(goal)
    let widget = Widget(viewType: .tally, size: .small, sortIndex: 0, goal: goal)
    container.mainContext.insert(widget)
    return LogEntrySheet(context: LogSheetContext(widget: widget, goal: goal, kind: .amount))
        .modelContainer(container)
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F6FA8"))
}
