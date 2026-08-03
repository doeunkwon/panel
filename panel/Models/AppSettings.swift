import Foundation
import SwiftData

/// A single row, enforced rather than assumed: the settings sheet inserts one
/// when it finds none, and without a uniqueness constraint a second could be
/// created and leave the active theme down to whichever row was read first.
@Model
final class AppSettings {
    @Attribute(.unique) var id: String = "settings"
    var themeColorHex: String = panelDefaultThemeHex

    init(themeColorHex: String = panelDefaultThemeHex) {
        self.id = "settings"
        self.themeColorHex = themeColorHex
    }
}
