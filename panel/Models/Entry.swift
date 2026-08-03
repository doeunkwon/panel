import Foundation
import SwiftData

/// One logged event. What it carries depends on the tile it belongs to: a tap
/// records only its timestamp, a trend reading fills `value`, and a log entry
/// fills `note`. The tile's view type says which, so nothing here has to.
@Model
final class Entry {
    var timestamp: Date = Date()
    var value: Double?
    var note: String?
    var widget: Widget?

    init(timestamp: Date = Date(), value: Double? = nil, note: String? = nil, widget: Widget? = nil) {
        self.timestamp = timestamp
        self.value = value
        self.note = note
        self.widget = widget
    }
}
