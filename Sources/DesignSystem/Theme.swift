import SwiftUI
import UIKit

// MARK: - Color helpers

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    init(hexString: String, fallback: Color = .gray) {
        let cleaned = hexString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            self = fallback
            return
        }
        self.init(hex: value)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor(light: light, dark: dark))
    }

    static func contrastingText(forHex hex: String) -> Color {
        guard let value = UInt32(hex.replacingOccurrences(of: "#", with: ""), radix: 16) else {
            return Color(hex: 0xFBF8F0)
        }
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        let luminance = 0.299 * red + 0.587 * green + 0.114 * blue
        return luminance > 0.62 ? Color(hex: 0x24221D) : Color(hex: 0xFBF8F0)
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255
        let green = CGFloat((hex >> 8) & 0xFF) / 255
        let blue = CGFloat(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }

    convenience init(light: UInt32, dark: UInt32) {
        self.init { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        }
    }

    convenience init(hexString: String, fallback: UIColor = .label) {
        let cleaned = hexString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            self.init(cgColor: fallback.cgColor)
            return
        }
        self.init(hex: value)
    }
}

// MARK: - Design tokens

enum CNColor {
    static let canvas = Color.dynamic(light: 0xF4F0E7, dark: 0x111210)
    static let sidebar = Color.dynamic(light: 0xECE7DC, dark: 0x171815)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x1C1D19)
    static let surfaceRaised = Color.dynamic(light: 0xFAF6EE, dark: 0x23241F)
    static let surfaceSunken = Color.dynamic(light: 0xF0EBE1, dark: 0x191A16)
    static let surfaceHover = Color.dynamic(light: 0xF6F1E8, dark: 0x272822)

    static let ink = Color.dynamic(light: 0x201F1B, dark: 0xF2EFE6)
    static let secondaryText = Color.dynamic(light: 0x6F6B61, dark: 0xA8A498)
    static let tertiaryText = Color.dynamic(light: 0x999286, dark: 0x7C786D)
    static let border = Color.dynamic(light: 0xDDD6C8, dark: 0x302F29)
    static let separator = Color.dynamic(light: 0xE8E2D7, dark: 0x282823)

    static let accent = Color.dynamic(light: 0x3A5C4E, dark: 0x8AAE9A)
    static let accentDeep = Color.dynamic(light: 0x2C493D, dark: 0xA6C4B3)
    static let accentSoft = Color.dynamic(light: 0xE5ECE5, dark: 0x24322A)
    static let accentWash = Color.dynamic(light: 0xF0F4EF, dark: 0x1B241F)
    static let onAccent = Color(hex: 0xFBF8F0)

    static let danger = Color.dynamic(light: 0xA4483B, dark: 0xD4897C)
    static let dangerSoft = Color.dynamic(light: 0xF7EAE6, dark: 0x352320)
    static let gold = Color.dynamic(light: 0xA1773A, dark: 0xD2AE76)

    // Paper remains paper in every appearance mode. This keeps ink colors,
    // highlights and exports faithful and readable.
    static let paper = Color(hex: 0xFBF8F0)
    static let paperEdge = Color(hex: 0xEFE7D8)
    static let paperInk = Color(hex: 0x27251F)
    static let paperSecondary = Color(hex: 0x746E62)
    static let paperLine = Color(hex: 0xDAD3C4)
    static let paperMargin = Color(hex: 0xD6B5A1)

    static let toolbarSurface = Color.dynamic(light: 0xFFFFFF, dark: 0x242520)
    static let field = Color.dynamic(light: 0xF7F2E9, dark: 0x1B1C18)
    static let scrim = Color.black.opacity(0.24)
    static let selection = Color.dynamic(light: 0xE2EAE3, dark: 0x29352E)
    static let highlight = Color.dynamic(light: 0xF3E7C8, dark: 0x3B3220)
}

enum CNTagColor {
    static func color(for name: String) -> Color {
        let total = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        switch total % 8 {
        case 0: return Color.dynamic(light: 0x3F6355, dark: 0x93B6A4)
        case 1: return Color.dynamic(light: 0x6E5439, dark: 0xC2A47F)
        case 2: return Color.dynamic(light: 0x3E5C72, dark: 0x91B0C7)
        case 3: return Color.dynamic(light: 0x7A4A43, dark: 0xC99B93)
        case 4: return Color.dynamic(light: 0x5B4B70, dark: 0xB2A0C8)
        case 5: return Color.dynamic(light: 0x5B6338, dark: 0xAEB987)
        case 6: return Color.dynamic(light: 0x7C4A60, dark: 0xC79BB0)
        default: return Color.dynamic(light: 0x425F62, dark: 0x92B5B8)
        }
    }
}

enum CNFont {
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func serif(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func text(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

enum CNUIFont {
    static func serif(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func text(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }
}

enum CNMetrics {
    static let sidebarWidth: CGFloat = 264
    static let contentMaxWidth: CGFloat = 1180
    static let readingMaxWidth: CGFloat = 860
    static let pageAspect: CGFloat = 1086.0 / 768.0
    static let pageLogicalSize = CGSize(width: 768, height: 1086)
    static let corner: CGFloat = 14
    static let smallCorner: CGFloat = 10
}

// MARK: - Shadows and haptics

private struct CNCardShadow: ViewModifier {
    var strength: Double
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.shadow(
            color: Color.black.opacity(scheme == .dark ? 0.30 : 0.07 * strength),
            radius: 18 * strength,
            x: 0,
            y: 8 * strength
        )
    }
}

extension View {
    func cnCardShadow(strength: Double = 1) -> some View {
        modifier(CNCardShadow(strength: strength))
    }

    func cnPageShadow() -> some View {
        shadow(color: Color.black.opacity(0.18), radius: 24, x: 0, y: 12)
    }
}

enum CNHaptics {
    static func tap() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred(intensity: 0.65)
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - Dates

enum CNDate {
    static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    static let medium: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    static let timestamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    static let fileName: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

extension Date {
    var cnRelative: String {
        CNDate.relative.localizedString(for: self, relativeTo: Date())
    }

    var cnMediumDate: String {
        CNDate.medium.string(from: self)
    }

    var cnTimestamp: String {
        CNDate.timestamp.string(from: self)
    }
}
