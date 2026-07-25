import Foundation
import SwiftData

@Model
final class Widget {
    var uuid: UUID = UUID()
    var viewTypeRaw: String = ViewType.tally.rawValue
    var sizeRaw: String = WidgetSize.small.rawValue
    var sortIndex: Int = 0
    var goal: Goal?

    init(viewType: ViewType, size: WidgetSize, sortIndex: Int, goal: Goal?) {
        self.viewTypeRaw = viewType.rawValue
        self.sizeRaw = size.rawValue
        self.sortIndex = sortIndex
        self.goal = goal
    }

    var viewType: ViewType {
        get { ViewType(rawValue: viewTypeRaw) ?? .tally }
        set { viewTypeRaw = newValue.rawValue }
    }

    var size: WidgetSize {
        get { WidgetSize(rawValue: sizeRaw) ?? .small }
        set { sizeRaw = newValue.rawValue }
    }
}
