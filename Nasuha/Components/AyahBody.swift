import NasuhaCore
import SwiftUI

/// Everything shown for one ayah, in reading order: the ayah and its translation, the recitation,
/// where and when it was revealed, the explanation, the story of its revelation, a way into the
/// surah, and the sources. Used on Home and on the Ayah screen. Every text comes from the content
/// database unchanged. Only the English of Tafsir Ibn Kathir was translated by AI, and it says so.
struct AyahBody: View {
    @Environment(RecitationPlayer.self) private var player
    @Environment(\.openURL) private var openURL

    let detail: AyahDetail
    /// The small label above the Arabic, such as "Today's ayah · Mercy".
    var badge: String?
    /// Opens the Qur'an reader.
    let onRead: (ReaderTarget) -> Void
    /// Opens another curated set, used for the stories of nearby ayahs.
    let onOpenSet: (String) -> Void
    /// The scroll view the body sits in, for the "On this page" menu. No menu without it.
    var scroller: ScrollViewProxy?

    @State private var repeatsThree = false
    @State private var openNotes: Set<String> = []
    /// Languages whose explanation the reader opened after finding none in their own.
    @State private var openOtherLanguages: Set<String> = []
    @State private var showsKathir = false
    @State private var showsKathirArabic = false

    var body: some View {
        VStack(alignment: .leading, spacing: 28 - AyahSection.topGap) {
            ayah
            if scroller != nil {
                pageMenu
            }
            if hasRecitation, let reciter = player.reciter {
                recitation(reciter)
                    .jumpTarget(AyahSection.listen.anchor)
            }
            revelation
                .jumpTarget(AyahSection.revelation.anchor)
            explanation
                .jumpTarget(AyahSection.explanation.anchor)
            story
                .jumpTarget(AyahSection.story.anchor)
            readInSurah
                .jumpTarget(AyahSection.surah.anchor)
            references
                .jumpTarget(AyahSection.sources.anchor)
            closing
                .padding(.top, AyahSection.topGap)
        }
    }

    private var hasRecitation: Bool { player.isAvailable && player.reciter != nil }

    // MARK: On this page

    /// The parts that follow the ayah on this page, in order.
    private var sections: [AyahSection] {
        AyahSection.allCases.filter { section in
            switch section {
            case .listen: hasRecitation
            case .revelation: !revelationTiles.isEmpty
            default: true
            }
        }
    }

