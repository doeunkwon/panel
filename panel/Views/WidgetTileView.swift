import SwiftUI

struct WidgetTileView: View {
    @Bindable var widget: Widget
    @Binding var isEditing: Bool
    var isDragging: Bool
    var dragTranslation: CGSize
    let onTapLog: () -> Void
    let onSubtract: () -> Void
    let onReset: () -> Void
    let onRename: () -> Void
    let onRemove: () -> Void
    let onDragChanged: (CGSize, CGPoint) -> Void
    let onDragEnded: () -> Void

    @Environment(\.theme) private var theme
    @State private var resizeTranslation: CGSize = .zero
    @State private var isResizing = false
    @State private var showResetConfirm = false
    @State private var showResetRecordConfirm = false
    @State private var showDeleteConfirm = false

    var body: some View {
        // The context menu and the reorder drag both key off a touch-and-hold,
        // so they must never be attached at the same time — otherwise they race
        // for the same gesture and holding a tile does nothing reliable. Only
        // one is ever attached, based on `isEditing`.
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
                tileBody.contextMenu { menu }
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isEditing)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isDragging)
    }

    /// Everything a tile can do that isn't tapping it. These used to be icons in
    /// the tile's own corner, which cost every tile a permanent row of chrome
    /// and still left no room for deleting or rearranging. A held tile has all
    /// the room it needs, and the tile face is left to its number.
    @ViewBuilder
    private var menu: some View {
        if let undoLabel = widget.viewType.undoLabel {
            Button {
                onSubtract()
            } label: {
                Label(undoLabel, systemImage: "arrow.uturn.backward")
            }
            .disabled(!canUndo)
        }

        // Destructive on every view, including elapsed. Its reset adds an entry
        // rather than deleting any, but what it costs you is the same — the time
        // the clock had accumulated is gone — so it gets the same red warning.
        Button(role: .destructive) {
            // Elapsed's reset restarts the clock rather than clearing it, so it
            // goes through the tile-tap dialog; the rest destroy history.
            if widget.viewType.resetClearsHistory {
                showResetRecordConfirm = true
            } else {
                showResetConfirm = true
            }
        } label: {
            Label(widget.viewType.resetLabel, systemImage: "arrow.counterclockwise")
        }
        .disabled(widget.entryList.isEmpty)

        Divider()

        Button {
            onRename()
        } label: {
            Label("Rename", systemImage: "pencil")
        }

        Button {
            isEditing = true
        } label: {
            Label("Edit dashboard", systemImage: "square.grid.2x2")
        }

        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Label("Delete widget", systemImage: "trash")
        }
    }

    private var tileBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(widget.name)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.foregroundFaint)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(height: panelIconButtonSize)

            Spacer(minLength: 6)

            contentView
        }
        .padding(EdgeInsets(top: 18, leading: 10, bottom: 22, trailing: 10))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .overlay(alignment: .bottomTrailing) {
            if isEditing {
                resizeHandle
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isEditing else { return }
            // Restarting an elapsed clock throws away however long it had been
            // running, so it asks first — unless it isn't running, in which case
            // there's nothing to lose and the tap just starts it.
            if widget.viewType == .elapsed, !widget.entryList.isEmpty {
                showResetConfirm = true
            } else {
                onTapLog()
            }
        }
        .confirmationDialog(
            "\(widget.viewType.resetLabel)?",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(widget.viewType.resetLabel, role: .destructive) { onTapLog() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(widget.viewType.resetMessage)
        }
        .confirmationDialog(
            "\(widget.viewType.resetLabel)?",
            isPresented: $showResetRecordConfirm,
            titleVisibility: .visible
        ) {
            Button(widget.viewType.resetLabel, role: .destructive) { onReset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            // Unlike undoing one entry, this isn't a correction — it clears the
            // history the tile is counted from, so everything it reports goes.
            Text(widget.viewType.resetMessage)
        }
        .confirmationDialog(
            "Delete widget?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { onRemove() }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// Undo takes the most recent entry. On a tile that records against the day,
    /// that's only offered while the most recent entry *is* today's — otherwise
    /// undo would reach back into a day the tile can no longer log into, and the
    /// mark it removed could never be put back.
    private var canUndo: Bool {
        guard let last = Metrics.latestEntry(widget) else { return false }
        guard widget.viewType.undoLimitedToToday else { return true }
        return Calendar.current.isDateInToday(last.timestamp)
    }

    @ViewBuilder
    private var contentView: some View {
        switch widget.viewType {
        case .tally: TallyContent(widget: widget)
        case .streak: StreakContent(widget: widget)
        case .elapsed: ElapsedContent(widget: widget)
        case .trend: TrendContent(widget: widget)
        case .heatmap: HeatmapContent(widget: widget)
        case .log: LogContent(widget: widget)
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
