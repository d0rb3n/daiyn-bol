import SwiftUI

/// Colour tokens. Every text/background pair meets WCAG 2.2 AA (≥ 4.5:1)
/// in both light and dark mode. Signal orange is used only as a fill with
/// dark text on top (white on orange would fail contrast).
enum Palette {
    // Last two values: high contrast (in-app switch or iOS "Increase Contrast").
    static let paper = Color.dynamic(light: 0xF6F2EC, dark: 0x151311, hcLight: 0xFFFFFF, hcDark: 0x000000)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x221F1C, hcLight: 0xFFFFFF, hcDark: 0x121212)
    static let ink = Color.dynamic(light: 0x1B1714, dark: 0xF2EDE6, hcLight: 0x000000, hcDark: 0xFFFFFF)
    static let inkSoft = Color.dynamic(light: 0x5C534A, dark: 0xB8AEA3, hcLight: 0x2B2620, hcDark: 0xE8E2DA)
    static let line = Color.dynamic(light: 0xE2D9CD, dark: 0x3A3530, hcLight: 0x6E655B, hcDark: 0x9A9086)
    static let red = Color.dynamic(light: 0xA3201B, dark: 0xFF7A6B, hcLight: 0x7E120F, hcDark: 0xFFA195)
    static let onRed = Color.dynamic(light: 0xFFFFFF, dark: 0x1B1714, hcLight: 0xFFFFFF, hcDark: 0x000000)
    static let signal = Color(hex: 0xE8590C)
    static let onSignal = Color(hex: 0x1B1714)
    static let ok = Color.dynamic(light: 0x1F6F3A, dark: 0x6CCB8A, hcLight: 0x0F4F25, hcDark: 0x8FE3A9)
    static let pharmacy = Color.dynamic(light: 0x0F766E, dark: 0x4FD1C5, hcLight: 0x0A5650, hcDark: 0x7FE6DB)
}

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    static func dynamic(light: UInt32, dark: UInt32, hcLight: UInt32? = nil, hcDark: UInt32? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            if traits.accessibilityContrast == .high {
                return UIColor(hex: isDark ? (hcDark ?? dark) : (hcLight ?? light))
            }
            return UIColor(hex: isDark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - Buttons (min. 56 pt tall: easy to hit with cold or shaking hands)

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 16)
            .foregroundStyle(Palette.onRed)
            .background(Palette.red, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 16)
            .foregroundStyle(Palette.ink)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Palette.line, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Small uppercase monospaced label used for metadata ("ДАННЫЕ ОТ …").
struct MetaLabel: View {
    let text: String
    var body: some View {
        Text(verbatim: text.uppercased())
            .font(.caption.monospaced().weight(.medium))
            .tracking(0.5)
            .foregroundStyle(Palette.inkSoft)
    }
}
