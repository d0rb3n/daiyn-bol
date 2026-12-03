import SwiftUI

/// The three interface languages. The user picks one in onboarding or settings,
/// independent of the phone's system language.
enum AppLanguage: String, CaseIterable, Identifiable {
    case kk, ru, en

    var id: String { rawValue }

    /// Name of the language written in that language, so anyone can find their own.
    var nativeName: String {
        switch self {
        case .kk: "Қазақша"
        case .ru: "Русский"
        case .en: "English"
        }
    }

    var locale: Locale { Locale(identifier: rawValue) }

    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "ru"
        if preferred.hasPrefix("kk") { return .kk }
        if preferred.hasPrefix("en") { return .en }
        return .ru
    }
}

/// Looks up strings from Localizable.xcstrings in the language chosen inside the app.
enum L10n {
    static var language: AppLanguage = .ru
    private static var bundles: [AppLanguage: Bundle] = [:]

    private static func bundle(for language: AppLanguage) -> Bundle {
        if let cached = bundles[language] { return cached }
        let bundle = Bundle.main.path(forResource: language.rawValue, ofType: "lproj")
            .flatMap(Bundle.init(path:)) ?? .main
        bundles[language] = bundle
        return bundle
    }

    static func tr(_ key: String) -> String {
        bundle(for: language).localizedString(forKey: key, value: key, table: nil)
    }

    static func tr(_ key: String, _ args: CVarArg...) -> String {
        String(format: tr(key), locale: language.locale, arguments: args)
    }
}

/// Shorthand for a localized `Text`.
func T(_ key: String) -> Text {
    Text(verbatim: L10n.tr(key))
}
