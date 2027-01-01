import SwiftData
import XCTest
@testable import NasuhaCore

/// Reads Fixtures/content-fixture.sqlite (placeholder strings only).
final class AyahDetailTests: XCTestCase {
    var store: ContentStore!
    var loader: AyahDetailLoader!

    override func setUpWithError() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "content-fixture", withExtension: "sqlite", subdirectory: "Fixtures"))
        store = try ContentStore(path: url.path)
        loader = AyahDetailLoader(store: store, isOffered: { _ in true })
    }

    func testLoadsAyahWithChosenTranslationsInOrder() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn", "fixture_en"]))
        XCTAssertEqual(detail.ayahSet.ayah, AyahKey(surah: 2, ayah: 3))
        XCTAssertEqual(detail.translations.map(\.source.key), ["fixture_bn", "fixture_en"])
        XCTAssertEqual(detail.translations.map(\.translation.text), ["FIXTURE bn 2:3", "FIXTURE en 2:3"])
        XCTAssertEqual(detail.reference, "Fixture-Two 2:3")
        XCTAssertEqual(detail.place, .madinah)
        XCTAssertFalse(detail.contentVersion.isEmpty)
    }

    func testUnknownTranslationFallsBackToEnglish() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["english_saheeh"]))
        XCTAssertEqual(detail.translations.map(\.source.key), ["fixture_en"])
        XCTAssertEqual(try loader.resolveSources(preferred: []).map(\.key), ["fixture_en"])
    }

    func testContextKeepsTodayInTheMiddle() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_en"]))
        XCTAssertEqual(detail.near.map(\.key.description), ["2:1", "2:2", "2:3", "2:4", "2:5"])
        XCTAssertEqual(detail.near.map(\.role), [.before, .before, .today, .after, .after])
        XCTAssertEqual(detail.near[0].translations.map(\.text), ["FIXTURE en 2:1"])
        // The surah has five ayahs, so there is nothing more to show.
        XCTAssertFalse(detail.hasMoreContext)
    }

    func testShowMoreStaysInsideTheSurah() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-1-2", preferredTranslations: ["fixture_en"]))
        XCTAssertEqual(detail.near.map(\.key.description), ["1:1", "1:2", "1:3"])
        XCTAssertEqual(detail.more.map(\.key.description), ["1:1", "1:2", "1:3"])
        XCTAssertEqual(detail.more.filter { $0.role == .today }.count, 1)
    }

    func testStoryInAReadingLanguage() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_en"]))
        XCTAssertEqual(detail.stories.flatMap(\.steps).map(\.text), ["FIXTURE STEP 1", "FIXTURE STEP 2"])
        XCTAssertEqual(detail.oneLine, "FIXTURE ONE LINE")
        XCTAssertFalse(detail.tafsir.isEmpty)
    }

    func testOneLineHiddenWhenNotInAReadingLanguage() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn"]))
        XCTAssertNil(detail.oneLine, "an English summary is not shown as if it were Bangla")
        XCTAssertEqual(detail.stories.flatMap(\.steps).map(\.text), ["FIXTURE STEP BN"])
    }

    func testStoryFollowsTheChosenTranslations() throws {
        let both = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_en", "fixture_bn"]))
        XCTAssertEqual(both.stories.map(\.language), ["bn", "en"], "one story for each chosen language, the added one first")
        XCTAssertEqual(both.stories.first?.steps.map(\.text), ["FIXTURE STEP BN"])
        XCTAssertFalse(both.storyLacksALanguage)
        let bangla = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn"]))
        XCTAssertEqual(bangla.stories.map(\.language), ["bn"])
    }

    func testStoryMissingAChosenLanguageKeepsTheOnesItHas() {
        let english = [StoryStep(text: "FIXTURE 1", language: "en"), StoryStep(text: "FIXTURE 2", language: "en")]
        XCTAssertEqual(AyahDetailLoader.stories(from: english, languages: ["bn", "en"]),
                       [StoryText(language: "en", steps: english)])
        XCTAssertEqual(AyahDetailLoader.stories(from: english, languages: ["bn"]),
                       [StoryText(language: "en", steps: english)], "never left out, shown as the source has it")
        XCTAssertEqual(AyahDetailLoader.stories(from: [], languages: ["bn"]), [])
    }

    func testSetWithoutStoryShowsNothing() throws {
        let detail = try XCTUnwrap(loader.load(setID: "fixture-1-2", preferredTranslations: ["fixture_en"]))
        XCTAssertTrue(detail.stories.isEmpty)
        XCTAssertNil(detail.oneLine)
        XCTAssertNil(detail.ayahSet.when)
    }

    func testStorySetsAreFoundByAyah() throws {
        XCTAssertEqual(try store.storySets(surah: 2, ayahs: 1...5),
                       [StoryPointer(setID: "fixture-2-3", key: AyahKey(surah: 2, ayah: 3))])
        XCTAssertEqual(try store.storySets(surah: 2, ayahs: 4...5), [])
        XCTAssertEqual(try store.storySets(surah: 1, ayahs: 1...3), [])
    }

    func testNearbyStoriesLeaveOutTheAyahItself() throws {
        let withStory = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_en"]))
        XCTAssertEqual(withStory.nearbyStories, [])
        let without = try XCTUnwrap(loader.load(setID: "fixture-1-2", preferredTranslations: ["fixture_en"]))
        XCTAssertEqual(without.nearbyStories, [])
    }

    func testMissingSetIsNil() throws {
        XCTAssertNil(try loader.load(setID: "nope", preferredTranslations: []))
    }

    func testSourceRefDisplay() throws {
        let set = try XCTUnwrap(store.ayahSet(id: "fixture-2-3"))
        XCTAssertEqual(set.story?.refs.first?.display, "Sahih al-Bukhari 0000 (sahih)")
        XCTAssertEqual(set.story?.refs.first?.isNumbered, true)
        XCTAssertEqual(set.when?.refs.first?.display, "Tafsir Ibn Kathir, 2:3")
        XCTAssertEqual(set.when?.refs.first?.isNumbered, false)
    }

    func testAgeText() throws {
        let when = try XCTUnwrap(store.ayahSet(id: "fixture-2-3")?.when)
        XCTAssertEqual(when.ageText, "53\u{2013}54")
        let single = RevelationInfo(place: nil, order: nil, periodText: nil, ageMin: 40, ageMax: 40,
                                    approx: true, scholarsDiffer: false, refs: [])
        XCTAssertEqual(single.ageText, "40")
        let none = RevelationInfo(place: nil, order: nil, periodText: nil, ageMin: nil, ageMax: nil,
                                  approx: true, scholarsDiffer: false, refs: [])
        XCTAssertNil(none.ageText)
    }
}

