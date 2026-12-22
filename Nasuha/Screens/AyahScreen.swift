import NasuhaCore
import SwiftData
import SwiftUI

/// The Ayah screen and the reward screen after it, shown over Home.
struct AyahFlow: View {
    @Environment(ContentLoader.self) private var content
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [UserSettings]

    @State private var setID: String
    @State private var detail: AyahDetail?
    @State private var didLoad = false
    @State private var showsDone = false
    @State private var reader: ReaderTarget?

    init(setID: String) {
        _setID = State(initialValue: setID)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let detail {
                    AyahScreen(detail: detail, onClose: { dismiss() }, onContinue: { showsDone = true },
                               onRead: { reader = $0 }, onOpenSet: { setID = $0 })
                    .id(detail.id)
                } else if didLoad {
                    missing
                } else {
                    Palette.bg.ignoresSafeArea()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $reader) { target in
                QuranScreen(target: target, onBack: { reader = nil }) { id in
                    reader = nil
                    setID = id
                }
                .toolbar(.hidden, for: .navigationBar)
            }
            .navigationDestination(isPresented: $showsDone) {
                if let detail {
                    DoneScreen(detail: detail, onNext: { next in
                        showsDone = false
                        setID = next
                    }, onHome: { dismiss() })
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        .task(id: setID) { load() }
        .onDisappear { AppServices.shared.player.stop() }
        .preferredColorScheme(settings.first?.appearance.colorScheme)
    }

    /// Shown when a link points at an ayah that is no longer in the content.
    private var missing: some View {
        VStack(spacing: 16) {
            Text("This ayah isn't available.")
                .font(.headline)
                .foregroundStyle(Palette.ink)
            Button("Back to home") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }

    private func load() {
        defer { didLoad = true }
        guard let store = content.store else { return }
        detail = try? AyahDetailLoader(store: store)
            .load(setID: setID, preferredTranslations: settings.first?.readingTranslations ?? [],
                  extraTafsirLanguages: settings.first?.extraTafsirLanguages ?? [],
                  storyLanguage: Bundle.main.preferredLocalizations.first)
    }
}

/// One ayah with everything about it (see `AyahBody`), a header and the save and read buttons.
struct AyahScreen: View {
    @Environment(\.modelContext) private var context
    @Query private var saved: [SavedAyah]
    @Query private var reads: [ReadRecord]

    let detail: AyahDetail
    let onClose: () -> Void
    let onContinue: () -> Void
    let onRead: (ReaderTarget) -> Void
    let onOpenSet: (String) -> Void

    @State private var justRead = false
    @State private var scrollPlace: ScrollPlace = .top

    private var isSaved: Bool { saved.contains { $0.ayahKey == detail.ayahSet.ayah.description } }

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                AyahBody(detail: detail, badge: detail.ayahSet.topics.compactMap(TopicCatalog.topic).first?.localizedReminderTitle,
                         onRead: onRead, onOpenSet: onOpenSet, scroller: scroller)
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                    .id("top")
                    .readsScrollPlace(into: $scrollPlace)
            }
            .background(Palette.bg)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                footer
                    .scrollHint(justRead ? .middle : scrollPlace,
                                onMore: { withAnimation(.snappy) { scroller.scrollTo(AyahSection.menuAnchor, anchor: .top) } },
                                onTop: { withAnimation(.snappy) { scroller.scrollTo("top", anchor: .top) } })
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            IconButton(systemName: "xmark", label: "Close and go home", action: onClose)
            Spacer(minLength: 4)
            VStack(spacing: 1) {
                Text(verbatim: headerTitle)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                if let place = detail.place {
                    Text("Revealed in \(RevelationText.place(place))")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            ShareLink(item: RevelationText.shareText(detail)) {
                Image(systemName: "square.and.arrow.up")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Share")
        }
        .clearOfWindowControls()
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Palette.bg)
        .overlay(alignment: .bottom) { Divider().overlay(Palette.line) }
    }

    private var headerTitle: String {
        [detail.surah?.nameTransliterated, detail.ayahSet.ayah.description].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: Save and "I've read it"

    private var footer: some View {
        Group {
            if justRead {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Palette.dawn, in: Circle())
                        .accessibilityHidden(true)
                    Text("Alhamdulillah")
                        .font(.headline)
                        .foregroundStyle(Palette.dawnInk)
                    Spacer(minLength: 8)
                    Button("Continue", action: onContinue)
                        .buttonStyle(PrimaryButtonStyle(minHeight: 48))
                        .frame(maxWidth: 200)
                }
            } else {
                HStack(spacing: 8) {
                    SaveButton(isSaved: isSaved, action: toggleSaved)
                    Button("I've read it") {
                        Task { await markRead() }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Palette.bg)
        .overlay(alignment: .top) { Divider().overlay(Palette.line) }
    }

    private func toggleSaved() {
        AyahActions.toggleSaved(detail, saved: saved, context: context)
    }

    private func markRead() async {
        await AyahActions.markRead(detail, reads: reads, context: context)
        withAnimation(.snappy) { justRead = true }
    }
}

/// The bookmark button next to "I've read it".
struct SaveButton: View {
    let isSaved: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                .font(.title3)
                .foregroundStyle(isSaved ? Palette.dawn : Palette.ink)
                .frame(width: 54, height: 54)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.line, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSaved ? LocalizedStringKey("Remove from saved") : LocalizedStringKey("Save"))
    }
}

/// Saving and marking an ayah read, shared by Home and the Ayah screen.
enum AyahActions {
    @MainActor
    static func toggleSaved(_ detail: AyahDetail, saved: [SavedAyah], context: ModelContext) {
        let key = detail.ayahSet.ayah.description
        if let existing = saved.first(where: { $0.ayahKey == key }) {
            context.delete(existing)
        } else {
            context.insert(SavedAyah(ayahKey: key, ayahSetID: detail.ayahSet.id))
        }
        try? context.save()
    }

    @MainActor
    static func markRead(_ detail: AyahDetail, reads: [ReadRecord], context: ModelContext) async {
        let hadStory = detail.ayahSet.story != nil
        if let reminders = AppServices.shared.reminders {
            try? await reminders.markRead(setID: detail.ayahSet.id, hadStory: hadStory)
        } else if !reads.contains(where: { $0.ayahSetID == detail.ayahSet.id }) {
            context.insert(ReadRecord(ayahSetID: detail.ayahSet.id, hadStory: hadStory))
            try? context.save()
        }
    }
}
