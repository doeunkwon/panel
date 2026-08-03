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

    private var widget: Widget { context.widget }

    /// A rename types words, and so does a note; only a reading wants digits.
    private var wantsNumberPad: Bool {
        context.purpose == .entry && widget.viewType.entryKind != .note
    }

    private var placeholder: String {
        switch context.purpose {
        case .rename: return "Name"
        case .entry: return widget.viewType.entryKind == .note ? "What happened" : "0.0"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // The Add Widget flow's block field: the base hue a step darker
            // than the page, never a grey control chrome.
            TextField("", text: $text, prompt: Text(placeholder).foregroundColor(theme.foreground.opacity(0.4)))
                .keyboardType(wantsNumberPad ? .decimalPad : .default)
                .focused($focused)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.foreground)
                .padding(.horizontal, 14)
                .frame(height: 60)
                .frame(maxWidth: .infinity)
                .background(theme.deepBox)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            // No dismiss button beside it — tapping outside the sheet or pulling
            // it down already does that, so confirming is the only action left
            // that needs one, and it takes the full width.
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
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 16)
        // Sized to the content rather than left generous: the field, the button
        // row and their padding come to about 140, so anything taller centres
        // the pair in the slack and opens a gap under the drag indicator.
        .presentationDetents([.height(168)])
        // The flow puts its controls on `background`, so the sheet has to sit
        // there too — on `surface` the secondary button would vanish into it.
        .presentationBackground(theme.background)
        .presentationDragIndicator(.visible)
        .onAppear {
            // A rename starts from the current name, so it can be edited rather
            // than retyped. Logging starts empty — there's nothing to amend.
            if context.purpose == .rename { text = widget.name }
            focused = true
        }
    }

    private func save() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        switch context.purpose {
        case .rename:
            widget.name = trimmed
        case .entry:
            switch widget.viewType.entryKind {
            case .note:
                modelContext.insert(Entry(timestamp: .now, note: trimmed, widget: widget))
            case .reading, .tap:
                guard let value = Double(trimmed) else { return }
                modelContext.insert(Entry(timestamp: .now, value: value, widget: widget))
            }
        }
        dismiss()
    }
}

#Preview("Log — Reading") {
    let container = try! ModelContainer(
        for: Widget.self, Entry.self, AppSettings.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let widget = Widget(name: "Weight", viewType: .trend, size: .wide, unit: "kg", target: .window(81, 82), sortIndex: 0)
    container.mainContext.insert(widget)
    return LogEntrySheet(context: LogSheetContext(widget: widget))
        .modelContainer(container)
        .environment(\.theme, ThemeEngine.ramp(hex: panelDefaultThemeHex))
}
