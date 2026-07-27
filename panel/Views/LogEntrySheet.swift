import SwiftUI
import SwiftData

struct LogEntrySheet: View {
    let context: LogSheetContext

    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""
    @FocusState private var focused: Bool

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

            TextField(placeholder, text: $text)
                .keyboardType(context.kind == .note ? .default : .decimalPad)
                .focused($focused)
                .font(.system(size: 19, weight: .semibold))
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(theme.surfaceRaised)
                .foregroundStyle(theme.foreground)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack(spacing: 4) {
                Button("Discard") { dismiss() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.foregroundDim)
                    .frame(height: 46)
                    .frame(maxWidth: .infinity)
                    .background(theme.surfaceRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                Button("Record") { save() }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(theme.background)
                    .frame(height: 46)
                    .frame(maxWidth: .infinity)
                    .background(theme.foreground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(text.trimmingCharacters(in: .whitespaces).isEmpty ? 0.35 : 1)
            }
        }
        .padding(16)
        .presentationDetents([.height(220)])
        .presentationBackground(theme.surface)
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
