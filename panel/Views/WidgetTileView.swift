import SwiftUI

struct WidgetTileView: View {
    @Bindable var widget: Widget
    @Binding var isEditing: Bool
    var isDragging: Bool
    var dragTranslation: CGSize
    let onTapLog: () -> Void
    let onSubtract: () -> Void
    let onReset: () -> Void
    let onRemove: () -> Void
    let onDragChanged: (CGSize, CGPoint) -> Void
    let onDragEnded: () -> Void

    @Environment(\.theme) private var theme
    @State private var resizeTranslation: CGSize = .zero
    @State private var isResizing = false
    @State private var showResetConfirm = false
    @State private var showSubtractConfirm = false
    @State private var showResetRecordConfirm = false

    private var goal: Goal? { widget.goal }

    var body: some View {
        // The long-press-to-enter-edit gesture and the reorder drag both key off a
        // touch-and-hold, so they must never be attached at the same time —
        // otherwise they race for the same gesture and holding a tile does
        // nothing reliable. Only one is ever attached, based on `isEditing`.
        Group {
            if isEditing {
                tileBody
                    .offset(dragTranslation)
                    .scaleEffect(isDragging ? 1.05 : 1)
                    .gesture(
                        DragGesture(minimumDistance: 4, coordinateSpace: .named(panelGridCoordinateSpace))
                            .onChanged { value in
                                onDragChanged(value.translation, value.location)
                            }
                            .onEnded { _ in
                                onDragEnded()
                            }
                    )
            } else {
                tileBody.onLongPressGesture(minimumDuration: 0.45) {
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    isEditing = true
                }
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isEditing)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isDragging)
    }

    private var tileBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text((goal?.name ?? ""))
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.foregroundFaint)
                    .lineLimit(1)
                Spacer(minLength: 0)
                // Whatever tapping the tile already does needs no button of its
                // own — adding on most views, and resetting on elapsed, which
                // asks to confirm before it does anything. Only what has no
                // gesture behind it gets an icon.
                if !isEditing {
                    if widget.viewType == .streak {
                        HStack(spacing: 2) {
                            headerIcon("minus", action: onSubtract)
                            headerIcon("arrow.counterclockwise") { showResetRecordConfirm = true }
                        }
                    } else if widget.viewType == .tally || widget.viewType == .trend || widget.viewType == .heatmap {
                        // A heatmap gives no readout of what the last entry was
                        // — a tally shows its number falling and a trend its
                        // line, but a cell only shades, and on an untargeted one
                        // a single minus empties the day outright. Confirm it.
                        headerIcon("minus") {
                            if widget.viewType == .heatmap {
                                showSubtractConfirm = true
                            } else {
                                onSubtract()
                            }
                        }
                    }
                }
            }
            .frame(height: panelIconButtonSize)
            .padding(.trailing, isEditing ? 26 : 0)

            Spacer(minLength: 6)

            if let goal {
                contentView(for: goal)
            } else {
                Spacer()
            }
        }
        .padding(EdgeInsets(top: 18, leading: 10, bottom: 22, trailing: 10))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .overlay(alignment: .topTrailing) {
            if isEditing {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: panelIconGlyphSize, weight: .bold))
                        .foregroundStyle(theme.foreground)
                        .frame(width: panelIconButtonSize, height: panelIconButtonSize)
                }
                .padding(8)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if isEditing {
                resizeHandle
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isEditing else { return }
            if widget.viewType == .elapsed {
                showResetConfirm = true
            } else {
                onTapLog()
            }
        }
        .confirmationDialog(
            "Reset \(goal?.name ?? "this")?",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Reset", role: .destructive) { onTapLog() }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Remove the last entry?",
            isPresented: $showSubtractConfirm,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) { onSubtract() }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let lastEntryLabel {
                Text(lastEntryLabel)
            }
        }
        .confirmationDialog(
            "Reset \(goal?.name ?? "this")?",
            isPresented: $showResetRecordConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete every entry", role: .destructive) { onReset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            // Unlike the minus beside it, this isn't a correction — it clears
            // the history the streak is counted from, so both the run and the
            // all-time total go with it.
            Text("The current streak and the all-time total both return to zero.")
        }
    }

    /// When the entry about to be deleted was logged. `subtractLast` takes the
    /// most recent entry, so this reads the same one — naming it is the only way
    /// to tell a stray double-tap from today's log before it's gone.
    private var lastEntryLabel: String? {
        guard let goal, let last = GoalMetrics.latestEntry(goal) else { return nil }
        return last.timestamp.formatted(date: .abbreviated, time: .shortened)
    }

    /// Rest of the tile taps as "add," so a tap that merely lands a few points
    /// outside this icon's small visual box falls through to that instead —
    /// which reads as "the minus button doesn't work." The enlarged, inset hit
    /// region (bigger than the icon itself, invisible, doesn't affect layout)
    /// gives real margin for error. `highPriorityGesture` on top of that makes
    /// sure a tap landing inside this region always wins over the tile's own
    /// ancestor gestures (long-press-to-edit, tap-to-add) rather than racing them.
    private func headerIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Image(systemName: systemName)
            .font(.system(size: panelIconGlyphSize, weight: .semibold))
            .foregroundStyle(theme.foregroundFaint)
            .frame(width: panelIconButtonSize, height: panelIconButtonSize)
            .contentShape(Rectangle().inset(by: -10))
            .highPriorityGesture(TapGesture().onEnded(action))
    }

    @ViewBuilder
    private func contentView(for goal: Goal) -> some View {
        switch widget.viewType {
        case .tally: TallyContent(goal: goal, widget: widget)
        case .streak: StreakContent(goal: goal, widget: widget)
        case .elapsed: ElapsedContent(goal: goal, widget: widget)
        case .trend: TrendContent(goal: goal, widget: widget)
        case .heatmap: HeatmapContent(goal: goal, widget: widget)
        case .log: LogContent(goal: goal, widget: widget)
        }
    }

    private var resizeHandle: some View {
        Image(systemName: "arrow.down.right.and.arrow.up.left")
            .font(.system(size: panelIconGlyphSize, weight: .semibold))
            .foregroundStyle(theme.foregroundDim)
            .frame(width: panelIconButtonSize, height: panelIconButtonSize)
            .background(RoundedRectangle(cornerRadius: 6).fill(theme.surfaceRaised))
            .padding(6)
            // highPriorityGesture so this wins over the tile's own reorder drag,
            // which also covers this corner while editing.
            .highPriorityGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        isResizing = true
                        resizeTranslation = value.translation
                    }
                    .onEnded { value in
                        // Adjust from the tile's *current* size rather than assuming a
                        // starting point — otherwise a small drag on a wide/large tile
                        // snaps it back to small instead of leaving it unchanged.
                        var cs = widget.size.colSpan
                        if value.translation.width > 60 { cs = 2 }
                        else if value.translation.width < -60 { cs = 1 }

                        var rs = cs == 2 ? widget.size.rowSpan : 1
                        if cs == 2 {
                            if value.translation.height > 60 { rs = 2 }
                            else if value.translation.height < -60 { rs = 1 }
                        }

                        widget.size = cs == 1 ? .small : (rs == 2 ? .large : .wide)
                        isResizing = false
                        resizeTranslation = .zero
                    }
            )
    }
}
