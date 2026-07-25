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
    @State private var toast: String?
    @State private var draggingUUID: UUID?
    @State private var dragTranslation: CGSize = .zero
    @State private var tileFrames: [UUID: CGRect] = [:]
    @State private var toastTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 8)

            if let toast {
                Text(toast)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.foregroundDim)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .padding(.horizontal, 16)
                    .padding(.top, 9)
            } else if isEditing {
                Text("Drag to reorder · corner to resize · × to remove")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.foregroundFaint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .padding(.horizontal, 16)
                    .padding(.top, 9)
            }

            ScrollView {
                PanelGridLayout(spacing: 8) {
                    ForEach(widgets) { widget in
                        WidgetTileView(
                            widget: widget,
                            isEditing: $isEditing,
                            isDragging: draggingUUID == widget.uuid,
                            dragTranslation: draggingUUID == widget.uuid ? dragTranslation : .zero,
                            onTapLog: { handleTap(widget) },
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
        .sheet(isPresented: $showAddFlow) {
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
                Button("Done") { isEditing = false }
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(theme.background)
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background(theme.foreground)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Button { showSettings = true } label: {
                    Image(systemName: "circle.lefthalf.filled")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.deepBoxForeground)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 6).fill(theme.deepBox))
                }
                Button { showAddFlow = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.deepBoxForeground)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 6).fill(theme.deepBox))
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
            logImmediate(goal, value: goal.measurementType == .amount ? 1 : nil, message: "\(goal.name) +1")
        case .streak:
            if goal.measurementType == .level {
                logSheet = LogSheetContext(widget: widget, goal: goal, kind: .level)
            } else if GoalMetrics.metThisPeriod(goal) {
                showToast("\(goal.name) already marked this \(goal.period.label.lowercased())")
            } else {
                logImmediate(goal, message: "\(goal.name) marked")
            }
        case .elapsed:
            logImmediate(goal, message: "\(goal.name) clock reset to zero")
        case .heatmap:
            logImmediate(goal, message: "\(goal.name) marked today")
        case .trend:
            logSheet = LogSheetContext(widget: widget, goal: goal, kind: goal.measurementType == .level ? .level : .amount)
        case .log:
            logSheet = LogSheetContext(widget: widget, goal: goal, kind: .note)
        }
    }

    private func logImmediate(_ goal: Goal, value: Double? = nil, message: String) {
        let entry = Entry(timestamp: .now, value: value, goal: goal)
        modelContext.insert(entry)
        showToast(message)
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        toast = message
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !Task.isCancelled { toast = nil }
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