final class TopicReadingTests: XCTestCase {
    let ids = ["a", "b", "c"]

    func testCurrentIsFirstUnread() {
        XCTAssertEqual(TopicReading.current(in: ids, read: []), "a")
        XCTAssertEqual(TopicReading.current(in: ids, read: ["a"]), "b")
        XCTAssertEqual(TopicReading.current(in: ids, read: ["a", "b", "c"]), "a", "all read: back to the first")
        XCTAssertNil(TopicReading.current(in: [], read: []))
    }

    func testNextSkipsReadAndStopsAtTheEnd() {
        XCTAssertEqual(TopicReading.next(after: "a", in: ids, read: ["a"]), "b")
        XCTAssertEqual(TopicReading.next(after: "a", in: ids, read: ["a", "b"]), "c")
        XCTAssertNil(TopicReading.next(after: "c", in: ids, read: ["c"]))
        XCTAssertNil(TopicReading.next(after: "x", in: ids, read: []))
    }

    func testHomeShowsTodaysAyahForItsTopic() {
        var state = ReminderState()
        state.currentSetID = "b"
        state.currentTopicID = "hope"
        XCTAssertEqual(TopicReading.homeSet(topic: "hope", state: state, setIDs: ids, read: []), "b")
        XCTAssertEqual(TopicReading.homeSet(topic: "mercy", state: state, setIDs: ids, read: ["a"]), "b")
        XCTAssertEqual(TopicReading.homeSet(topic: "mercy", state: state, setIDs: ["x", "y"], read: []), "x")
        // Today's ayah is no longer in the topic: fall back to the topic's own order.
        XCTAssertEqual(TopicReading.homeSet(topic: "hope", state: state, setIDs: ["x", "y"], read: ["x"]), "y")
    }
}

final class ClockTimeTests: XCTestCase {
    func testTwentyFourHourRoundTrip() {
        for hour in 0..<24 {
            let time = ClockTime(hour24: hour, minute: 15)
            XCTAssertEqual(time.hour24, hour)
            XCTAssertTrue((1...12).contains(time.hour))
        }
    }

    func testMidnightAndNoon() {
        XCTAssertEqual(ClockTime(hour24: 0, minute: 0), ClockTime(hour: 12, minute: 0, isPM: false))
        XCTAssertEqual(ClockTime(hour24: 12, minute: 0), ClockTime(hour: 12, minute: 0, isPM: true))
        XCTAssertEqual(ClockTime(hour: 12, minute: 0, isPM: false).hour24, 0)
        XCTAssertEqual(ClockTime(hour: 12, minute: 0, isPM: true).hour24, 12)
        XCTAssertEqual(ClockTime(hour: 7, minute: 30, isPM: true).hour24, 19)
    }

    func testDialHasTwelveHoursAtThirtyDegreeSteps() {
        XCTAssertEqual(Set(ClockTime.dialHours), Set(1...12))
        XCTAssertEqual(ClockTime.angle(forHour: 12), -90, "12 is at the top")
        XCTAssertEqual(ClockTime.angle(forHour: 3), 0, "3 is on the right")
        XCTAssertEqual(ClockTime.angle(forHour: 6), 90)
        XCTAssertEqual(ClockTime.angle(forHour: 9), 180)
    }

