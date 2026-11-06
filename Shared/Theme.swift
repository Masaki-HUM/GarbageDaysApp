import SwiftUI
import CoreText

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Colors from the ごみの日 design: mint = 予定・安心, apricot = 気づき・通知,
/// coral = 主なアクション, lavender = 記録・振り返り.
enum Palette {
    static let ground = Color(hex: 0xFFFDF8)
    static let ink = Color(hex: 0x34404A)
    static let sub = Color(hex: 0x6D777E)
    static let line = Color(hex: 0xEFE9DC)
    static let tileLine = Color(hex: 0xE5DFD0)
    static let well = Color(hex: 0xF3EFE6)
    static let card = Color.white

    static let mint = Color(hex: 0x70C7AF)
    static let mintLight = Color(hex: 0xE2F5EE)
    static let coral = Color(hex: 0xF09C69)
    static let coralLight = Color(hex: 0xFCE3D3)
    static let apricot = Color(hex: 0xF3B565)
    static let apricotLight = Color(hex: 0xFFF0D6)
    static let lavender = Color(hex: 0xA997D2)
    static let lavenderLight = Color(hex: 0xEFEBF8)
}

extension Font {
    /// Zen Maru Gothic when its font files are bundled, the rounded system font otherwise.
    static func maru(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        let name = weight == .bold ? "ZenMaruGothic-Bold" : "ZenMaruGothic-Medium"
        if UIFont(name: name, size: size) != nil {
            return .custom(name, fixedSize: size)
        }
        return .system(size: size, weight: weight, design: .rounded)
    }
}

enum FontRegistry {
    /// Registers any .ttf/.otf dropped into the app target, so no Info.plist entry is needed.
    static func registerBundledFonts() {
        let urls = ["ttf", "otf"].flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

/// Slight shrink on press, used by every custom button.
struct SoftPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    /// White rounded card with the hairline border (`.pn` / `.cd` in the design).
    func panel(padding: CGFloat = 14, radius: CGFloat = 28) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Palette.line, lineWidth: 1.5))
    }
}
