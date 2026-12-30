import Foundation

// Read-only content, as stored in nasuha.sqlite by tools/build_content.py.
// None of this text is written in the app: every string comes from a source
// file under content-src/ (see CONTENT-POLICY.md).

public enum RevelationPlace: String, Codable, Sendable {
    case makkah, madinah
}

public struct Surah: Hashable, Sendable, Identifiable {
    public var id: Int { number }
    public let number: Int
    public let nameArabic: String
    public let nameTransliterated: String
    public let nameEnglish: String
    public let place: RevelationPlace?
    public let ayahCount: Int
    /// Position in the revelation order the content was built with. Nil when not loaded.
    public let revelationOrder: Int?
    /// The bismillah line as Tanzil gives it, when the surah has one before ayah 1.
    public let bismillah: String?
}

public struct Ayah: Hashable, Sendable, Identifiable {
    public var id: AyahKey { key }
    public let key: AyahKey
    /// Tanzil Uthmani text, unchanged.
    public let arabic: String
}

public struct TranslationSource: Hashable, Sendable, Identifiable {
    public var id: String { key }
    /// QuranEnc key, e.g. "english_saheeh".
    public let key: String
    /// ISO 639-1 code, e.g. "en", "bn".
    public let language: String
    public let title: String
    /// QuranEnc version, shown in the app next to the translation.
    public let version: String
    public let lastUpdate: String?
}

public struct Translation: Hashable, Sendable {
    public let sourceKey: String
    public let key: AyahKey
    public let text: String
    public let footnotes: String?

    /// The text without its footnote numbers, such as "[1354]" or "[১]", for places that do not
    /// show the footnotes. Only those numbers go: every word stays exactly as published.
    public var textWithoutFootnoteNumbers: String {
        guard !(footnotes ?? "").isEmpty else { return text }
        return text
            // The space before a number goes with it, unless that would join two words.
            .replacingOccurrences(of: #"[ \u00A0]?\[[0-9০-৯]+\](?=[\s\p{P}]|$)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\[[0-9০-৯]+\]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// One reference to a source book. Hadith refs carry a number (sunnah.com
/// numbering) and a grade; tafsir refs carry a location.
public struct SourceRef: Hashable, Sendable {
    public let book: String
    public let number: String?
    public let numbering: String?
    public let grade: String?
    public let location: String?
    public let ayah: String?
    public let edition: String?
    public let page: String?
}

public struct StoryStep: Hashable, Sendable {
    public let text: String
    public let language: String
}

/// A curated set that has a story of revelation, found by its ayah.
public struct StoryPointer: Hashable, Sendable, Identifiable {
    public var id: String { setID }
    public let setID: String
    public let key: AyahKey

    public init(setID: String, key: AyahKey) {
        self.setID = setID
        self.key = key
    }
}

public struct Story: Hashable, Sendable {
    public let steps: [StoryStep]
    /// Only present when the source itself gives a one-line summary.
    public let oneLine: String?
    /// Language of `oneLine`, e.g. "en".
    public let oneLineLanguage: String?
    public let refs: [SourceRef]
}

public struct RevelationInfo: Hashable, Sendable {
    public let place: RevelationPlace?
    public let order: Int?
    public let periodText: String?
    public let ageMin: Int?
    public let ageMax: Int?
    /// Always true for ages and dates. The UI shows "approx." when set.
    public let approx: Bool
    public let scholarsDiffer: Bool
    public let refs: [SourceRef]
}

public struct TafsirExcerpt: Hashable, Sendable {
    public let book: String
    public let language: String
    public let text: String
    public let location: String?
    /// The ayahs the text explains together, such as "54–55"; nil when it explains one ayah.
    public let covers: String?
}

/// One passage of Tafsir Ibn Kathir whose English was translated by AI.
public struct KathirPassage: Hashable, Sendable {
    /// The English with its marks; see `runs`.
    public let english: String
    /// Ibn Kathir's own words, unchanged.
    public let arabic: String
    /// True when something was left out before this passage.
    public let followsOmission: Bool
    public let volume: Int
    /// "424" or "424–425", in the Dar Taybah edition.
    public let pages: String

    /// A piece of the English.
    public enum Run: Hashable, Sendable {
        case text(String)
        /// Words of the published Qur'an translation, with the ayah they are from.
        case quran(String, AyahKey)
        /// An Arabic word kept in Latin letters, such as "as-Samad".
        case arabicWord(String)
    }

    /// The English without its marks: `{2:255|words}` for the Qur'an and `~word` for a kept word.
    public var runs: [Run] {
        var out: [Run] = []
        func addText(_ text: Substring) {
            var rest = text
            while let match = rest.firstMatch(of: #/~([\p{L}'’\-]+)/#) {
                if match.range.lowerBound > rest.startIndex { out.append(.text(String(rest[..<match.range.lowerBound]))) }
                out.append(.arabicWord(String(match.1)))
                rest = rest[match.range.upperBound...]
            }
            if !rest.isEmpty { out.append(.text(String(rest))) }
        }
        var rest = english[...]
        while let match = rest.firstMatch(of: #/\{(\d+):(\d+)\|([^{}]*)\}/#) {
            addText(rest[..<match.range.lowerBound])
            let words = match.3
            if words.hasPrefix("~") {
                out.append(.arabicWord(String(words.dropFirst())))
            } else if let surah = Int(match.1), let ayah = Int(match.2) {
                out.append(.quran(String(words), AyahKey(surah: surah, ayah: ayah)))
            }
            rest = rest[match.range.upperBound...]
        }
        addText(rest)
        return out
    }

    public var plainEnglish: String {
        runs.map { run in
            switch run {
            case .text(let s), .quran(let s, _), .arabicWord(let s): s
            }
        }.joined()
    }
}

/// A hadith that the Ibn Kathir passages of an ayah quote, with the scholars who graded it.
public struct KathirHadith: Hashable, Sendable {
    public let book: String
    public let number: String
    public let grade: String
    public let graders: String
}

/// The passages of Tafsir Ibn Kathir on one ayah. AI translated the English and no scholar has
/// checked it yet, so it is a type of its own: it must never be shown without saying so.
public struct KathirExplanation: Hashable, Sendable {
    public let passages: [KathirPassage]
    public let hadith: [KathirHadith]

    /// Always "en": the only language there is.
    public static let language = "en"
    public static let book = "Tafsir Ibn Kathir"

    /// "vol. 8, p. 424–425"; one entry for each place, without repeats.
    public var locations: [String] {
        var out: [String] = []
        for passage in passages {
            let place = "vol. \(passage.volume), p. \(passage.pages)"
            if !out.contains(place) { out.append(place) }
        }
        return out
    }
}

/// A curated set: one ayah with its context, story and timing.
public struct AyahSet: Hashable, Sendable, Identifiable {
    public let id: String
    public let ayah: AyahKey
    public let topics: [String]
    public let before: [AyahKey]
    public let after: [AyahKey]
    public let story: Story?
    public let when: RevelationInfo?
    public let tafsirRefs: [SourceRef]
    /// True for sets loaded from content-src/sample/. These must be replaced from source before release.
    public let isSample: Bool
}

public struct ContentMeta: Hashable, Sendable {
    public let contentVersion: String
    public let builtAt: String
    public let values: [String: String]
}