    /// Shows what follows the ayah, so it is clear the page goes on, and jumps to a part.
    private var pageMenu: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("On this page")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.muted)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(sections) { section in
                        Button { jump(to: section) } label: {
                            Label(section.title, systemImage: section.icon)
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12)
                                .frame(minHeight: 40)
                                .foregroundStyle(Palette.ink)
                                .background(Palette.fill, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.horizontal, -20)
        }
        .jumpTarget(AyahSection.menuAnchor)
    }

    private func jump(to section: AyahSection) {
        withAnimation(.snappy) { scroller?.scrollTo(section.anchor, anchor: .top) }
    }

    // MARK: 1. The ayah and its translation

    /// The ayah in its own card, so it stands apart from the header above and the sections below.
    private var ayah: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Badge and reference on one line when both fit unbroken, else the reference goes below.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    labels.fixedSize()
                    Spacer(minLength: 8)
                    reference.fixedSize()
                }
                VStack(alignment: .leading, spacing: 8) {
                    labels
                    reference
                }
            }
            ArabicText(detail.arabic, size: 32, style: .largeTitle)
                .padding(.top, 6)
            ForEach(Array(detail.translations.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Divider().overlay(Palette.line)
                }
                TranslationText(item, size: index == 0 ? 20 : 18, style: index == 0 ? .title3 : .body,
                                color: index == 0 ? Palette.ink : Palette.ink2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Palette.line, lineWidth: 1))
    }

    /// "Today's ayah · topic" and, for sample content, a note saying so.
    @ViewBuilder private var labels: some View {
        HStack(spacing: 8) {
            if let badge {
                Text(verbatim: badge)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .foregroundStyle(Palette.dawnInk)
                    .background(Palette.dawnTint, in: Capsule())
            }
            if detail.ayahSet.isSample {
                Text("Sample content")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .foregroundStyle(Palette.muted)
                    .background(Palette.fill, in: Capsule())
            }
        }
    }

    /// The surah and ayah number.
    private var reference: some View {
        Label {
            Text(verbatim: detail.reference)
        } icon: {
            Image(systemName: "book.closed")
                .accessibilityHidden(true)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Palette.fill, in: Capsule())
    }

    // MARK: 2. Listen

    private func recitation(_ reciter: Reciter) -> some View {
        let plan = PlaybackPlan(keys: [detail.ayahSet.ayah], repeatCount: repeatsThree ? PlaybackPlan.repeatChoice : 1)
        return HStack(spacing: 12) {
            PlayButton(plan: plan, label: String(localized: "Play recitation"), diameter: 46, filled: true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Listen")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Text(player.status == .failed
                     ? String(localized: "Couldn't load the recitation. Check your connection.")
                     : reciter.name)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
            Spacer(minLength: 0)
            Button {
                repeatsThree.toggle()
            } label: {
                Text("Repeat 3×")
                    .font(.footnote.weight(repeatsThree ? .semibold : .medium))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .foregroundStyle(repeatsThree ? Palette.tintInk : Palette.ink)
                    .background(repeatsThree ? Palette.tint : Palette.fill, in: Capsule())
                    .overlay(Capsule().stroke(repeatsThree ? Palette.accent : Palette.line, lineWidth: 1))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(repeatsThree ? .isSelected : [])
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .padding(.vertical, 6)
        .background(Palette.surface, in: Capsule())
        .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
    }

    // MARK: 3. Where and in what order it was revealed

    @ViewBuilder
    private var revelation: some View {
        let tiles = revelationTiles
        if !tiles.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                // The tiles show the place and the surah's place in the order of revelation,
                // so the title says that rather than promising a date.
                sectionTitle(tiles.contains { $0.id == "order" } ? LocalizedStringKey("Place and order of revelation")
                                                                 : LocalizedStringKey("Where it was revealed"),
                             icon: AyahSection.revelation.icon)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(tiles) { tile in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: tile.label)
                                .font(.caption)
                                .foregroundStyle(tile.highlighted ? Palette.tintInk : Palette.muted)
                            Text(verbatim: tile.value)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(Palette.ink)
                            if let note = tile.note {
                                Text(verbatim: note)
                                    .font(.caption)
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(tile.highlighted ? Palette.tint : Palette.fill,
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
                if detail.ayahSet.when?.scholarsDiffer == true {
                    Text("Scholars differ on the exact time, so it is shown as a range.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.ink2)
                }
                if let refs = detail.ayahSet.when?.refs, !refs.isEmpty {
                    Text("Source: \(refs.map(\.display).joined(separator: " · "))")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                }
            }
        }
    }

    private struct Tile: Identifiable {
        let id: String
        let label: String
        let value: String
        var note: String?
        var highlighted = false
    }

    /// The set's own revelation details, falling back to its surah's place and order.
    private var revelationTiles: [Tile] {
        let when = detail.ayahSet.when
        var tiles: [Tile] = []
        if let place = when?.place ?? detail.surah?.place {
            tiles.append(Tile(id: "place", label: String(localized: "Place"), value: RevelationText.place(place)))
        }
        if let order = when?.order ?? detail.surah?.revelationOrder {
            let formatter = NumberFormatter()
            formatter.numberStyle = .ordinal
            let ordinal = formatter.string(from: NSNumber(value: order)) ?? "\(order)"
            tiles.append(Tile(id: "order", label: String(localized: "Order of its surah"),
                              value: String(localized: "\(ordinal) surah")))
        }
        if let period = when?.periodText, !period.isEmpty {
            tiles.append(Tile(id: "period", label: String(localized: "Period"), value: period))
        }
        if let age = when?.ageText {
            tiles.append(Tile(id: "age", label: String(localized: "Age of the Prophet ﷺ"),
                              value: String(localized: "About \(age)"),
                              note: String(localized: "approximate"), highlighted: true))
        }
        return tiles
    }

    // MARK: 4. Explanation

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Explanation", icon: AyahSection.explanation.icon)
            ForEach(Array(detail.tafsir.enumerated()), id: \.offset) { _, excerpt in
                tafsirExcerpt(excerpt)
            }
            ForEach(notes) { item in
                translatorNotes(item)
            }
            if !languagesWithoutExplanation.isEmpty || offersOtherLanguages {
                missingExplanation
            }
            if let kathir = detail.kathir {
                kathirCard(kathir)
            }
        }
    }

    /// Tafsir Ibn Kathir, closed until the reader opens it. The label stays in view either way.
    private func kathirCard(_ kathir: KathirExplanation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: KathirExplanation.book)
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Label("Translated by AI from the Arabic source.", systemImage: "info.circle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.dawnInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Palette.dawnTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text("If something seems incorrect or unclear, please ask a mufti or alim near you. They can explain it best.")
                    .font(.footnote)
                    .foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsKathir {
                ForEach(Array(kathir.passages.enumerated()), id: \.offset) { _, passage in
                    kathirPassage(passage)
                }
                if !kathir.hadith.isEmpty {
                    kathirHadith(kathir.hadith)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Chosen passages. The mark […] shows where something is left out. Words in [brackets] were added to help the reader.")
                    Text("For learning, not a ruling. For a ruling, ask a qualified scholar.")
                }
                .font(.caption)
                .foregroundStyle(Palette.muted)
                cardButton(showsKathirArabic ? "Hide the Arabic" : "Show the Arabic", isOpen: showsKathirArabic) {
                    showsKathirArabic.toggle()
                }
            }
            cardButton(showsKathir ? "Hide Tafsir Ibn Kathir" : "Read Tafsir Ibn Kathir", isOpen: showsKathir) {
                showsKathir.toggle()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.line, lineWidth: 1))
    }

    private func kathirPassage(_ passage: KathirPassage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if passage.followsOmission {
                Text(verbatim: "[…]")
                    .font(.footnote)
                    .foregroundStyle(Palette.muted)
                    .accessibilityLabel("Something is left out here")
            }
            Text(Self.kathirText(passage, today: detail.ayahSet.ayah))
                .font(.callout)
                .lineSpacing(3)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.locale, Locale(identifier: KathirExplanation.language))
            if showsKathirArabic {
                Text(verbatim: passage.arabic)
                    .font(.callout)
                    .lineSpacing(8)
                    .foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, .rightToLeft)
                    .environment(\.locale, Locale(identifier: "ar"))
            }
        }
    }

    private func kathirHadith(_ hadith: [KathirHadith]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hadith in this explanation")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.ink2)
            ForEach(Array(hadith.enumerated()), id: \.offset) { _, item in
                Text(verbatim: "\(item.book) \(item.number) (\(item.grade)): \(item.graders)")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    private func cardButton(_ title: LocalizedStringKey, isOpen: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2), action)
        } label: {
            Label(title, systemImage: isOpen ? "chevron.up" : "chevron.down")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.accent)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The Qur'an's words in the accent ink, with their ayah when they are from another one.
    private static func kathirText(_ passage: KathirPassage, today: AyahKey) -> AttributedString {
        var out = AttributedString()
        for run in passage.runs {
            switch run {
            case .text(let text):
                out += AttributedString(text)
            case .arabicWord(let word):
                var piece = AttributedString(word)
                piece.inlinePresentationIntent = .emphasized
                out += piece
            case .quran(let words, let key):
                // Quotation marks of our own around the published words, unless the passage has them already.
                let isQuoted = out.characters.last.map { "\"“‘".contains($0) } ?? false
                var piece = AttributedString(isQuoted ? words : "“\(words)”")
                piece.foregroundColor = Palette.tintInk
                out += piece
                if key != today {
                    var place = AttributedString(" (\(key.description))")
                    place.foregroundColor = Palette.muted
                    out += place
                }
            }
        }
        return out
    }

    /// One explanation, exactly as published, with its book.
    private func tafsirExcerpt(_ excerpt: TafsirExcerpt) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: excerpt.text)
                .font(excerpt.language == "bn" ? Fonts.bangla(16, relativeTo: .callout) : .callout)
                .lineSpacing(excerpt.language == "ar" ? 8 : 3)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Arabic reads right to left, whatever the app's language.
                .environment(\.layoutDirection, excerpt.language == "ar" ? .rightToLeft : .leftToRight)
                .environment(\.locale, Locale(identifier: excerpt.language))
            Text(verbatim: excerpt.book)
                .font(.caption)
                .foregroundStyle(Palette.muted)
            // One text for several ayahs: say which, as the Arabic text does with its "54 - 55 -".
            if let covers = excerpt.covers {
                Text("Explains ayahs \(covers) together")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
            // Al-Mukhtasar keeps close to the ayah's wording, so say what kind of explanation it is.
            if excerpt.book.hasPrefix("Al-Mukhtasar") {
                Text("A short explanation that stays close to the ayah's wording")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Says which reading languages have no explanation, and offers the ones that exist in other languages.
    private var missingExplanation: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(languagesWithoutExplanation, id: \.self) { language in
                Text("No explanation in \(languageName(language)) for this ayah yet. Nasuha adds explanations only from approved sources.")
                    .font(.footnote)
                    .foregroundStyle(Palette.ink2)
            }
            if offersOtherLanguages {
                VStack(alignment: .leading, spacing: 0) {
                ForEach(otherLanguages, id: \.self) { language in
                    let isOpen = openOtherLanguages.contains(language)
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            if isOpen { openOtherLanguages.remove(language) } else { openOtherLanguages.insert(language) }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                                .font(.footnote.weight(.semibold))
                                .accessibilityHidden(true)
                            Group {
                                if isOpen {
                                    Text("Hide the explanation in \(LanguageName.autonym(language))")
                                } else {
                                    Text("Read the explanation in \(LanguageName.autonym(language))")
                                }
                            }
                            .font(.footnote.weight(.semibold))
                            .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(Palette.accent)
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if isOpen {
                        ForEach(Array(detail.otherTafsir.filter { $0.language == language }.enumerated()), id: \.offset) { _, excerpt in
                            tafsirExcerpt(excerpt)
                                .padding(.bottom, 10)
                        }
                    }
                }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// True when no reading language has an explanation but another language does.
    private var offersOtherLanguages: Bool {
        let reading = Set(detail.translations.map(\.source.language))
        return !detail.tafsir.contains { reading.contains($0.language) } && !detail.otherTafsir.isEmpty
    }

    /// Languages of `otherTafsir`, in its order.
    private var otherLanguages: [String] {
        var out: [String] = []
        for language in detail.otherTafsir.map(\.language) where !out.contains(language) {
            out.append(language)
        }
        return out
    }

    /// Translations whose translator added notes to this ayah.
    private var notes: [SourcedTranslation] {
        detail.translations.filter { !($0.translation.footnotes ?? "").isEmpty }
    }

    /// Reading languages that have neither an explanation nor a translator's note for this ayah.
    private var languagesWithoutExplanation: [String] {
        let covered = Set(detail.tafsir.map(\.language) + notes.map(\.source.language))
        var out: [String] = []
        for language in detail.translations.map(\.source.language) where !covered.contains(language) && !out.contains(language) {
            out.append(language)
        }
        return out
    }

    /// The translator's own notes, exactly as published. Long notes open on request.
    private func translatorNotes(_ item: SourcedTranslation) -> some View {
        let isOpen = openNotes.contains(item.id)
        let text = item.translation.footnotes ?? ""
        return VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Translator's footnotes")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.tintInk)
                Text(verbatim: item.source.title)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
            Text(Self.styled(text))
                .font(item.source.language == "bn" ? Fonts.bangla(15, relativeTo: .subheadline) : .subheadline)
                .lineSpacing(3)
                .foregroundStyle(Palette.ink2)
                .lineLimit(isOpen ? nil : 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.locale, Locale(identifier: item.source.language))
            if text.count > 320 {
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        if isOpen { openNotes.remove(item.id) } else { openNotes.insert(item.id) }
                    }
                } label: {
                    Text(isOpen ? LocalizedStringKey("Show less") : LocalizedStringKey("Read more"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// The source marks headings with `<b>…</b>`. They are shown in bold; the words are unchanged.
    static func styled(_ text: String) -> AttributedString {
        var out = AttributedString()
        var rest = Substring(text)
        while let open = rest.range(of: "<b>") {
            out += AttributedString(String(rest[..<open.lowerBound]))
            rest = rest[open.upperBound...]
            let close = rest.range(of: "</b>")
            var bold = AttributedString(String(rest[..<(close?.lowerBound ?? rest.endIndex)]))
            bold.inlinePresentationIntent = .stronglyEmphasized
            out += bold
            rest = close.map { rest[$0.upperBound...] } ?? rest[rest.endIndex...]
        }
        out += AttributedString(String(rest))
        return out
    }

    private func languageName(_ code: String) -> String {
        Locale.current.localizedString(forLanguageCode: code) ?? LanguageName.autonym(code)
    }

    // MARK: 5. The story of its revelation

    private var story: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("The story of its revelation", icon: AyahSection.story.icon)
            if detail.stories.isEmpty {
                Text("No report about the occasion of this ayah's revelation is in Nasuha's sources yet.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.muted)
            } else {
                storySteps
            }
            if detail.stories.isEmpty, !detail.nearbyStories.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nearby ayahs with a story of revelation")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    ForEach(detail.nearbyStories) { pointer in
                        linkRow(icon: "text.book.closed",
                                title: String(localized: "Ayah \(pointer.key.description)"),
                                note: String(localized: "Read its story")) {
                            onOpenSet(pointer.setID)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var storySteps: some View {
        Text("About ayah \(detail.ayahSet.ayah.description)")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(Palette.tintInk)
            .background(Palette.tint, in: Capsule())
        // Stories are copied from their source, which has fewer languages than the translations,
        // so say so when one the reader chose is missing.
        if detail.storyLacksALanguage, let language = detail.stories.first?.language {
            Text("This report is available in \(languageName(language)) only for now.")
                .font(.footnote)
                .foregroundStyle(Palette.muted)
        }
        ForEach(Array(detail.stories.enumerated()), id: \.element.id) { index, story in
            if index > 0 {
                Divider().overlay(Palette.line)
            }
            steps(of: story)
        }
        if let refs = detail.ayahSet.story?.refs, !refs.isEmpty {
            Text("Source: \(refs.map(\.display).joined(separator: " · "))")
                .font(.caption)
                .foregroundStyle(Palette.muted)
        }
        // The Bangla text of these reports is sunnah.com's, which does not name its translator.
        if detail.stories.contains(where: { $0.language == "bn" }) {
            Text("Bangla text: sunnah.com, translator not named")
                .font(.caption)
                .foregroundStyle(Palette.muted)
        }
        if let oneLine = detail.oneLine {
            VStack(alignment: .leading, spacing: 4) {
                Text("In one line")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.tintInk)
                Text(verbatim: oneLine)
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(Palette.ink)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func steps(of story: StoryText) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(story.steps.enumerated()), id: \.offset) { index, step in
                let isLast = index == story.steps.count - 1
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Circle()
                            .fill(isLast ? Palette.dawn : Palette.accent)
                            .frame(width: 12, height: 12)
                            .padding(.top, 5)
                        if !isLast {
                            Rectangle().fill(Palette.line).frame(width: 2)
                        }
                    }
                    .accessibilityHidden(true)
                    Text(verbatim: step.text)
                        .font(step.language == "bn" ? Fonts.bangla(16, relativeTo: .callout) : .callout)
                        .environment(\.locale, Locale(identifier: step.language))
                        .lineSpacing(3)
                        .foregroundStyle(Palette.ink)
                        .padding(.bottom, isLast ? 0 : 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: 6. Read it in the surah

    private var readInSurah: some View {
        let key = detail.ayahSet.ayah
        return VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Read it with the ayahs around it", icon: AyahSection.surah.icon)
            linkRow(icon: "book", title: String(localized: "Open at this ayah"), note: key.description) {
                onRead(ReaderTarget(surah: key.surah, ayah: key.ayah, todaySetID: detail.id))
            }
            linkRow(icon: "text.justify.leading", title: String(localized: "The full surah from the beginning"),
                    note: detail.surah?.nameTransliterated ?? "") {
                onRead(ReaderTarget(surah: key.surah, ayah: 1, todaySetID: detail.id))
            }
        }
    }

    private func linkRow(icon: String, title: String, note: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(Palette.accent)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    if !note.isEmpty {
                        Text(verbatim: note)
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.muted)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Palette.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 7. References and sources

    private var references: some View {
        let rows = referenceRows
        return VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(Palette.line)
            sectionTitle("References and sources", icon: AyahSection.sources.icon, small: true)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: row.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                        ForEach(row.lines, id: \.self) { line in
                            Text(verbatim: line)
                                .font(.footnote)
                                .foregroundStyle(Palette.ink2)
                        }
                        if let note = row.note {
                            Text(verbatim: note)
                                .font(.footnote)
                                .foregroundStyle(Palette.muted)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    if index < rows.count - 1 {
                        Divider().overlay(Palette.line)
                    }
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.line, lineWidth: 1))
            if let report = AppLinks.mistakeReport(ayahKey: detail.ayahSet.ayah.description, setID: detail.ayahSet.id,
                                                   contentVersion: detail.contentVersion) {
                Button("Report a mistake") { openURL.email(report) }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(minHeight: 44)
            }
        }
    }

    private struct ReferenceRow: Identifiable {
        let id: String
        let title: String
        let lines: [String]
        var note: String?
    }

    private var referenceRows: [ReferenceRow] {
        var rows: [ReferenceRow] = []
        if let refs = detail.ayahSet.story?.refs, !refs.isEmpty {
            rows.append(ReferenceRow(
                id: "story", title: String(localized: "Story"), lines: refs.map(\.display),
                note: refs.contains(where: \.isNumbered) ? String(localized: "Hadith numbers follow the sunnah.com numbering") : nil))
        }
        var books: [String] = []
        for book in detail.tafsir.map(\.book) + detail.ayahSet.tafsirRefs.map(\.book) where !books.contains(book) {
            books.append(book)
        }
        if !books.isEmpty {
            rows.append(ReferenceRow(id: "tafsir", title: String(localized: "Explanation"), lines: [books.joined(separator: " · ")]))
        }
        if let kathir = detail.kathir {
            rows.append(ReferenceRow(
                id: "kathir", title: KathirExplanation.book,
                lines: [String(localized: "Dar Taybah edition: \(kathir.locations.joined(separator: "; "))")],
                note: String(localized: "Translated by AI from the Arabic source.")))
        }
        var text: [String] = []
        if let credit = detail.textCredit, !credit.isEmpty { text.append(credit) }
        for item in detail.translations {
            text.append(String(localized: "\(item.source.title), version \(item.source.version)"))
        }
        if !text.isEmpty {
            rows.append(ReferenceRow(id: "text", title: String(localized: "Arabic text and translation"), lines: text))
        }
        if let reciter = player.reciter {
            rows.append(ReferenceRow(id: "recitation", title: String(localized: "Recitation"),
                                     lines: ["\(reciter.name), \(reciter.riwayah)"]))
        }
        return rows
    }

    // MARK: 8. Closing line

    private var closing: some View {
        VStack(spacing: 4) {
            Text(verbatim: "وَاللَّهُ أَعْلَمُ")
                .font(Fonts.arabic(20, relativeTo: .title3))
                .foregroundStyle(Palette.ink2)
                .environment(\.locale, Locale(identifier: "ar"))
            Text("And Allah knows best. May Allah forgive us for any mistake in what we share.")
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    /// A section heading with its icon, the same icon the "On this page" menu uses.
    private func sectionTitle(_ key: LocalizedStringKey, icon: String? = nil, small: Bool = false) -> some View {
        HStack(spacing: 10) {
            if let icon {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.tintInk)
                    .frame(width: 32, height: 32)
                    .background(Palette.tint, in: Circle())
                    .accessibilityHidden(true)
            }
            Text(key)
                .font(small ? .headline : .title3.bold())
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }
}
