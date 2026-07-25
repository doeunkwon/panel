import Foundation
import SwiftData

@Model
final class Entry {
    var timestamp: Date = Date()
    var value: Double?
    var note: String?
    @Attribute(.externalStorage) var photoData: Data?
    var goal: Goal?

    init(
        timestamp: Date = Date(),
        value: Double? = nil,
        note: String? = nil,
        photoData: Data? = nil,
        goal: Goal? = nil
    ) {
        self.timestamp = timestamp
        self.value = value
        self.note = note
        self.photoData = photoData
        self.goal = goal
    }
}
