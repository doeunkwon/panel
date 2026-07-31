import SwiftUI
import SwiftData

struct LogSheetContext: Identifiable {
    enum Kind { case amount, level, note }
    let widget: Widget
    let goal: Goal
    let kind: Kind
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

    private func remove(_ widget: Widget) {
        withAnimation {
            if let goal = widget.goal {
                modelContext.delete(goal)
            }
            modelContext.delete(widget)
        }
    }

    private func handleTap(_ widget: Widget) {
        guard let goal = widget.goal else { return }
        switch widget.viewType {
        case .tally:
            logImmediate(goal, value: goal.measurementType == .amount ? 1 : nil)
        case .streak:
            if goal.measurementType == .level {
                logSheet = LogSheetContext(widget: widget, goal: goal, kind: .level)
            } else if !GoalMetrics.metThisPeriod(goal) {
                logImmediate(goal)
            }
        case .elapsed:
            logImmediate(goal)
        case .heatmap:
            logImmediate(goal)
        case .trend:
            logSheet = LogSheetContext(widget: widget, goal: goal, kind: goal.measurementType == .level ? .level : .amount)
        case .log:
            logSheet = LogSheetContext(widget: widget, goal: goal, kind: .note)
        }
    }

    private func logImmediate(_ goal: Goal, value: Double? = nil) {
        modelContext.insert(Entry(timestamp: .now, value: value, goal: goal))
    }

    /// Minus undoes the most recent +1 tap rather than logging a negative
    /// event — there's no real-world meaning to "un-doing" a pull-up, this is
    /// just a correction for a mis-tap.
    private func subtractLast(_ widget: Widget) {
        guard let goal = widget.goal, let last = GoalMetrics.latestEntry(goal) else { return }
        modelContext.delete(last)
    }

    /// Clears the history a streak is counted from. Every metric on the tile is
    /// derived from the entries at render time, so deleting them is the whole
    /// reset — there's no stored streak or total to zero separately.
    private func resetRecord(_ widget: Widget) {
        guard let goal = widget.goal else { return }
        withAnimation {
            for entry in goal.entryList {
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
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F6FA8"))
}

#Preview("Dashboard — Fern") {
    DashboardView()
        .modelContainer(PreviewSupport.makeContainer(themeHex: "#2F7A44"))
        .environment(\.theme, ThemeEngine.ramp(hex: "#2F7A44"))
}
