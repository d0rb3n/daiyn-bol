import Foundation
import UIKit

/// Everything the app remembers. All of it lives only in UserDefaults on this phone.
final class AppSettings: ObservableObject {
    private enum Key {
        static let language = "app.language"
        static let onboardingDone = "app.onboardingDone"
        static let checklist = "checklist.done"
        static let textSize = "display.textSize"
        static let boldText = "display.boldText"
        static let highContrast = "display.highContrast"
        static let monoIcons = "display.monoIcons"
    }

    private let defaults = UserDefaults.standard

    @Published var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
            L10n.language = language
        }
    }

    @Published var onboardingDone: Bool {
        didSet { defaults.set(onboardingDone, forKey: Key.onboardingDone) }
    }

    /// Ids of go-bag items the user has packed.
    @Published var packed: Set<String> {
        didSet { defaults.set(Array(packed).sorted(), forKey: Key.checklist) }
    }

    // MARK: Display (accessibility) — in the app itself, on top of iOS settings

    @Published var textSize: TextSizeOption {
        didSet { defaults.set(textSize.rawValue, forKey: Key.textSize); applyDisplay() }
    }
    @Published var boldText: Bool {
        didSet { defaults.set(boldText, forKey: Key.boldText); applyDisplay() }
    }
    @Published var highContrast: Bool {
        didSet { defaults.set(highContrast, forKey: Key.highContrast); applyDisplay() }
    }
    /// Black pictograms instead of coloured markers (for colour-blind users).
    @Published var monoIcons: Bool {
        didSet { defaults.set(monoIcons, forKey: Key.monoIcons) }
    }

    init() {
        let saved = defaults.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:))
        language = saved ?? .systemDefault
        onboardingDone = defaults.bool(forKey: Key.onboardingDone)
        packed = Set(defaults.stringArray(forKey: Key.checklist) ?? [])
        textSize = defaults.string(forKey: Key.textSize).flatMap(TextSizeOption.init(rawValue:)) ?? .system
        boldText = defaults.bool(forKey: Key.boldText)
        highContrast = defaults.bool(forKey: Key.highContrast)
        monoIcons = defaults.bool(forKey: Key.monoIcons)
        L10n.language = language
    }

    /// "Delete all my data": wipes every value the app has stored on the phone
    /// (language, checklist, family plan, …) and returns to onboarding.
    func deleteAllData() {
        if let id = Bundle.main.bundleIdentifier {
            defaults.removePersistentDomain(forName: id)
        }
        onboardingDone = false
        packed = []
        textSize = .system
        boldText = false
        highContrast = false
        monoIcons = false
        language = .systemDefault
    }
}

// MARK: - Display overrides

enum TextSizeOption: String, CaseIterable, Identifiable {
    case system, large, larger, largest

    var id: String { rawValue }
    var titleKey: String { "display.size.\(rawValue)" }

    /// nil = follow the iOS setting.
    var category: UIContentSizeCategory? {
        switch self {
        case .system: nil
        case .large: .extraLarge
        case .larger: .extraExtraExtraLarge
        case .largest: .accessibilityLarge
        }
    }
}

extension AppSettings {
    /// Applies text size, bold text and contrast to the whole app through iOS
    /// trait overrides, so every screen (and system parts like alerts) updates
    /// at once. When a switch is off, the iOS setting is used as before.
    func applyDisplay() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            if let size = textSize.category {
                scene.traitOverrides.preferredContentSizeCategory = size
            } else if scene.traitOverrides.contains(UITraitPreferredContentSizeCategory.self) {
                scene.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
            }
            if boldText {
                scene.traitOverrides.legibilityWeight = .bold
            } else if scene.traitOverrides.contains(UITraitLegibilityWeight.self) {
                scene.traitOverrides.remove(UITraitLegibilityWeight.self)
            }
            if highContrast {
                scene.traitOverrides.accessibilityContrast = .high
            } else if scene.traitOverrides.contains(UITraitAccessibilityContrast.self) {
                scene.traitOverrides.remove(UITraitAccessibilityContrast.self)
            }
        }
    }
}
