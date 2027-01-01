import SwiftUI

extension View {
    /// Paints the status bar area in the screen colour, so content that scrolls under the clock
    /// and battery is hidden instead of showing through. For screens with no header of their own.
    /// On iPad it also keeps the content below the window buttons in the top corner.
    func statusBarBackground() -> some View {
        modifier(StatusBarBackground())
    }

    /// Keeps text and controls to a comfortable width in the middle of a wide screen, as on iPad.
    /// On iPhone it changes nothing.
    func readableColumn(_ width: CGFloat = 700) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }

    /// Puts a short page in the middle of a large screen instead of leaving the space below it empty.
    func centredOnLargeScreens() -> some View {
        modifier(CentredOnLargeScreens())
    }

    /// Keeps a top bar clear of the window buttons that iPadOS draws over the top corner of an
    /// app's window. Without this they cover Back and Close. On iPhone it changes nothing.
    @ViewBuilder func clearOfWindowControls() -> some View {
        if #available(iOS 26, *) {
            containerCornerOffset(.leading, sizeToFit: true)
        } else {
            self
        }
    }
}

private struct CentredOnLargeScreens: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.defaultScrollAnchor(sizeClass == .regular ? .center : .top, for: .alignment)
        } else {
            content
        }
    }
}

private struct StatusBarBackground: ViewModifier {
    /// How far the window buttons reach below the status bar. Zero on iPhone.
    @State private var controlsHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear
                    .frame(height: controlsHeight)
                    .background(Palette.bg)
                    .accessibilityHidden(true)
            }
            .onGeometryChange(for: CGFloat.self) { proxy in
                guard #available(iOS 26, *) else { return 0 }
                return max(0, proxy.containerCornerInsets.topLeading.height - proxy.safeAreaInsets.top)
            } action: { controlsHeight = $0 }
    }
}

/// The one accent button on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var minHeight: CGFloat = 54

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .foregroundStyle(isEnabled ? Palette.onAccent : Palette.muted)
            .background(isEnabled ? Palette.accent : Palette.fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(Rectangle())
    }
}

/// An outlined button for second choices.
struct OutlineButtonStyle: ButtonStyle {
    var minHeight: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .foregroundStyle(Palette.ink)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.line, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}

/// A plain text button in the accent colour.
struct TextLinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(Palette.accent)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// A pill that can be picked: topics, minutes.
struct Pill: View {
    let title: String
    let isOn: Bool
    var showsCheck = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isOn && showsCheck {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.subheadline.weight(isOn ? .semibold : .medium))
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .foregroundStyle(isOn ? Palette.tintInk : Palette.ink)
            .background(isOn ? Palette.tint : Palette.surface, in: Capsule())
            .overlay(Capsule().stroke(isOn ? Palette.accent : Palette.line, lineWidth: isOn ? 1.5 : 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A row of choices where exactly one is picked.
struct SegmentedBar<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // Side by side, or one under the other when the text is very large.
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
        layout {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(isOn ? .semibold : .medium))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Palette.ink)
                        .background {
                            if isOn {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Palette.surface)
                                    .shadow(color: .black.opacity(0.12), radius: 1.5, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Palette.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Small capital heading above a group.
struct GroupLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.bold))
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(Palette.muted)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A row at ordinary text sizes and a column at the accessibility sizes, so large text has room.
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    var rowAlignment: VerticalAlignment = .center
    var spacing: CGFloat = 8
    @ViewBuilder let content: Content

    var body: some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: rowAlignment, spacing: spacing))
        layout { content }
    }
}

/// The app logo, rounded like the icon.
struct LogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        Image("Logo")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.223, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A 44 pt icon button with a spoken label.
struct IconButton: View {
    let systemName: String
    let label: LocalizedStringKey
    /// The soft circle that marks the buttons of a top bar.
    var showsCircle = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HeaderIcon(systemName: systemName, showsCircle: showsCircle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The look of a top bar button: a symbol in a soft circle, with a full-size touch area.
struct HeaderIcon: View {
    let systemName: String
    var showsCircle = true

    var body: some View {
        Image(systemName: systemName)
            .font(.subheadline.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(Palette.ink)
            .frame(width: 38, height: 38)
            .background(showsCircle ? Palette.fill : .clear, in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// The two-step marker at the top of setup.
struct StepDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index < current ? Palette.accent : Palette.line)
                    .frame(width: 22, height: 5)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(current) of \(total)")
    }
}

/// Lays children out in rows, wrapping to the next row when one is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, point) in result.points.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                proposal: ProposedViewSize(width: min(result.sizes[index].width, bounds.width), height: nil))
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (points: [CGPoint], sizes: [CGSize], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (points, sizes, widest, y + rowHeight)
    }
}
