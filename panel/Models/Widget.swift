import Foundation
import SwiftData

/// One tile on the panel, and everything it tracks.
///
/// This used to be two models — a `Widget` for how it looked and a `Goal` for
/// what it measured — related by a plain optional with no inverse and no delete
/// rule. Nothing in the schema stopped a goal outliving its widget, and
/// integrity rested on one function in a view remembering to delete both. They
/// were always one-to-one, so they are now one row: a tile *is* the thing it
/// tracks.
@Model
final class Widget {
    /// Kept alongside SwiftData's own identity because drag-reordering holds a
    /// tile's id in view state across a reorder.
    var uuid: UUID = UUID()
    var name: String = ""
    var viewTypeRaw: String = ViewType.tally.rawValue
    var sizeRaw: String = WidgetSize.small.rawValue
    var unit: String?
    var targetKindRaw: String = TargetKind.none.rawValue
    var targetValue: Double?
    var targetHigh: Double?
    var sortIndex: Int = 0
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Entry.widget)
    var entries: [Entry]? = []

    init(
        name: String,
        viewType: ViewType,
        size: WidgetSize,
        unit: String? = nil,
        target: Target = .none,
        sortIndex: Int
    ) {
        self.uuid = UUID()
        self.name = name
        self.viewTypeRaw = viewType.rawValue
        self.sizeRaw = size.rawValue
        self.unit = unit
        self.sortIndex = sortIndex
        self.createdAt = Date()
        self.entries = []
        self.setTarget(target)
    }

    var viewType: ViewType {
        get { ViewType(rawValue: viewTypeRaw) ?? .tally }
        set { viewTypeRaw = newValue.rawValue }
    }

    var size: WidgetSize {
        get { WidgetSize(rawValue: sizeRaw) ?? .small }
        set { sizeRaw = newValue.rawValue }
    }

    /// SwiftData can't store an enum with associated values, so the target is
    /// flattened across three columns and reassembled here. `setTarget` is the
    /// only writer and clears the columns a given kind doesn't use, so the
    /// combinations the schema technically permits never actually occur.
    var target: Target {
        get {
            switch TargetKind(rawValue: targetKindRaw) ?? .none {
            case .none: return .none
            case .floor: return .floor(targetValue ?? 0)
            case .ceiling: return .ceiling(targetValue ?? 0)
            case .window: return .window(targetValue ?? 0, targetHigh ?? 0)
            }
        }
        set { setTarget(newValue) }
    }

    private func setTarget(_ target: Target) {
        targetKindRaw = target.kind.rawValue
        switch target {
        case .none:
            targetValue = nil
            targetHigh = nil
        case .floor(let v), .ceiling(let v):
            targetValue = v
            targetHigh = nil
        case .window(let lo, let hi):
            targetValue = lo
            targetHigh = hi
        }
    }

    var entryList: [Entry] { entries ?? [] }
}
