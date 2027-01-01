import Foundation

/// Where an ayah sits relative to the one being read.
public enum ContextRole: String, Sendable {
    case before, today, after
}

/// One ayah in the "ayahs around it" list.
public struct ContextRow: Hashable, Sendable, Identifiable {
    public var id: AyahKey { key }
    public let key: AyahKey
    public let role: ContextRole
    public let arabic: String
    public let translations: [Translation]
}

/// A translation together with the source it came from.
public struct SourcedTranslation: Hashable, Sendable, Identifiable {
    public var id: String { source.key }
    public let source: TranslationSource
    public let translation: Translation

    public init(source: TranslationSource, translation: Translation) {
        self.source = source
        self.translation = translation
    }
}

/// The story of an ayah's revelation in one language, as its source gives it.
public struct StoryText: Hashable, Sendable, Identifiable {
    public var id: String { language }
    public let language: String
    public let steps: [StoryStep]
}

/// Everything the Ayah screen shows for one curated set. Every string is read
/// from the content database; nothing is written or shortened here.
public struct AyahDetail: Hashable, Sendable, Identifiable {
    public var id: String { ayahSet.id }
    public let ayahSet: AyahSet
    public let surah: Surah?
    public let arabic: String
    public let translations: [SourcedTranslation]
    /// Up to two ayahs before and two after, in reading order, with today's in the middle.
    public let near: [ContextRow]
    /// A wider range in the same surah. Equal to `near` when there is nothing more to show.
    public let more: [ContextRow]
    /// The story in each reading language its source has, English last, or in the source's own
    /// language when it has none of them. Empty when the set has no story.
    public let stories: [StoryText]
    /// True when a reading language is missing from `stories`, because the source does not have it.
    public let storyLacksALanguage: Bool
    /// The one-line summary, only when the source gives one in a reading language.
    public let oneLine: String?
    public let tafsir: [TafsirExcerpt]
    /// Explanations of this ayah in languages the reader hasn't chosen, Arabic last. The Ayah screen
    /// offers them when there is no explanation in a reading language.
    public let otherTafsir: [TafsirExcerpt]
    /// Passages of Tafsir Ibn Kathir translated by AI, for people who read English. Nil when there are none.
    public let kathir: KathirExplanation?
    /// Other ayahs of the same surah, within the wider range, that have their own story of revelation.
    public let nearbyStories: [StoryPointer]
    public let contentVersion: String
    public let textCredit: String?

    public var reference: String {
        [surah?.nameTransliterated, ayahSet.ayah.description].compactMap { $0 }.joined(separator: " ")
    }

    public var place: RevelationPlace? { ayahSet.when?.place ?? surah?.place }

    public var hasMoreContext: Bool { more.count > near.count }
}

public struct AyahDetailLoader {
    /// How far "Show more" reaches on each side of today's ayah.
    public static let wideReach = 5

    private let store: ContentStore
    private let isOffered: (String) -> Bool

    /// `isOffered` says which languages may be shown (see `LanguageOffer`).
    public init(store: ContentStore, isOffered: @escaping (String) -> Bool = { LanguageOffer.isOffered($0) }) {
        self.store = store
        self.isOffered = isOffered
    }

    /// The translation sources to read with: the user's choices that exist in the
    /// database, in their order. Falls back to the first English source, then to any.
    public func resolveSources(preferred: [String]) throws -> [TranslationSource] {
        let all = try store.translationSources().filter { isOffered($0.language) }
        let chosen = preferred.compactMap { key in all.first { $0.key == key } }
        if !chosen.isEmpty { return chosen }
        if let english = all.first(where: { $0.language == "en" }) { return [english] }
        return Array(all.prefix(1))
    }

    /// The story once for each reading language it has. English is on from the start, so a language
    /// the reader added comes before it, as in the explanation. When the story has none of them, it
    /// is in the language the source gives first.
    static func stories(from steps: [StoryStep], languages: [String]) -> [StoryText] {
        var found: [String] = []
        for language in languages where !found.contains(language) && steps.contains(where: { $0.language == language }) {
            found.append(language)
        }
        if found.isEmpty, let first = steps.first { found = [first.language] }
        found = found.filter { $0 != "en" } + found.filter { $0 == "en" }
        return found.map { language in StoryText(language: language, steps: steps.filter { $0.language == language }) }
    }

