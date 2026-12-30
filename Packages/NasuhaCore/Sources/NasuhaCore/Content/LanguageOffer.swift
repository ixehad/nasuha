import Foundation

/// Which languages the app shows.
///
/// English and Arabic are shown everywhere. A home language is shown only in its own
/// country: Bangla in Bangladesh. The phone's time zone tells the app where it is, so this
/// works without the internet, and the app never asks for the person's location.
public enum LanguageOffer {
    /// Languages shown everywhere.
    public static let global: Set<String> = ["en", "ar"]

    /// The time zones of each home language's country. "Asia/Dacca" is the older name.
    public static let homeTimeZones: [String: Set<String>] = [
        "bn": ["Asia/Dhaka", "Asia/Dacca"],
    ]

    public static func isOffered(_ language: String, timeZone: TimeZone = .current) -> Bool {
        global.contains(language) || homeTimeZones[language]?.contains(timeZone.identifier) == true
    }

    /// Keeps the sources whose language is shown here.
    public static func offered(_ sources: [TranslationSource], timeZone: TimeZone = .current) -> [TranslationSource] {
        sources.filter { isOffered($0.language, timeZone: timeZone) }
    }

    /// The phone's language list without the home languages that are not shown here, such as
    /// ["bn-BD", "ar"] to ["ar"]. Never empty.
    public static func interfaceLanguages(_ preferred: [String], timeZone: TimeZone = .current) -> [String] {
        let kept = preferred.filter { code in
            let base = code.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map { $0.lowercased() } ?? code
            return homeTimeZones[base] == nil || isOffered(base, timeZone: timeZone)
        }
        return kept.isEmpty ? ["en"] : kept
    }
}
