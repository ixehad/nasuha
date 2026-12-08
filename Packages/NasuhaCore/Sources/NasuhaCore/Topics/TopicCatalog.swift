import Foundation

/// One topic the user can pick. `label` is the English text and also the
/// String Catalog key, so the app localises it with `String(localized:)`.
public struct Topic: Hashable, Sendable, Identifiable {
    public let id: String
    public let label: String
    /// Notification title, e.g. "Ayah of hope".
    public let reminderTitle: String
    /// Featured topics are listed on the Setup screen. The rest are found by search or under "More topics".
    public let isFeatured: Bool

    public init(id: String, label: String, reminderTitle: String? = nil, isFeatured: Bool = true) {
        self.id = id
        self.label = label
        self.reminderTitle = reminderTitle ?? label
        self.isFeatured = isFeatured
    }
}

public struct TopicGroup: Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let note: String?
    public let topics: [Topic]

    public init(id: String, title: String, note: String?, topics: [Topic]) {
        self.id = id
        self.title = title
        self.note = note
        self.topics = topics
    }

    /// This group with only the topics that pass the test, or nil when none do.
    public func keeping(_ isIncluded: (Topic) -> Bool) -> TopicGroup? {
        let kept = topics.filter(isIncluded)
        return kept.isEmpty ? nil : TopicGroup(id: id, title: title, note: note, topics: kept)
    }
}

/// Finding topics by name, in the app's language or in English.
public enum TopicSearch {
    /// Lower-cased with accents and punctuation removed, so "Qur'an" and "quran" compare alike.
    public static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber || $0 == " " }
    }

    /// The words of a search, ready to compare. Empty when there is nothing to search for.
    public static func words(_ query: String) -> [String] {
        folded(query).split(separator: " ").map(String.init)
    }

    /// Topics whose shown name or English name contains every word of the search, in catalogue order.
    public static func matches(_ query: String, in groups: [TopicGroup], name: (Topic) -> String) -> [Topic] {
        let wanted = words(query)
        guard !wanted.isEmpty else { return [] }
        return groups.flatMap(\.topics).filter { topic in
            let haystack = folded(name(topic)) + " " + folded(topic.label)
            return wanted.allSatisfy(haystack.contains)
        }
    }
}

/// The topics in the order shown on the Setup screen. Featured topics are listed;
/// the rest are found under "More topics" and by search.
/// IDs are stable: curated sets in content-src/sets/ refer to them.
public enum TopicCatalog {
    public static let ramadanTopicID = "ramadan"