    /// `extraTafsirLanguages` adds explanations in languages that have no chosen translation, such as Arabic.
    /// The story follows the chosen translations, like the explanation does.
    public func load(setID: String, preferredTranslations: [String],
                     extraTafsirLanguages: [String] = []) throws -> AyahDetail? {
        guard let set = try store.ayahSet(id: setID), let ayah = try store.ayah(set.ayah) else { return nil }
        let sources = try resolveSources(preferred: preferredTranslations)
        let sourceKeys = sources.map(\.key)
        let languages = sources.map(\.language)
        let surah = try store.surah(set.ayah.surah)

        let nearKeys = Array(set.before.suffix(2)) + [set.ayah] + Array(set.after.prefix(2))
        var wideKeys = set.before + [set.ayah] + set.after
        if let surah {
            let known = wideKeys.filter { $0.surah == set.ayah.surah }.map(\.ayah)
            let low = max(1, min(known.min() ?? set.ayah.ayah, set.ayah.ayah - Self.wideReach))
            let high = min(surah.ayahCount, max(known.max() ?? set.ayah.ayah, set.ayah.ayah + Self.wideReach))
            let range = (low...high).map { AyahKey(surah: set.ayah.surah, ayah: $0) }
            wideKeys = wideKeys.filter { $0.surah != set.ayah.surah && $0 < set.ayah }
                + range
                + wideKeys.filter { $0.surah != set.ayah.surah && $0 > set.ayah }
        }

        let allKeys = Array(Set(nearKeys + wideKeys))
        let texts = try store.translations(for: allKeys, sources: sourceKeys)
        func rows(_ keys: [AyahKey]) throws -> [ContextRow] {
            try keys.compactMap { key in
                guard let a = try store.ayah(key) else { return nil }
                let role: ContextRole = key == set.ayah ? .today : (key < set.ayah ? .before : .after)
                return ContextRow(key: key, role: role, arabic: a.arabic, translations: texts[key] ?? [])
            }
        }

        let translations: [SourcedTranslation] = (texts[set.ayah] ?? []).compactMap { t in
            sources.first { $0.key == t.sourceKey }.map { SourcedTranslation(source: $0, translation: t) }
        }

        var stories: [StoryText] = []
        var storyLacksALanguage = false
        var oneLine: String?
        if let story = set.story {
            stories = Self.stories(from: story.steps.filter { isOffered($0.language) }, languages: languages)
            storyLacksALanguage = !languages.allSatisfy { language in stories.contains { $0.language == language } }
            if let line = story.oneLine, let lineLanguage = story.oneLineLanguage, languages.contains(lineLanguage) {
                oneLine = line
            }
        }

        let sameSurah = wideKeys.filter { $0.surah == set.ayah.surah }.map(\.ayah)
        var nearbyStories: [StoryPointer] = []
        if let low = sameSurah.min(), let high = sameSurah.max() {
            nearbyStories = try store.storySets(surah: set.ayah.surah, ayahs: low...high).filter { $0.key != set.ayah }
        }

        let shownLanguages = Array(Set(languages + extraTafsirLanguages.filter(isOffered)))
        let otherLanguages = try store.tafsirLanguages().filter { isOffered($0) && !shownLanguages.contains($0) }
        let otherTafsir = try store.tafsir(for: set.ayah, languages: otherLanguages)
            .sorted { ($0.language == "ar" ? 1 : 0) < ($1.language == "ar" ? 1 : 0) }

        let meta = try store.meta()
        return AyahDetail(
            ayahSet: set, surah: surah, arabic: ayah.arabic, translations: translations,
            near: try rows(nearKeys), more: try rows(wideKeys),
            stories: stories, storyLacksALanguage: storyLacksALanguage, oneLine: oneLine,
            tafsir: try store.tafsir(for: set.ayah, languages: shownLanguages),
            otherTafsir: otherTafsir,
            kathir: languages.contains(KathirExplanation.language) ? try store.kathir(for: set.ayah) : nil,
            nearbyStories: nearbyStories,
            contentVersion: meta.contentVersion, textCredit: meta.values["tanzil_credit"])
    }
}

public extension SourceRef {
    /// "Sahih al-Bukhari 4950 (sahih)" or "Tafsir Ibn Kathir, 93:1–3".
    var display: String {
        var out = book
        if let number, !number.isEmpty { out += " \(number)" }
        if let location, !location.isEmpty { out += ", \(location)" }
        if let ayah, !ayah.isEmpty { out += ", \(ayah)" }
        if let page, !page.isEmpty { out += ", p. \(page)" }
        if let grade, !grade.isEmpty { out += " (\(grade))" }
        return out
    }

    /// True for hadith references, which carry a collection number.
    var isNumbered: Bool { !(number ?? "").isEmpty }
}

public extension RevelationInfo {
    /// "40" or "40–41". Nil when the set gives no age.
    var ageText: String? {
        switch (ageMin, ageMax) {
        case let (min?, max?): min == max ? "\(min)" : "\(min)\u{2013}\(max)"
        case let (value?, nil), let (nil, value?): "\(value)"
        default: nil
        }
    }
}
