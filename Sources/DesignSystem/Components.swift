import SwiftUI

// MARK: - Buttons

struct CNPrimaryButtonStyle: ButtonStyle {
    var compact = false
    var destructive = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CNFont.text(compact ? 13 : 14, weight: .semibold))
            .foregroundStyle(destructive ? Color.white : CNColor.onAccent)
            .padding(.horizontal, compact ? 12 : 16)
            .padding(.vertical, compact ? 8 : 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(destructive ? CNColor.danger : CNColor.accent)
            )
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct CNSecondaryButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CNFont.text(compact ? 13 : 14, weight: .medium))
            .foregroundStyle(CNColor.ink)
            .padding(.horizontal, compact ? 12 : 16)
            .padding(.vertical, compact ? 8 : 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
            )
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct CNQuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CNFont.text(13, weight: .medium))
            .foregroundStyle(CNColor.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(configuration.isPressed ? CNColor.surfaceHover : Color.clear)
            )
    }
}

struct CNIconButton: View {
    let symbol: String
    var size: CGFloat = 17
    var active = false
    var help: String? = nil
    var foreground: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: {
            CNHaptics.selection()
            action()
        }) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(foreground ?? (active ? CNColor.accent : CNColor.secondaryText))
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(active ? CNColor.accentSoft : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help ?? "")
        .accessibilityLabel(help ?? symbol)
    }
}

// MARK: - Segmented control

struct CNSegmentedControl<Value: Hashable>: View {
    struct Segment: Identifiable {
        let value: Value
        let title: String
        let symbol: String?
        var id: Value { value }
    }

    @Binding var selection: Value
    let segments: [Segment]
    var compact = true

