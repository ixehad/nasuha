import Foundation
import NasuhaCore

/// The language of the app's own screens.
enum AppLanguage {
    /// Shows the screens in English when the phone asks for a language that is not shown here
    /// (see `LanguageOffer`). Call it before anything reads a localized text.
    ///
    /// It lasts until the app closes and is not saved, so the language chosen in iOS Settings
    /// stays as it is and is used again in its own country.
    static func keepToOffered() {
        let defaults = UserDefaults.standard
        let preferred = defaults.stringArray(forKey: key) ?? Locale.preferredLanguages
        let shown = LanguageOffer.interfaceLanguages(preferred)
        guard shown != preferred else { return }
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments[key] = shown
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }

    private static let key = "AppleLanguages"
}
