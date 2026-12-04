import Foundation

/// Everything the app remembers. All of it lives only in UserDefaults on this phone.
final class AppSettings: ObservableObject {
    private enum Key {
        static let language = "app.language"
        static let onboardingDone = "app.onboardingDone"
        static let checklist = "checklist.done"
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

    init() {
        let saved = defaults.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:))
        language = saved ?? .systemDefault
        onboardingDone = defaults.bool(forKey: Key.onboardingDone)
        packed = Set(defaults.stringArray(forKey: Key.checklist) ?? [])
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
        language = .systemDefault
    }
}