    var body: some View {
        HStack(spacing: 2) {
            ForEach(segments) { segment in
                Button {
                    guard selection != segment.value else { return }
                    CNHaptics.selection()
                    withAnimation(.easeOut(duration: 0.16)) {
                        selection = segment.value
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let symbol = segment.symbol {
                            Image(systemName: symbol)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        if !compact || segment.symbol == nil {
                            Text(segment.title)
                                .font(CNFont.text(12, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(selection == segment.value ? CNColor.ink : CNColor.secondaryText)
                    .padding(.horizontal, compact ? 9 : 12)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(selection == segment.value ? CNColor.surface : Color.clear)
                            .shadow(
                                color: selection == segment.value ? Color.black.opacity(0.08) : .clear,
                                radius: 3,
                                x: 0,
                                y: 1
                            )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(segment.title)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(CNColor.surfaceSunken)
        )
    }
}

// MARK: - Mark

struct CodenoteMark: View {
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(CNColor.accentDeep)
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
            Text("C")
                .font(.system(size: size * 0.56, weight: .semibold, design: .serif))
                .foregroundStyle(CNColor.onAccent)
                .offset(y: -size * 0.01)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Sidebar row

struct SidebarRow: View {
    let title: String
    var symbol: String? = nil
    var dotColor: Color? = nil
    var count: Int? = nil
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 8, height: 8)
                        .frame(width: 16)
                } else if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(selected ? CNColor.accent : CNColor.secondaryText)
                        .frame(width: 16)
                }

                Text(title)
                    .font(CNFont.text(13.5, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CNColor.ink : CNColor.ink.opacity(0.86))
                    .lineLimit(1)

                Spacer(minLength: 6)

                if let count, count > 0 {
                    Text("\(count)")
                        .font(CNFont.text(11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(selected ? CNColor.accent : CNColor.tertiaryText)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? CNColor.selection : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Small pieces

struct SectionLabel: View {
    let title: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            Text(title.uppercased())
                .font(CNFont.text(10, weight: .semibold))
                .tracking(0.9)
                .foregroundStyle(CNColor.tertiaryText)
            Spacer()
            if let trailing {
                trailing
            }
        }
    }
}

struct TagChip: View {
    let name: String
    var showsHash = true
    var compact = false

    private var color: Color { CNTagColor.color(for: name) }

    var body: some View {
        HStack(spacing: 3) {
            if showsHash {
                Text("#")
                    .font(CNFont.text(compact ? 9.5 : 10.5, weight: .semibold))
                    .opacity(0.7)
            }
            Text(name)
                .font(CNFont.text(compact ? 10.5 : 11.5, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 3 : 4)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(0.11))
        )
    }
}

struct CNSearchField: View {
    @Binding var text: String
    var placeholder = "Search notes"
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(focused.wrappedValue ? CNColor.accent : CNColor.tertiaryText)

            TextField(placeholder, text: $text)
                .font(CNFont.text(13.5))
                .foregroundStyle(CNColor.ink)
                .textFieldStyle(.plain)
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(CNColor.tertiaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(CNColor.field)
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(focused.wrappedValue ? CNColor.accent.opacity(0.65) : CNColor.border, lineWidth: 1)
                )
        )
        .animation(.easeOut(duration: 0.15), value: focused.wrappedValue)
    }
}

struct CNToolbarDivider: View {
    var body: some View {
        Rectangle()
            .fill(CNColor.border)
            .frame(width: 1, height: 20)
            .padding(.horizontal, 3)
    }
}

struct CNDivider: View {
    var body: some View {
        Rectangle()
            .fill(CNColor.separator)
            .frame(height: 1)
    }
}

// MARK: - Empty states

struct PaperStackArtwork: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(CNColor.paperEdge)
                .frame(width: 106, height: 138)
                .rotationEffect(.degrees(-7))
                .offset(x: -8, y: 3)

            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(CNColor.paper)
                .frame(width: 106, height: 138)
                .rotationEffect(.degrees(3.5))
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(CNColor.accent)
                            .frame(width: 30, height: 4)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(CNColor.paperLine)
                            .frame(width: 66, height: 3)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(CNColor.paperLine)
                            .frame(width: 54, height: 3)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(CNColor.paperLine)
                            .frame(width: 62, height: 3)
                    }
                    .padding(.top, 24)
                    .padding(.leading, 18)
                }
                .cnCardShadow(strength: 0.9)
        }
        .frame(width: 136, height: 158)
        .accessibilityHidden(true)
    }
}

struct EmptyStateView: View {
    var symbol: String? = nil
    let title: String
    let message: String
    var primaryTitle: String? = nil
    var primaryAction: (() -> Void)? = nil
    var secondaryTitle: String? = nil
    var secondaryAction: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(CNColor.tertiaryText)
                    .frame(width: 86, height: 96)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(CNColor.surfaceSunken)
                    )
                    .padding(.bottom, 22)
            } else {
                PaperStackArtwork()
                    .padding(.bottom, 14)
            }

            Text(title)
                .font(CNFont.display(25, weight: .semibold))
                .foregroundStyle(CNColor.ink)
                .multilineTextAlignment(.center)

            Text(message)
                .font(CNFont.text(13.5))
                .foregroundStyle(CNColor.secondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 360)
                .padding(.top, 8)

            if primaryTitle != nil || secondaryTitle != nil {
                HStack(spacing: 10) {
                    if let primaryTitle, let primaryAction {
                        Button(primaryTitle, action: primaryAction)
                            .buttonStyle(CNPrimaryButtonStyle(compact: true))
                    }
                    if let secondaryTitle, let secondaryAction {
                        Button(secondaryTitle, action: secondaryAction)
                            .buttonStyle(CNSecondaryButtonStyle(compact: true))
                    }
                }
                .padding(.top, 20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}

// MARK: - Overlays

struct CNBusyOverlay: View {
    let label: String

    var body: some View {
        ZStack {
            CNColor.scrim
                .ignoresSafeArea()

            HStack(spacing: 14) {
                ProgressView()
                    .tint(CNColor.accent)
                    .scaleEffect(0.9)

                Text(label)
                    .font(CNFont.text(14, weight: .medium))
                    .foregroundStyle(CNColor.ink)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
                    .cnCardShadow()
            )
        }
        .transition(.opacity)
    }
}

struct CNToastView: View {
    let text: String
    var symbol = "checkmark"

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(CNColor.accent)
                .frame(width: 20, height: 20)
                .background(Circle().fill(CNColor.accentSoft))

            Text(text)
                .font(CNFont.text(12.5, weight: .medium))
                .foregroundStyle(CNColor.ink)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(CNColor.surface)
                .overlay(Capsule(style: .continuous).stroke(CNColor.border, lineWidth: 1))
                .cnCardShadow(strength: 0.7)
        )
    }
}

// MARK: - Layouts

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 600
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Sheet header

struct CNSheetHeader: View {
    let title: String
    var subtitle: String? = nil
    let close: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(CNFont.display(22, weight: .semibold))
                    .foregroundStyle(CNColor.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(CNFont.text(12.5))
                        .foregroundStyle(CNColor.secondaryText)
                }
            }

            Spacer()

            CNIconButton(symbol: "xmark", size: 13, help: "Close", action: close)
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 16)
    }
}
