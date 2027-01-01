import SwiftUI

/// The parts of an ayah page after the ayah itself, in reading order. Used by the
/// "On this page" menu, which shows what follows and jumps to it.
enum AyahSection: String, CaseIterable, Identifiable {
    case listen, revelation, explanation, story, surah, sources

    var id: String { rawValue }

    /// The scroll anchor of the section.
    var anchor: String { "section.\(rawValue)" }

    /// The scroll anchor of the menu itself.
    static let menuAnchor = "section.menu"

    /// The space kept above a part when the page jumps to it, so its title stands clear of the top bar.
    static let topGap: CGFloat = 14

    /// The short name shown on the menu.
    var title: LocalizedStringKey {
        switch self {
        case .listen: "Listen"
        case .revelation: "Revelation"
        case .explanation: "Explanation"
        case .story: "Story"
        case .surah: "Surah"
        case .sources: "Sources"
        }
    }

    var icon: String {
        switch self {
        case .listen: "speaker.wave.2"
        case .revelation: "mappin.and.ellipse"
        case .explanation: "text.book.closed"
        case .story: "quote.bubble"
        case .surah: "book"
        case .sources: "books.vertical"
        }
    }
}

/// How far the reader has scrolled, in the steps the scroll button needs.
enum ScrollPlace: Equatable {
    /// Nothing scrolled yet: the button says there is more below.
    case top
    case middle
    /// Well down the page: the button goes back to the top.
    case far
}

extension View {
    /// Lets the page jump to this part, with a little space above it.
    func jumpTarget(_ anchor: String) -> some View {
        padding(.top, AyahSection.topGap).id(anchor)
    }

    /// Keeps `place` up to date as this content scrolls inside its scroll view.
    /// Only a change of step updates the state, so scrolling does not redraw the page.
    func readsScrollPlace(into place: Binding<ScrollPlace>) -> some View {
        onGeometryChange(for: ScrollPlace.self) { geometry in
            let offset = geometry.frame(in: .scrollView).minY
            return offset > -60 ? .top : (offset < -1400 ? .far : .middle)
        } action: { step in
            place.wrappedValue = step
        }
    }
}

/// Sits just above the bottom bar: "More below" before the reader scrolls, and a button back to
/// the top once they are well down the page.
struct ScrollHint: View {
    let place: ScrollPlace
    let onMore: () -> Void
    let onTop: () -> Void

    var body: some View {
        ZStack {
            switch place {
            case .top:
                Button(action: onMore) {
                    HStack(spacing: 6) {
                        Text("More below")
                        Image(systemName: "chevron.down")
                            .accessibilityHidden(true)
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows the parts of this page")
                .frame(maxWidth: .infinity)
                .transition(.opacity)
            case .far:
                Button(action: onTop) {
                    Image(systemName: "arrow.up")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: Circle())
                        .overlay(Circle().stroke(Palette.line, lineWidth: 1))
                        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to top")
                .frame(maxWidth: .infinity, alignment: .trailing)
                .transition(.opacity)
            case .middle:
                EmptyView()
            }
        }
        .padding(.horizontal, 20)
        .readableColumn()
        .animation(.snappy(duration: 0.25), value: place)
    }
}

extension View {
    /// Adds the scroll button to this view (the bottom bar). "More below" gets its own strip above
    /// the bar, so it covers nothing on the page; the button back to the top floats at the side.
    func scrollHint(_ place: ScrollPlace, onMore: @escaping () -> Void, onTop: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            if place == .top {
                ScrollHint(place: .top, onMore: onMore, onTop: onTop)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background {
                        LinearGradient(colors: [Palette.bg.opacity(0), Palette.bg], startPoint: .top, endPoint: .center)
                    }
                    .transition(.opacity)
            }
            self
        }
        .overlay(alignment: .top) {
            ScrollHint(place: place == .far ? .far : .middle, onMore: onMore, onTop: onTop)
                .alignmentGuide(.top) { $0[.bottom] + 10 }
        }
        .animation(.snappy(duration: 0.25), value: place)
    }
}
