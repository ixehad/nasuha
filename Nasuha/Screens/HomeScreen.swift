import NasuhaCore
import SwiftData
import SwiftUI
import UIKit
import UserNotifications

/// The single dashboard: today's ayah, topic chips and the next reminder.
struct HomeScreen: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(ContentLoader.self) private var content
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Query private var settings: [UserSettings]
    @Query(sort: \TopicChoice.order) private var choices: [TopicChoice]
    @Query private var reads: [ReadRecord]
    @Query private var records: [ReminderRecord]

    let open: (AppRoute) -> Void

    @State private var selectedTopic: String?
    @State private var card: AyahDetail?
    /// Keeps an ayah on Home after it is marked read, until "Next ayah" is tapped.
    @State private var pinnedSetID: String?
    @State private var nextSetID: String?
    @State private var topics: [Topic] = []
    @State private var notificationsAllowed = true
    @State private var readerSurah: (number: Int, name: String, ayah: Int)?
    @State private var scrollPlace: ScrollPlace = .top
    @State private var width: CGFloat = 0
    @Query private var progress: [ReadingProgress]
    @Query private var saved: [SavedAyah]
    @Environment(\.modelContext) private var context

    private var isSetUp: Bool { settings.first?.hasCompletedSetup ?? false }
    /// The saved state, with any reminder whose time has passed already applied. The saved copy
    /// catches up a moment after the app opens; without this, the first open of a day showed the
    /// previous ayah until then.
    private var state: ReminderState {
        ReminderEngine.reconcile(records.first?.state ?? ReminderState(), now: Date())
    }
    private var readIDs: Set<String> { Set(reads.map(\.ayahSetID)) }

    /// Room for the ayah and the side panel next to each other: a 13-inch iPad, or a smaller one on its side.
    /// The largest text sizes need the full width, so they keep one column.
    private var isWide: Bool { width >= 1000 && !textSize.isAccessibilitySize }

    var body: some View {
        HStack(spacing: 0) {
            page
            if isWide {
                Rectangle().fill(Palette.line).frame(width: 1).ignoresSafeArea()
                sidePanel.frame(width: 340)
            }
        }
        .background(Palette.bg)
        .statusBarBackground()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { reload() }
        .task(id: scenePhase) { await checkNotifications() }
        .onChange(of: choices.map(\.topicID)) { reload() }
        .onChange(of: records.first?.updatedAt) { loadCard() }
        // Only a new day's ayah replaces the one being read. Marking an ayah read also updates the record.
        .onChange(of: records.first?.state.currentSetID) {
            pinnedSetID = nil
            loadCard()
        }
        .onChange(of: reads.count) { loadCard() }
        .onChange(of: settings.first?.readingTranslations) { loadCard() }
        .onChange(of: settings.first?.showArabicTafsir) { loadCard() }
        .onChange(of: selectedTopic) {
            pinnedSetID = nil
            loadCard()
        }
        .onChange(of: progress.first?.lastAyah) { loadReaderPlace() }
        .onChange(of: progress.first?.lastSurah) { loadReaderPlace() }
    }

    /// The greeting, the ayah and its bottom bar. On a narrow screen also the topics and shortcuts.
    private var page: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if !topics.isEmpty, !isWide {
                        chips
                    }
                    if let card, let topic = currentTopic {
                        AyahBody(detail: card,
                                 badge: card.ayahSet.id == state.currentSetID
                                     ? String(localized: "Today's ayah · \(topic.localizedLabel)") : topic.localizedLabel,
                                 onRead: { open(.reader($0)) },
                                 onOpenSet: { router.ayah = AyahTarget(setID: $0) },
                                 scroller: scroller)
                            .padding(.top, 10)
                            .id(card.id)
                        if !isWide {
                            Divider().overlay(Palette.line)
                                .padding(.vertical, 4)
                        }
                    } else if topics.isEmpty {
                        Text("Your ayahs will appear here.")
                            .font(.subheadline)
                            .foregroundStyle(Palette.muted)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                    if !isWide {
                        shortcuts
                    }
                    Text("Missed a day? It's okay. Your ayahs wait for you here.")
                        .font(.footnote)
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 24)
                .readableColumn()
                .id("top")
                .readsScrollPlace(into: $scrollPlace)
            }
            .background(Palette.bg)
            // The side panel's topics stay in reach while reading, so start the new ayah from its top.
            .onChange(of: selectedTopic) {
                if isWide { scroller.scrollTo("top", anchor: .top) }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let card {
                    actionBar(card) {
                        pinnedSetID = nextSetID
                        loadCard()
                        withAnimation(.snappy) { scroller.scrollTo("top", anchor: .top) }
                    }
                    .scrollHint(scrollPlace,
                                onMore: { withAnimation(.snappy) { scroller.scrollTo(AyahSection.menuAnchor, anchor: .top) } },
                                onTop: { withAnimation(.snappy) { scroller.scrollTo("top", anchor: .top) } })
                }
            }
        }
    }

    /// Beside the ayah on a wide screen: the reminder, the Qur'an, saved ayahs and topics.
    private var sidePanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                shortcuts
                if !topics.isEmpty {
                    Text("What does your heart need today?")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .padding(.top, 12)
                    FlowLayout(spacing: 8) {
                        ForEach(topics) { topicChip($0) }
                        addTopicsChip
                    }
                }
            }
            .padding(20)
        }
        .background(Palette.bg)
    }

    /// The ways on from Home: the Qur'an, saved ayahs, topics and time, and the next reminder.
    @ViewBuilder private var shortcuts: some View {
        if readerSurah != nil {
            readTile
        }
        if !saved.isEmpty {
            tile(icon: "bookmark", title: "Saved", note: String(localized: "\(saved.count) ayahs you kept")) {
                open(.saved)
            }
        }
        if isSetUp {
            topicsAndTime
            if !notificationsAllowed {
                notificationsOff
            } else if let next = state.nextSlot {
                nextReminder(next)
            }
        } else if !topics.isEmpty {
            setUpPrompt
        }
    }

    // MARK: Bottom bar

    /// Save, keep reading in the Qur'an, and "I've read it", which becomes "Next ayah" once read.
    private func actionBar(_ card: AyahDetail, onNext: @escaping () -> Void) -> some View {
        let isRead = readIDs.contains(card.id)
        let isSaved = saved.contains { $0.ayahKey == card.ayahSet.ayah.description }
        return VStack(alignment: .leading, spacing: 8) {
            if isRead {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Palette.dawn)
                        .accessibilityHidden(true)
                    Text(nextSetID == nil
                         ? LocalizedStringKey("Alhamdulillah. You've read every ayah in this topic.")
                         : LocalizedStringKey("Alhamdulillah. You read this ayah."))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.dawnInk)
                }
                .accessibilityElement(children: .combine)
            }
            AdaptiveStack(spacing: 8) {
                SaveButton(isSaved: isSaved) {
                    AyahActions.toggleSaved(card, saved: saved, context: context)
                }
                Button {
                    let key = card.ayahSet.ayah
                    open(.reader(ReaderTarget(surah: key.surah, ayah: key.ayah, todaySetID: card.id)))
                } label: {
                    Label("Read on", systemImage: "book")
                }
                .buttonStyle(OutlineButtonStyle(minHeight: 54))
                .accessibilityLabel("Continue reading in the Qur'an")
                if !isRead {
                    Button("I've read it") {
                        pinnedSetID = card.id
                        Task { await AyahActions.markRead(card, reads: reads, context: context) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else if nextSetID != nil {
                    Button("Next ayah", action: onNext)
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .readableColumn()
        .background(Palette.bg)
        .overlay(alignment: .top) { Divider().overlay(Palette.line) }
    }

    // MARK: Header

    private var header: some View {
        Group {
            if textSize.isAccessibilitySize {
                // Very large text: the buttons get their own line and the greeting the full width.
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Spacer(minLength: 0)
                        headerButtons
                    }
                    greetingLines
                }
            } else {
                HStack(spacing: 8) {
                    greetingLines
                    Spacer(minLength: 0)
                    headerButtons
                }
            }
        }
    }

    private var greetingLines: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(greeting)
                .font(.title3.weight(.bold))
                .foregroundStyle(Palette.ink)
            (Text(verbatim: hijriDate).fontWeight(.semibold).foregroundStyle(Palette.tintInk)
                + Text(verbatim: "  ·  \(gregorianDate)").foregroundStyle(Palette.muted))
                .font(.footnote)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var headerButtons: some View {
        Button {
            open(.profile)
        } label: {
            Text(verbatim: initial)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Palette.tintInk)
                .frame(width: 38, height: 38)
                .background(Palette.tint, in: Circle())
                .overlay {
                    if initial.isEmpty {
                        Image(systemName: "person")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.tintInk)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Your profile")
        IconButton(systemName: "gearshape", label: "Settings") { open(.settings) }
            .padding(.trailing, -3)
    }

    private var initial: String {
        (settings.first?.name ?? "").trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? ""
    }

    private var greeting: String {
        let name = (settings.first?.name ?? "").trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? String(localized: "Assalamu alaikum") : String(localized: "Assalamu alaikum, \(name)")
    }

    /// "26 Jumada al-Ula 1448 AH", moved by the user's offset.
    private var hijriDate: String {
        HijriDate.text(for: .now, offset: settings.first?.hijriOffset ?? 0)
    }

    /// "Fri 6 Nov", short so both dates fit on one line.
    private var gregorianDate: String {
        Date.now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    // MARK: Topics

    private var chips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What does your heart need today?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
            ScrollViewReader { chipScroller in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(topics) { topic in
                            topicChip(topic).id(topic.id)
                        }
                        addTopicsChip
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.horizontal, -20)
                // Keeps the topic of the shown ayah in view.
                .onAppear { chipScroller.scrollTo(currentTopic?.id, anchor: .center) }
                .onChange(of: currentTopic?.id) { _, id in
                    withAnimation(.snappy) { chipScroller.scrollTo(id, anchor: .center) }
                }
            }
        }
    }

    private func topicChip(_ topic: Topic) -> some View {
        let isOn = topic.id == currentTopic?.id
        return Button {
            selectedTopic = topic.id
        } label: {
            Text(topic.localizedLabel)
                .font(.subheadline.weight(isOn ? .semibold : .medium))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .foregroundStyle(isOn ? Palette.tintInk : Palette.ink)
                .background(isOn ? Palette.tint : Palette.surface, in: Capsule())
                .overlay(Capsule().stroke(isOn ? Palette.accent : Palette.line, lineWidth: isOn ? 1.5 : 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Opens the topic list, so readers with only a few topics can add more.
    private var addTopicsChip: some View {
        Button {
            open(.topics)
        } label: {
            Label("Add topics", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .foregroundStyle(Palette.accent)
                .background(Palette.tint, in: Capsule())
                .overlay(Capsule().stroke(Palette.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add or change topics")
    }

    private var currentTopic: Topic? {
        if let selectedTopic, let topic = topics.first(where: { $0.id == selectedTopic }) { return topic }
        if let today = state.currentTopicID, let topic = topics.first(where: { $0.id == today }) { return topic }
        return topics.first
    }

    // MARK: Rows

    private var topicsAndTime: some View {
        tile(icon: "clock", title: "Topics & time",
             note: String(localized: "\(choices.count) topics · \(reminderTime)")) {
            open(.topics)
        }
    }

    /// "Read the Qur'an", continuing from the last place.
    private var readTile: some View {
        tile(icon: "book", title: "Read the Qur'an",
             note: readerSurah.map { String(localized: "Continue: \($0.name), ayah \($0.ayah)") } ?? "") {
            guard let readerSurah else { return }
            open(.reader(ReaderTarget(surah: readerSurah.number, ayah: readerSurah.ayah)))
        }
    }

    private func tile(icon: String, title: LocalizedStringKey, note: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(Palette.accent)
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    Text(verbatim: note)
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.muted)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(Palette.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func nextReminder(_ slot: PlannedSlot) -> some View {
        Button {
            open(.time)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell")
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(nextText(slot.fireDate))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    if state.total > 0 {
                        Text("Ayah \(state.progress.next) of \(state.progress.total) in your topics")
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var notificationsOff: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell.slash")
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notifications are off")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    Text("Turn them on in Settings to get your daily ayah. Your ayahs are always here too.")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var setUpPrompt: some View {
        Button {
            open(.topics)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell")
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Get one ayah a day")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    Text("Pick your topics and a time. It takes 30 seconds.")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.muted)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var reminderTime: String {
        var parts = DateComponents()
        parts.hour = settings.first?.reminderHour ?? 7
        parts.minute = settings.first?.reminderMinute ?? 30
        return (Calendar.current.date(from: parts) ?? .now).formatted(date: .omitted, time: .shortened)
    }

    private func nextText(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return String(localized: "Next: today at \(time)") }
        if calendar.isDateInTomorrow(date) { return String(localized: "Next: tomorrow at \(time)") }
        let day = date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        return String(localized: "Next: \(day) at \(time)")
    }

    // MARK: Loading

    private func reload() {
        let counts = (try? content.store?.topicSetCounts()) ?? [:]
        let available = TopicCatalog.available(setCounts: counts).flatMap(\.topics)
        let chosen = choices.compactMap { choice in available.first { $0.id == choice.topicID } }
        topics = chosen.isEmpty ? available : chosen
        if let selectedTopic, !topics.contains(where: { $0.id == selectedTopic }) { self.selectedTopic = nil }
        loadCard()
        loadReaderPlace()
    }

    /// Where "Read the Qur'an" continues from: the last place read, else the first surah in the content.
    private func loadReaderPlace() {
        guard let store = content.store else {
            readerSurah = nil
            return
        }
        let last = progress.first
        let surah = (last.flatMap { try? store.surah($0.lastSurah) }) ?? (try? store.surahs())?.first
        readerSurah = surah.map { (number: $0.number, name: $0.nameTransliterated,
                                   ayah: $0.number == last?.lastSurah ? min(max(last?.lastAyah ?? 1, 1), $0.ayahCount) : 1) }
    }

    private func loadCard() {
        guard let store = content.store, let topic = currentTopic,
              let setIDs = try? store.setIDs(topic: topic.id)
        else {
            card = nil
            nextSetID = nil
            return
        }
        let pinned = pinnedSetID.flatMap { setIDs.contains($0) ? $0 : nil }
        guard let setID = pinned ?? TopicReading.homeSet(topic: topic.id, state: state, setIDs: setIDs, read: readIDs) else {
            card = nil
            nextSetID = nil
            return
        }
        card = try? AyahDetailLoader(store: store)
            .load(setID: setID, preferredTranslations: settings.first?.readingTranslations ?? [],
                  extraTafsirLanguages: settings.first?.extraTafsirLanguages ?? [],
                  storyLanguage: Bundle.main.preferredLocalizations.first)
        // The next unread ayah after this one, else the first unread one before it.
        let read = readIDs.union([setID])
        nextSetID = TopicReading.next(after: setID, in: setIDs, read: read) ?? setIDs.first { !read.contains($0) }
    }

    private func checkNotifications() async {
        guard isSetUp else { return }
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsAllowed = status != .denied
    }
}