    public static let groups: [TopicGroup] = [
        TopicGroup(id: "heart", title: "For your heart", note: nil, topics: [
            Topic(id: "hope", label: "Hope", reminderTitle: "Ayah of hope"),
            Topic(id: "mercy", label: "Mercy & forgiveness", reminderTitle: "Ayah of mercy"),
            Topic(id: "patience", label: "Patience in hardship", reminderTitle: "Ayah of patience"),
            Topic(id: "worry", label: "Worry & trust in Allah", reminderTitle: "Ayah of trust in Allah"),
            Topic(id: "grief", label: "Grief & loss", reminderTitle: "Ayah for grief"),
            Topic(id: "alone", label: "Feeling alone", reminderTitle: "Ayah for when you feel alone"),
            Topic(id: "gratitude", label: "Gratitude", reminderTitle: "Ayah of gratitude"),
        ]),
        TopicGroup(id: "grow", title: "Return & grow", note: nil, topics: [
            Topic(id: "tawbah", label: "Tawbah", reminderTitle: "Ayah of tawbah"),
            Topic(id: "soul", label: "Purify the soul", reminderTitle: "Ayah to purify the soul"),
            Topic(id: "character", label: "Good character", reminderTitle: "Ayah of good character"),
            Topic(id: "taqwa", label: "Taqwa", reminderTitle: "Ayah of taqwa"),
        ]),
        TopicGroup(id: "stories", title: "Stories", note: nil, topics: [
            Topic(id: "why", label: "Stories of revelation", reminderTitle: "A story of revelation"),
            Topic(id: "prophets", label: "Prophets' stories", reminderTitle: "From the prophets' stories"),
            Topic(id: "seerah", label: "Prophet Muhammad ﷺ", reminderTitle: "Ayah about the Prophet ﷺ"),
            Topic(id: "trials", label: "Hardships of the prophets", reminderTitle: "Hardships of the prophets"),
            Topic(id: "women", label: "Women of the Qur'an", reminderTitle: "Women of the Qur'an"),
            Topic(id: "nations", label: "Lessons from past nations", reminderTitle: "Lessons from past nations"),
        ]),
        TopicGroup(id: "life", title: "Daily life", note: nil, topics: [
            Topic(id: "family", label: "Family & parents", reminderTitle: "Ayah about family"),
            Topic(id: "marriage", label: "Marriage", reminderTitle: "Ayah about marriage"),
            Topic(id: "money", label: "Money & honesty", reminderTitle: "Ayah about honesty"),
            Topic(id: "salah", label: "Salah & worship", reminderTitle: "Ayah about salah"),
            Topic(id: "justice", label: "Justice & people", reminderTitle: "Ayah about justice"),
        ]),
        TopicGroup(id: "special", title: "Ramadan & special days",
                   note: "What Ramadan is, why we fast, and the night of Qadr. During Ramadan these come first.",
                   topics: [
            Topic(id: "ramadan", label: "Ramadan & fasting", reminderTitle: "Ayah of Ramadan"),
            Topic(id: "qadr", label: "Laylat al-Qadr", reminderTitle: "Ayah of Laylat al-Qadr"),
            Topic(id: "hajj", label: "Hajj & Eid al-Adha", reminderTitle: "Ayah of Hajj"),
            Topic(id: "jumuah", label: "Jumu'ah (Friday)", reminderTitle: "Ayah for Jumu'ah"),
        ]),
        TopicGroup(id: "akhirah", title: "Du'a & Akhirah", note: nil, topics: [
            Topic(id: "dua", label: "Du'as of the Qur'an", reminderTitle: "A du'a from the Qur'an"),
            Topic(id: "akhirah", label: "Akhirah & Jannah", reminderTitle: "Ayah about the Akhirah"),
            Topic(id: "signs", label: "Signs in creation", reminderTitle: "Signs in creation"),
        ]),
        TopicGroup(id: "character", title: "The heart and good character", note: nil, topics: [
            Topic(id: "excellence", label: "Excellence (Ihsan)", isFeatured: false),
            Topic(id: "brotherhood", label: "Brotherhood", isFeatured: false),
            Topic(id: "istiqamah", label: "Steadfastness (Istiqamah)", isFeatured: false),
            Topic(id: "reconciliation", label: "Making peace between people", isFeatured: false),
            Topic(id: "moderation", label: "Moderation", isFeatured: false),
            Topic(id: "vain-talk", label: "Turning away from idle talk", isFeatured: false),
            Topic(id: "altruism", label: "Putting others first (Ithar)", isFeatured: false),
            Topic(id: "gentleness", label: "Gentleness", isFeatured: false),
            Topic(id: "cooperation", label: "Helping one another in good", isFeatured: false),
            Topic(id: "humility", label: "Humility", isFeatured: false),
            Topic(id: "wisdom", label: "Wisdom", isFeatured: false),
            Topic(id: "repel-evil-good", label: "Repelling evil with good", isFeatured: false),
            Topic(id: "human-mercy", label: "Being merciful", isFeatured: false),
            Topic(id: "tolerance", label: "Tolerance and peace", isFeatured: false),
            Topic(id: "tranquility", label: "Tranquillity (Sakinah)", isFeatured: false),
            Topic(id: "truthfulness", label: "Truthfulness", isFeatured: false),
            Topic(id: "chastity", label: "Chastity", isFeatured: false),
            Topic(id: "forgiving-others", label: "Forgiving others", isFeatured: false),
            Topic(id: "doing-good", label: "Doing good", isFeatured: false),
            Topic(id: "hospitality", label: "Honouring guests", isFeatured: false),
            Topic(id: "walking-voice", label: "Walking humbly and lowering the voice", isFeatured: false),
            Topic(id: "good-speech", label: "Speaking well", isFeatured: false),
            Topic(id: "anger", label: "Controlling anger", isFeatured: false),
            Topic(id: "racing-good", label: "Racing to do good", isFeatured: false),
            Topic(id: "keeping-promises", label: "Keeping promises", isFeatured: false),
            Topic(id: "heart", label: "The heart", isFeatured: false),
            Topic(id: "inner-self", label: "The self and its desires", isFeatured: false),
            Topic(id: "remorse", label: "Regret and remorse", isFeatured: false),
            Topic(id: "happiness", label: "Happiness", isFeatured: false),
            Topic(id: "love", label: "Love", isFeatured: false),
            Topic(id: "security", label: "Safety and security", isFeatured: false),
            Topic(id: "mental-health", label: "Peace of mind", isFeatured: false),
            Topic(id: "consistency", label: "Matching words with deeds", isFeatured: false),
            Topic(id: "ease", label: "Allah wants ease for you", isFeatured: false),
            Topic(id: "success", label: "Deeds that lead to success", isFeatured: false),
            Topic(id: "urging-action", label: "Striving and good work", isFeatured: false),
            Topic(id: "arrogance", label: "Arrogance", isFeatured: false),
            Topic(id: "envy", label: "Envy", isFeatured: false),
            Topic(id: "backbiting", label: "Backbiting and gossip", isFeatured: false),
            Topic(id: "lying", label: "Lying", isFeatured: false),
            Topic(id: "mockery", label: "Mocking others", isFeatured: false),
            Topic(id: "suspicion", label: "Suspicion", isFeatured: false),
            Topic(id: "spying", label: "Spying on others", isFeatured: false),
            Topic(id: "slander", label: "Slander", isFeatured: false),
            Topic(id: "rumours", label: "Spreading rumours", isFeatured: false),
            Topic(id: "stinginess", label: "Stinginess", isFeatured: false),
            Topic(id: "greed", label: "Greed", isFeatured: false),
            Topic(id: "extravagance", label: "Extravagance", isFeatured: false),
            Topic(id: "hatred", label: "Hatred and rancour", isFeatured: false),
            Topic(id: "selfishness", label: "Selfishness", isFeatured: false),
            Topic(id: "showing-off", label: "Showing off", isFeatured: false),
            Topic(id: "betrayal", label: "Betrayal", isFeatured: false),
            Topic(id: "heedlessness", label: "Heedlessness", isFeatured: false),
            Topic(id: "hard-heart", label: "Hardness of heart", isFeatured: false),
            Topic(id: "ingratitude", label: "Ingratitude", isFeatured: false),
            Topic(id: "speaking-without-knowledge", label: "Speaking without knowledge", isFeatured: false),
            Topic(id: "injustice", label: "Injustice (Zulm)", isFeatured: false),
            Topic(id: "corruption", label: "Spreading corruption", isFeatured: false),
            Topic(id: "sins", label: "Sins", isFeatured: false),
            Topic(id: "major-sins", label: "Major sins", isFeatured: false),
            Topic(id: "fisq", label: "Disobedience (Fisq)", isFeatured: false),
            Topic(id: "blind-following", label: "Blind following", isFeatured: false),
            Topic(id: "despair", label: "Do not despair", isFeatured: false),
            Topic(id: "fitnah", label: "Trials and tests (Fitnah)", isFeatured: false),
            Topic(id: "wealth-trial", label: "The trial of wealth and children", isFeatured: false),
            Topic(id: "hypocrisy", label: "Hypocrisy", isFeatured: false),
            Topic(id: "afflictions-of-tongue", label: "Sins of the tongue", isFeatured: false),
            Topic(id: "cowardice", label: "Cowardice", isFeatured: false),
            Topic(id: "mutual-quarrel", label: "Arguing and disputes", isFeatured: false),
            Topic(id: "lahw", label: "Distraction and play", isFeatured: false),
        ]),
        TopicGroup(id: "belief", title: "Allah and belief", note: nil, topics: [
            Topic(id: "tawheed", label: "Oneness of Allah (Tawheed)", isFeatured: false),
            Topic(id: "names-attributes", label: "Allah's names and attributes", isFeatured: false),
            Topic(id: "will-of-allah", label: "The will of Allah", isFeatured: false),
            Topic(id: "authority-of-allah", label: "All authority belongs to Allah", isFeatured: false),
            Topic(id: "allah-just", label: "Allah is never unjust", isFeatured: false),
            Topic(id: "love-of-allah", label: "Love of Allah", isFeatured: false),
            Topic(id: "forbearance", label: "Allah's forbearance with His servants", isFeatured: false),
            Topic(id: "pleasure-of-allah", label: "The pleasure of Allah", isFeatured: false),
            Topic(id: "knowledge-of-allah", label: "Allah's all-encompassing knowledge", isFeatured: false),
            Topic(id: "anger-of-allah", label: "The anger of Allah", isFeatured: false),
            Topic(id: "need-of-allah", label: "People need Allah; He needs no one", isFeatured: false),
            Topic(id: "blessings", label: "Allah's blessings on His servants", isFeatured: false),
            Topic(id: "existence-of-allah", label: "The existence of Allah", isFeatured: false),
            Topic(id: "promise-threat", label: "Promise and warning", isFeatured: false),
            Topic(id: "no-partner", label: "Allah has no child or partner", isFeatured: false),
            Topic(id: "shirk", label: "Shirk (associating partners with Allah)", isFeatured: false),
            Topic(id: "sincerity", label: "Sincerity to Allah (Ikhlas)", isFeatured: false),
            Topic(id: "iman", label: "Faith in Allah (Iman)", isFeatured: false),
            Topic(id: "fruits-of-faith", label: "Fruits of faith", isFeatured: false),
            Topic(id: "certainty", label: "Certainty (Yaqeen)", isFeatured: false),
            Topic(id: "doubt", label: "Doubt", isFeatured: false),
            Topic(id: "guidance", label: "Guidance to faith", isFeatured: false),
            Topic(id: "submission", label: "Submission to Allah", isFeatured: false),
            Topic(id: "khushu", label: "Humility in worship (Khushu')", isFeatured: false),
            Topic(id: "responding", label: "Responding to Allah's call", isFeatured: false),
            Topic(id: "divine-decree", label: "Divine decree (Qadar)", isFeatured: false),
            Topic(id: "unseen", label: "The unseen (Al-Ghayb)", isFeatured: false),
            Topic(id: "angels", label: "Angels", isFeatured: false),
            Topic(id: "angels-roles", label: "Angels and their duties", isFeatured: false),
            Topic(id: "angels-forgiveness", label: "Angels pray for the believers", isFeatured: false),
            Topic(id: "jibril", label: "Jibril, the angel of revelation", isFeatured: false),
            Topic(id: "jinn", label: "Jinn", isFeatured: false),
            Topic(id: "shaytan", label: "Shaytan", isFeatured: false),
            Topic(id: "whispers", label: "Shaytan's whispers and how to resist", isFeatured: false),
            Topic(id: "protection-shaytan", label: "Protection from Shaytan", isFeatured: false),
            Topic(id: "scriptures", label: "The revealed books", isFeatured: false),
            Topic(id: "revelation", label: "Revelation (Wahy)", isFeatured: false),
            Topic(id: "islam-truth", label: "Islam, the religion of truth", isFeatured: false),
            Topic(id: "blessing-islam", label: "The blessing of Islam", isFeatured: false),
            Topic(id: "freedom-belief", label: "No compulsion in religion", isFeatured: false),
            Topic(id: "fitrah", label: "Natural disposition (Fitrah)", isFeatured: false),
            Topic(id: "intercession", label: "Intercession (Shafa'ah)", isFeatured: false),
        ]),
        TopicGroup(id: "names", title: "Names of Allah", note: nil, topics: [
            Topic(id: "basmalah", label: "Bismillah", isFeatured: false),
            Topic(id: "al-ilah", label: "Al-Ilah (The God)", isFeatured: false),
            Topic(id: "al-ala", label: "Al-A'la (The Most High)", isFeatured: false),
            Topic(id: "allahu-alam", label: "Allah knows best", isFeatured: false),
            Topic(id: "al-awwal", label: "Al-Awwal (The First)", isFeatured: false),
            Topic(id: "al-bari", label: "Al-Bari' (The Maker)", isFeatured: false),
            Topic(id: "al-batin", label: "Al-Batin (The Hidden)", isFeatured: false),
            Topic(id: "al-barr", label: "Al-Barr (The Source of Goodness)", isFeatured: false),
            Topic(id: "al-basir", label: "Al-Basir (The All-Seeing)", isFeatured: false),
            Topic(id: "al-jami", label: "Al-Jami' (The Gatherer)", isFeatured: false),
            Topic(id: "al-jabbar", label: "Al-Jabbar (The Compeller)", isFeatured: false),
            Topic(id: "al-hasib", label: "Al-Hasib (The Reckoner)", isFeatured: false),
            Topic(id: "al-hafiz", label: "Al-Hafiz (The Preserver)", isFeatured: false),
            Topic(id: "al-haqq", label: "Al-Haqq (The Truth)", isFeatured: false),
            Topic(id: "al-hakim", label: "Al-Hakim (The All-Wise)", isFeatured: false),
            Topic(id: "al-halim", label: "Al-Halim (The Forbearing)", isFeatured: false),
            Topic(id: "al-hamid", label: "Al-Hamid (The Praiseworthy)", isFeatured: false),
            Topic(id: "al-hayy", label: "Al-Hayy (The Ever-Living)", isFeatured: false),
            Topic(id: "al-khaliq", label: "Al-Khaliq (The Creator)", isFeatured: false),
            Topic(id: "al-khabir", label: "Al-Khabir (The All-Aware)", isFeatured: false),
            Topic(id: "ar-rauf", label: "Ar-Ra'uf (The Compassionate)", isFeatured: false),
            Topic(id: "ar-rahman", label: "Ar-Rahman (The Most Gracious)", isFeatured: false),
            Topic(id: "ar-rahim", label: "Ar-Rahim (The Most Merciful)", isFeatured: false),
            Topic(id: "ar-razzaq", label: "Ar-Razzaq (The Provider)", isFeatured: false),
            Topic(id: "ar-raqib", label: "Ar-Raqib (The Watchful)", isFeatured: false),
            Topic(id: "as-salam", label: "As-Salam (The Source of Peace)", isFeatured: false),
            Topic(id: "as-sami", label: "As-Sami' (The All-Hearing)", isFeatured: false),
            Topic(id: "ash-shakur", label: "Ash-Shakur (The Appreciative)", isFeatured: false),
            Topic(id: "ash-shahid", label: "Ash-Shahid (The Witness)", isFeatured: false),
            Topic(id: "as-sadiq", label: "Allah is truthful", isFeatured: false),
            Topic(id: "as-samad", label: "As-Samad (The Eternal Refuge)", isFeatured: false),
            Topic(id: "az-zahir", label: "Az-Zahir (The Manifest)", isFeatured: false),
            Topic(id: "al-aziz", label: "Al-'Aziz (The Almighty)", isFeatured: false),
            Topic(id: "al-azim", label: "Al-'Azim (The Magnificent)", isFeatured: false),
            Topic(id: "al-afuww", label: "Al-'Afuww (The Pardoner)", isFeatured: false),
            Topic(id: "al-alim", label: "Al-'Alim (The All-Knowing)", isFeatured: false),
            Topic(id: "al-ghafur", label: "Al-Ghafur (The Forgiving)", isFeatured: false),
            Topic(id: "al-ghani", label: "Al-Ghani (The Self-Sufficient)", isFeatured: false),
            Topic(id: "al-fattah", label: "Al-Fattah (The Opener)", isFeatured: false),
            Topic(id: "al-qadir", label: "Al-Qadir (The All-Powerful)", isFeatured: false),
            Topic(id: "al-qahhar", label: "Al-Qahhar (The Subduer)", isFeatured: false),
            Topic(id: "al-quddus", label: "Al-Quddus (The Holy)", isFeatured: false),
            Topic(id: "al-qarib", label: "Al-Qarib (The Near)", isFeatured: false),
            Topic(id: "al-qawi", label: "Al-Qawi (The Strong)", isFeatured: false),
            Topic(id: "al-qayyum", label: "Al-Qayyum (The Self-Subsisting)", isFeatured: false),
            Topic(id: "al-kafi", label: "Al-Kafi (The Sufficient)", isFeatured: false),
            Topic(id: "al-kabir", label: "Al-Kabir (The Great)", isFeatured: false),
            Topic(id: "al-karim", label: "Al-Karim (The Generous)", isFeatured: false),
            Topic(id: "al-latif", label: "Al-Latif (The Subtle, The Kind)", isFeatured: false),
            Topic(id: "al-mumin", label: "Al-Mu'min (The Giver of Security)", isFeatured: false),
            Topic(id: "al-mutakabbir", label: "Al-Mutakabbir (The Supreme)", isFeatured: false),
            Topic(id: "al-mujib", label: "Al-Mujib (The Responsive)", isFeatured: false),
            Topic(id: "al-majid", label: "Al-Majid (The Glorious)", isFeatured: false),
            Topic(id: "al-muhit", label: "Al-Muhit (The All-Encompassing)", isFeatured: false),
            Topic(id: "al-muhyi", label: "Al-Muhyi (The Giver of Life)", isFeatured: false),
            Topic(id: "al-muizz", label: "He honours and humbles whom He wills", isFeatured: false),
            Topic(id: "al-mustaan", label: "Al-Musta'an (The One whose help is sought)", isFeatured: false),
            Topic(id: "al-musawwir", label: "Al-Musawwir (The Fashioner)", isFeatured: false),
            Topic(id: "al-mubdi", label: "He begins and repeats creation", isFeatured: false),
            Topic(id: "al-mughni", label: "Al-Mughni (The Enricher)", isFeatured: false),
            Topic(id: "al-muqit", label: "Al-Muqit (The Sustainer)", isFeatured: false),
            Topic(id: "al-malik", label: "Al-Malik (The King)", isFeatured: false),
            Topic(id: "al-muntaqim", label: "Al-Muntaqim (The Avenger)", isFeatured: false),
            Topic(id: "al-muhaymin", label: "Al-Muhaymin (The Guardian)", isFeatured: false),
            Topic(id: "al-mawla", label: "Al-Mawla (The Protector)", isFeatured: false),
            Topic(id: "an-nasir", label: "An-Nasir (The Helper)", isFeatured: false),
            Topic(id: "an-nur", label: "An-Nur (The Light)", isFeatured: false),
            Topic(id: "al-hadi", label: "Al-Hadi (The Guide)", isFeatured: false),
            Topic(id: "al-warith", label: "Al-Warith (The Inheritor)", isFeatured: false),
            Topic(id: "al-wasi", label: "Al-Wasi' (The All-Encompassing)", isFeatured: false),
            Topic(id: "al-wali", label: "Al-Wali (The Protecting Friend)", isFeatured: false),
            Topic(id: "al-wadud", label: "Al-Wadud (The Loving)", isFeatured: false),
            Topic(id: "al-wakil", label: "Al-Wakil (The Trustee)", isFeatured: false),
            Topic(id: "al-wahhab", label: "Al-Wahhab (The Bestower)", isFeatured: false),
            Topic(id: "ahkam-al-hakimin", label: "The Most Just of Judges", isFeatured: false),
            Topic(id: "sari-al-hisab", label: "Swift in reckoning", isFeatured: false),
            Topic(id: "ahl-at-taqwa", label: "Worthy of being feared", isFeatured: false),
            Topic(id: "khayr-al-makirin", label: "The best of planners", isFeatured: false),
            Topic(id: "khayr-al-munzilin", label: "The best to send down", isFeatured: false),
            Topic(id: "dhul-fadl", label: "The Possessor of great bounty", isFeatured: false),
            Topic(id: "dhul-jalal", label: "The Possessor of majesty and honour", isFeatured: false),
            Topic(id: "rabb-al-arsh", label: "Lord of the Throne", isFeatured: false),
            Topic(id: "dhul-maarij", label: "Lord of the ascending stairways", isFeatured: false),
            Topic(id: "rabb-al-alamin", label: "Lord of the worlds", isFeatured: false),
            Topic(id: "rabb-as-samawat", label: "Lord of the heavens and the earth", isFeatured: false),
            Topic(id: "rabb-al-mashriq", label: "Lord of the East and the West", isFeatured: false),
            Topic(id: "rabb-al-falaq", label: "Lord of the dawn", isFeatured: false),
            Topic(id: "lord-of-the-house", label: "Lord of this House", isFeatured: false),
            Topic(id: "rabb-musa-harun", label: "Lord of Musa and Harun", isFeatured: false),
            Topic(id: "rafi-ad-darajat", label: "Exalted in degrees", isFeatured: false),
            Topic(id: "severe-punishment", label: "Severe in punishment", isFeatured: false),
            Topic(id: "alim-al-ghayb", label: "Knower of the unseen and the seen", isFeatured: false),
            Topic(id: "falaq-al-habb", label: "He splits the grain and the date-stone", isFeatured: false),
            Topic(id: "fa-al-lima-yurid", label: "He does whatever He wills", isFeatured: false),
            Topic(id: "malik-yawm-ad-din", label: "Master of the Day of Judgement", isFeatured: false),
            Topic(id: "rabb-ash-shira", label: "Lord of Sirius", isFeatured: false),
            Topic(id: "harm-permission", label: "Nothing harms except by Allah's permission", isFeatured: false),
        ]),
        TopicGroup(id: "prophet", title: "Prophet Muhammad ﷺ", note: nil, topics: [
            Topic(id: "etiquette-prophet", label: "Manners with the Messenger ﷺ", isFeatured: false),
            Topic(id: "ahl-al-bayt", label: "The Prophet's household", isFeatured: false),
            Topic(id: "isra-miraj", label: "Al-Isra' and al-Mi'raj", isFeatured: false),
            Topic(id: "mission", label: "The mission of the Messenger ﷺ", isFeatured: false),
            Topic(id: "following-prophet", label: "Following the Prophet ﷺ", isFeatured: false),
            Topic(id: "consoling-prophet", label: "Allah consoles His Prophet ﷺ", isFeatured: false),
            Topic(id: "not-a-poet", label: "The Prophet ﷺ is not a poet", isFeatured: false),
            Topic(id: "humble-prophet", label: "The Prophet's humility ﷺ", isFeatured: false),
            Topic(id: "witness-nations", label: "The Prophet ﷺ and his ummah as witnesses", isFeatured: false),
            Topic(id: "truthful-prophet", label: "The Prophet ﷺ never lies", isFeatured: false),
            Topic(id: "in-torah-injil", label: "The Prophet ﷺ in the Torah and Injil", isFeatured: false),
            Topic(id: "protection-prophet", label: "Allah protects His Prophet ﷺ", isFeatured: false),
            Topic(id: "status-prophet", label: "The status of the Prophet ﷺ", isFeatured: false),
            Topic(id: "gentle-correction", label: "Allah's gentle correction of the Prophet ﷺ", isFeatured: false),
            Topic(id: "ummah-purified", label: "The ummah of Muhammad ﷺ", isFeatured: false),
            Topic(id: "hijrah", label: "Hijrah (migration)", isFeatured: false),
            Topic(id: "muhajirun-ansar", label: "The Muhajirun and the Ansar", isFeatured: false),
            Topic(id: "badr", label: "The Battle of Badr", isFeatured: false),
            Topic(id: "uhud", label: "The Battle of Uhud", isFeatured: false),
            Topic(id: "khandaq", label: "The Battle of the Trench", isFeatured: false),
            Topic(id: "hudaybiyyah", label: "The Treaty of Hudaybiyyah", isFeatured: false),
            Topic(id: "conquest-makkah", label: "The Conquest of Makkah", isFeatured: false),
            Topic(id: "hunayn", label: "The Battle of Hunayn", isFeatured: false),
            Topic(id: "tabuk", label: "The Expedition of Tabuk", isFeatured: false),
            Topic(id: "abu-lahab", label: "Abu Lahab and his wife", isFeatured: false),
        ]),
        TopicGroup(id: "prophet-stories", title: "Prophets and their stories", note: nil, topics: [
            Topic(id: "prophets-human", label: "The prophets were human", isFeatured: false),
            Topic(id: "prophets-chosen", label: "Allah chose the prophets", isFeatured: false),
            Topic(id: "covenant-prophets", label: "The covenant taken from the prophets", isFeatured: false),
            Topic(id: "every-nation-warner", label: "Every nation had a warner", isFeatured: false),
            Topic(id: "prophets-trust", label: "The trustworthiness of the prophets", isFeatured: false),
            Topic(id: "prophets-languages", label: "Each prophet spoke his people's language", isFeatured: false),
            Topic(id: "reward-from-allah", label: "The prophets sought reward from Allah only", isFeatured: false),
            Topic(id: "adam", label: "Prophet Adam", isFeatured: false),
            Topic(id: "abel-cain", label: "The two sons of Adam", isFeatured: false),
            Topic(id: "nuh", label: "Prophet Nuh", isFeatured: false),
            Topic(id: "flood", label: "The flood", isFeatured: false),
            Topic(id: "ibrahim", label: "Prophet Ibrahim", isFeatured: false),
            Topic(id: "ibrahim-not-jew-christian", label: "Ibrahim, a man of pure faith", isFeatured: false),
            Topic(id: "lut", label: "Prophet Lut", isFeatured: false),
            Topic(id: "overturned-cities", label: "The overturned cities", isFeatured: false),
            Topic(id: "yaqub", label: "Prophet Ya'qub", isFeatured: false),
            Topic(id: "musa", label: "Prophet Musa", isFeatured: false),
            Topic(id: "musa-two-women", label: "Musa and the two women of Madyan", isFeatured: false),
            Topic(id: "musa-mother", label: "The mother of Musa", isFeatured: false),
            Topic(id: "harun", label: "Prophet Harun", isFeatured: false),
            Topic(id: "ark", label: "The Ark (at-Tabut)", isFeatured: false),
            Topic(id: "khidr", label: "Musa and al-Khidr", isFeatured: false),
            Topic(id: "pharaoh", label: "Fir'awn", isFeatured: false),
            Topic(id: "pharaoh-wife", label: "The wife of Fir'awn", isFeatured: false),
            Topic(id: "qarun", label: "Qarun", isFeatured: false),
            Topic(id: "imran-family", label: "The family of 'Imran", isFeatured: false),
            Topic(id: "imran-wife", label: "The wife of 'Imran", isFeatured: false),
            Topic(id: "maryam", label: "Maryam", isFeatured: false),
            Topic(id: "isa", label: "'Isa and the disciples", isFeatured: false),
            Topic(id: "luqman", label: "Luqman the wise", isFeatured: false),
            Topic(id: "dhul-qarnayn", label: "Dhul-Qarnayn", isFeatured: false),
            Topic(id: "yajuj-majuj", label: "Ya'juj and Ma'juj", isFeatured: false),
            Topic(id: "cave", label: "The people of the cave", isFeatured: false),
            Topic(id: "sheba", label: "Saba' and its queen", isFeatured: false),
            Topic(id: "sarah", label: "Sarah", isFeatured: false),
            Topic(id: "wives-nuh-lut", label: "The wives of Nuh and Lut", isFeatured: false),
            Topic(id: "ad", label: "The people of 'Ad", isFeatured: false),
            Topic(id: "thamud", label: "The people of Thamud", isFeatured: false),
            Topic(id: "madyan", label: "The people of Madyan", isFeatured: false),
            Topic(id: "ukhdud", label: "The people of the trench", isFeatured: false),
            Topic(id: "rass", label: "The people of ar-Rass", isFeatured: false),
            Topic(id: "elephant", label: "The people of the elephant", isFeatured: false),
            Topic(id: "town", label: "The people of the town", isFeatured: false),
            Topic(id: "tubba", label: "The people of Tubba'", isFeatured: false),
            Topic(id: "fled-death", label: "Those who fled death", isFeatured: false),
            Topic(id: "romans", label: "The Romans' victory", isFeatured: false),
            Topic(id: "end-of-nations", label: "Every nation has its term", isFeatured: false),
        ]),
        TopicGroup(id: "death-akhirah", title: "Death and the Akhirah", note: nil, topics: [
            Topic(id: "death", label: "Death", isFeatured: false),
            Topic(id: "day-of-judgement", label: "The Day of Judgement", isFeatured: false),
            Topic(id: "signs-of-hour", label: "Signs of the Hour", isFeatured: false),
            Topic(id: "names-of-the-day", label: "Names of the Last Day", isFeatured: false),
            Topic(id: "terrors-of-the-day", label: "Terrors of the Day of Judgement", isFeatured: false),
            Topic(id: "resurrection", label: "The resurrection", isFeatured: false),
            Topic(id: "gathering", label: "The Day of Gathering", isFeatured: false),
            Topic(id: "no-lineage", label: "No family ties on that Day", isFeatured: false),
            Topic(id: "body-witness", label: "The body will testify", isFeatured: false),
            Topic(id: "scale-records", label: "The scale and the records", isFeatured: false),
            Topic(id: "people-on-the-day", label: "People on the Day of Judgement", isFeatured: false),
            Topic(id: "proofs-hereafter", label: "Proofs of the Hereafter", isFeatured: false),
            Topic(id: "hereafter-better", label: "The Hereafter is better than this world", isFeatured: false),
            Topic(id: "own-burden", label: "Each soul bears its own burden", isFeatured: false),
            Topic(id: "reward-good", label: "The reward of good deeds", isFeatured: false),
            Topic(id: "recompense-evil", label: "The recompense of evil deeds", isFeatured: false),
            Topic(id: "eternity", label: "Eternity", isFeatured: false),
            Topic(id: "jannah-names", label: "Names of Jannah", isFeatured: false),
            Topic(id: "jannah-people", label: "The people of Jannah", isFeatured: false),
            Topic(id: "jannah-description", label: "Descriptions of Jannah", isFeatured: false),
            Topic(id: "al-husna", label: "The best reward (al-Husna)", isFeatured: false),
            Topic(id: "hellfire", label: "Hellfire, a warning", isFeatured: false),
            Topic(id: "hell-names", label: "Names of Hellfire", isFeatured: false),
            Topic(id: "hell-eternity", label: "Staying forever in the Fire", isFeatured: false),
            Topic(id: "zaqqum", label: "The tree of Zaqqum", isFeatured: false),
            Topic(id: "punishment", label: "Punishment (Adhab)", isFeatured: false),
            Topic(id: "caution-hereafter", label: "Being mindful of the Hereafter", isFeatured: false),
            Topic(id: "evildoers-end", label: "The end of the wrongdoers", isFeatured: false),
        ]),
        TopicGroup(id: "worship-quran", title: "Worship and the Qur'an", note: nil, topics: [
            Topic(id: "night-prayer", label: "Night prayer (Qiyam al-Layl)", isFeatured: false),
            Topic(id: "recitation-prayer", label: "Recitation in prayer", isFeatured: false),
            Topic(id: "ruku-sujud", label: "Bowing and prostration", isFeatured: false),
            Topic(id: "sujud-tilawah", label: "Prostrations of recitation", isFeatured: false),
            Topic(id: "those-who-pray", label: "The virtue of those who pray", isFeatured: false),
            Topic(id: "travel-prayer", label: "Prayer while travelling", isFeatured: false),
            Topic(id: "purity", label: "Purity (Taharah)", isFeatured: false),
            Topic(id: "qibla", label: "The Qibla", isFeatured: false),
            Topic(id: "masjid", label: "The masjid", isFeatured: false),
            Topic(id: "masjid-al-haram", label: "Al-Masjid al-Haram", isFeatured: false),
            Topic(id: "kaaba", label: "The Ka'bah", isFeatured: false),
            Topic(id: "makkah", label: "Makkah", isFeatured: false),
            Topic(id: "arafat", label: "Departing from 'Arafat", isFeatured: false),
            Topic(id: "umrah", label: "'Umrah", isFeatured: false),
            Topic(id: "sacred-months", label: "The sacred months", isFeatured: false),
            Topic(id: "hajj-months", label: "The months of Hajj", isFeatured: false),
            Topic(id: "zakat", label: "Zakat", isFeatured: false),
            Topic(id: "sadaqah", label: "Sadaqah (charity)", isFeatured: false),
            Topic(id: "spending", label: "Spending for Allah's sake", isFeatured: false),
            Topic(id: "no-reminders-charity", label: "Charity without reminders or harm", isFeatured: false),
            Topic(id: "vows", label: "Vows", isFeatured: false),
            Topic(id: "worship", label: "Worship ('Ibadah)", isFeatured: false),
            Topic(id: "dhikr", label: "Remembrance of Allah (Dhikr)", isFeatured: false),
            Topic(id: "istighfar", label: "Seeking forgiveness (Istighfar)", isFeatured: false),
            Topic(id: "quran-greatness", label: "The greatness of the Qur'an", isFeatured: false),
            Topic(id: "recitation", label: "Reciting the Qur'an", isFeatured: false),
            Topic(id: "istiadha", label: "Seeking refuge before reciting", isFeatured: false),
            Topic(id: "listening", label: "Listening to the Qur'an", isFeatured: false),
            Topic(id: "parables", label: "Parables in the Qur'an", isFeatured: false),
            Topic(id: "muhkam-mutashabih", label: "Clear and ambiguous ayahs", isFeatured: false),
            Topic(id: "abandoning-quran", label: "Abandoning the Qur'an", isFeatured: false),
            Topic(id: "judging-by-revelation", label: "Judging by what Allah revealed", isFeatured: false),
            Topic(id: "distortion", label: "Distorting the word of Allah", isFeatured: false),
            Topic(id: "oath", label: "Oaths in the Qur'an", isFeatured: false),
        ]),
    ]

    public static let all: [Topic] = groups.flatMap(\.topics)

    public static func topic(_ id: String) -> Topic? { all.first { $0.id == id } }

    /// Groups with only the topics that have at least one curated set
    /// (features without content are hidden). Empty groups are dropped.
    public static func available(setCounts: [String: Int]) -> [TopicGroup] {
        groups.compactMap { $0.keeping { (setCounts[$0.id] ?? 0) > 0 } }
    }
}
