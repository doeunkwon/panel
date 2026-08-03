import SwiftUI
import SwiftData

struct LogSheetContext: Identifiable {
    /// Both jobs are one short text field over a tile, so they share a sheet
    /// rather than having two that look identical and drift apart.
    enum Purpose { case entry, rename }

    let widget: Widget
    var purpose: Purpose = .entry
    var id: PersistentIdentifier { widget.persistentModelID }
}

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Query(sort: \Widget.sortIndex) private var widgets: [Widget]

    @State private var isEditing = false
    @State private var showAddFlow = false
    @State private var showSettings = false
    @State private var logSheet: LogSheetContext?
    @State private var draggingUUID: UUID?
    @State private var dragTranslation: CGSize = .zero
    @State private var tileFrames: [UUID: CGRect] = [:]

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 8)

            ScrollView {
                PanelGridLayout(spacing: 4) {
                    ForEach(widgets) { widget in
                        WidgetTileView(
                            widget: widget,
                            isEditing: $isEditing,
                            isDragging: draggingUUID == widget.uuid,
                            dragTranslation: draggingUUID == widget.uuid ? dragTranslation : .zero,
                            onTapLog: { handleTap(widget) },
                            onSubtract: { subtractLast(widget) },
                            onReset: { resetRecord(widget) },
                            onRename: { logSheet = LogSheetContext(widget: widget, purpose: .rename) },
                            onRemove: { remove(widget) },
                            onDragChanged: { translation, location in
                                handleDragChanged(widget: widget, translation: translation, location: location)
                            },
                            onDragEnded: { handleDragEnded() }
                        )
                        .gridSpan(colSpan: widget.size.colSpan, rowSpan: widget.size.rowSpan)
                        .zIndex(draggingUUID == widget.uuid ? 1 : 0)
                        .background(
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: WidgetFramePreferenceKey.self,
                                    value: [widget.uuid: geo.frame(in: .named(panelGridCoordinateSpace))]
                                )
                            }
                        )
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, 40)
                .coordinateSpace(name: panelGridCoordinateSpace)
                .onPreferenceChange(WidgetFramePreferenceKey.self) { tileFrames = $0 }
            }
        }
        .background(theme.background)
        .fullScreenCover(isPresented: $showAddFlow) {
            AddWidgetFlow(nextSortIndex: (widgets.map(\.sortIndex).max() ?? -1) + 1)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
        }
        .sheet(item: $logSheet) { context in
            LogEntrySheet(context: context)
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text("PANEL")
                .font(.system(size: 15, weight: .bold))
                .tracking(0.9)
                .foregroundStyle(theme.foreground)
            Spacer()
            if isEditing {
                Button { isEditing = false } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foreground)
                        .frame(width: panelIconButtonSize, height: panelIconButtonSize)
                }
            } else {
                Button { showSettings = true } label: {
                    Image(systemName: "circle.lefthalf.filled")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foreground)
                        .frame(width: panelIconButtonSize, height: panelIconButtonSize)
                }
                Button { showAddFlow = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: panelIconGlyphSize, weight: .semibold))
                        .foregroundStyle(theme.foreground)
                        .frame(width: panelIconButtonSize, height: panelIconButtonSize)
                }
            }
        }
        .frame(height: 32)
    }

    /// Entries cascade from the tile, so this is the whole deletion — there is
    /// no second row to remember.
    private func remove(_ widget: Widget) {
        withAnimation {
            modelContext.delete(widget)
        }
    }

    /// What a tap does follows from the tile's `entryKind`, which follows from
    /// its view type — nothing configurable decides it. Taps log straight away;
    /// the two kinds that need something typed open the sheet.
    private func handleTap(_ widget: Widget) {
        switch widget.viewType.entryKind {
        case .tap:
            // A streak already counted today doesn't log twice — a second tap
            // would add an entry that changes nothing on screen.
            guard widget.viewType != .streak || !Metrics.metToday(widget) else { return }
            modelContext.insert(Entry(timestamp: .now, widget: widget))
        case .reading, .note:
            logSheet = LogSheetContext(widget: widget)
        }
    }

    /// Minus undoes the most recent +1 tap rather than logging a negative
    /// event — there's no real-world meaning to "un-doing" a pull-up, this is
    /// just a correction for a mis-tap.
    private func subtractLast(_ widget: Widget) {
        guard let last = Metrics.latestEntry(widget) else { return }
        modelContext.delete(last)
    }

    /// Clears the history a streak is counted from. Every metric on the tile is
    /// derived from the entries at render time, so deleting them is the whole
    /// reset — there's no stored streak or total to zero separately.
    private func resetRecord(_ widget: Widget) {
        withAnimation {
            for entry in widget.entryList {
                modelContext.delete(entry)
            }
        }
    }

    private func handleDragChanged(widget: Widget, translation: CGSize, location: CGPoint) {
        draggingUUID = widget.uuid
        dragTranslation = translation

        guard let target = tileFrames.first(where: { $0.key != widget.uuid && $0.value.contains(location) }),
              let fromIndex = widgets.firstIndex(where: { $0.uuid == widget.uuid }),
              let toIndex = widgets.firstIndex(where: { $0.uuid == target.key }),
              fromIndex != toIndex else { return }

        var ordered = widgets
        ordered.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            for (index, w) in ordered.enumerated() { w.sortIndex = index }
        }
    }

    private func handleDragEnded() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            draggingUUID = nil
            dragTranslation = .zero
        }
    }
}

#Preview("Dashboard — Sky") {
    DashboardView()
        .modelContainer(PreviewSupport.makeContainer())
        .environment(\.theme, ThemeEngine.ramp(hex: panelDefaultThemeHex))
}

#Preview("Dashboard — Fern") {
    DashboardView()
        .modelContainer(PreviewSupport.makeContainer(themeHex: "#2F7A44"))
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F7A44"))
}