    func testMinuteChoices() {
        XCTAssertEqual(ClockTime.minuteChoices, [0, 15, 30, 45])
    }
}

final class LanguageOfferTests: XCTestCase {
    private let dhaka = TimeZone(identifier: "Asia/Dhaka")!
    private let elsewhere = ["Europe/London", "Asia/Kolkata", "Asia/Riyadh", "America/New_York", "Asia/Thimphu"]
        .map { TimeZone(identifier: $0)! }

    func testEnglishAndArabicAreShownEverywhere() {
        for zone in elsewhere + [dhaka] {
            XCTAssertTrue(LanguageOffer.isOffered("en", timeZone: zone))
            XCTAssertTrue(LanguageOffer.isOffered("ar", timeZone: zone))
        }
    }

    func testBanglaIsShownOnlyInBangladesh() {
        XCTAssertTrue(LanguageOffer.isOffered("bn", timeZone: dhaka))
        for zone in elsewhere { XCTAssertFalse(LanguageOffer.isOffered("bn", timeZone: zone), zone.identifier) }
    }

    func testSourcesFollowTheSameRule() {
        let en = TranslationSource(key: "e", language: "en", title: "E", version: "1", lastUpdate: nil)
        let bn = TranslationSource(key: "b", language: "bn", title: "B", version: "1", lastUpdate: nil)
        XCTAssertEqual(LanguageOffer.offered([bn, en], timeZone: dhaka).map(\.key), ["b", "e"])
        for zone in elsewhere { XCTAssertEqual(LanguageOffer.offered([bn, en], timeZone: zone).map(\.key), ["e"]) }
    }

    func testInterfaceLanguages() {
        let london = elsewhere[0]
        XCTAssertEqual(LanguageOffer.interfaceLanguages(["bn-BD", "en-GB"], timeZone: dhaka), ["bn-BD", "en-GB"])
        XCTAssertEqual(LanguageOffer.interfaceLanguages(["bn-BD", "en-GB"], timeZone: london), ["en-GB"])
        XCTAssertEqual(LanguageOffer.interfaceLanguages(["bn"], timeZone: london), ["en"], "never empty")
        XCTAssertEqual(LanguageOffer.interfaceLanguages(["fr-FR", "ur"], timeZone: london), ["fr-FR", "ur"],
                       "languages the app does not have are left to iOS")
    }

    func testAyahPageHidesALanguageThatIsNotShownHere() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "content-fixture", withExtension: "sqlite", subdirectory: "Fixtures"))
        let store = try ContentStore(path: url.path)
        let abroad = AyahDetailLoader(store: store) { $0 != "bn" }
        let home = AyahDetailLoader(store: store) { _ in true }
        XCTAssertEqual(try home.resolveSources(preferred: ["fixture_bn"]).map(\.language), ["bn"])
        XCTAssertEqual(try abroad.resolveSources(preferred: ["fixture_bn"]).map(\.language), ["en"])

        let detail = try XCTUnwrap(abroad.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn"],
                                               extraTafsirLanguages: ["bn"]))
        let shown = detail.translations.map(\.source.language) + detail.stories.map(\.language)
            + detail.tafsir.map(\.language) + detail.otherTafsir.map(\.language)
        XCTAssertFalse(shown.isEmpty)
        XCTAssertFalse(shown.contains("bn"))
    }
}

final class ExtraTafsirTests: XCTestCase {
    func testExplanationInAnExtraLanguage() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "content-fixture", withExtension: "sqlite", subdirectory: "Fixtures"))
        let store = try ContentStore(path: url.path)
        let loader = AyahDetailLoader(store: store, isOffered: { _ in true })
        XCTAssertEqual(try store.tafsirLanguages(), ["en"])
        let without = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn"]))
        XCTAssertTrue(without.tafsir.isEmpty, "the fixture has no Bangla explanation")
        let with = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn"],
                                             extraTafsirLanguages: ["en"]))
        XCTAssertFalse(with.tafsir.isEmpty)
        XCTAssertEqual(Set(with.tafsir.map(\.language)), ["en"])
        XCTAssertTrue(with.otherTafsir.isEmpty, "an explanation already shown is not offered again")
    }

    func testExplanationInAnotherLanguageIsOffered() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "content-fixture", withExtension: "sqlite", subdirectory: "Fixtures"))
        let loader = AyahDetailLoader(store: try ContentStore(path: url.path), isOffered: { _ in true })
        let detail = try XCTUnwrap(loader.load(setID: "fixture-2-3", preferredTranslations: ["fixture_bn"]))
        XCTAssertTrue(detail.tafsir.isEmpty)
        XCTAssertEqual(Set(detail.otherTafsir.map(\.language)), ["en"],
                       "a reader with no explanation in their language can open the one that exists")
    }

    func testArabicExplanationIsOffByDefault() {
        let settings = UserSettings()
        XCTAssertEqual(settings.extraTafsirLanguages, [])
        settings.showArabicTafsir = true
        XCTAssertEqual(settings.extraTafsirLanguages, ["ar"])
    }
}
