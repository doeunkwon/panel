import Foundation
import SwiftData

@Model
final class AppSettings {
    var themeColorHex: String = "#2F6FA8"

    init(themeColorHex: String = "#2F6FA8") {
        self.themeColorHex = themeColorHex
    }
}
