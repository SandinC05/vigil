import Foundation
import Combine

/// Observable source of truth for the UI's current language. Views
/// observe via `@EnvironmentObject` and re-render whenever the user
/// switches languages in Settings — no app relaunch needed.
///
/// Persists to UserDefaults so the choice survives relaunches. The
/// default is `.system`, which dynamically follows
/// `Locale.preferredLanguages` — so a Spanish-locale user installing
/// Vigil for the first time sees Spanish without touching Settings.
@MainActor
final class LocalizationService: ObservableObject {
    static let shared = LocalizationService()

    @Published var language: Language {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Keys.language)
        }
    }

    /// Resolved language used for lookups. Turns `.system` into a
    /// concrete enum case based on the current system locale.
    var effective: Language {
        language == .system ? Language.resolveSystem() : language
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: Keys.language) ?? Language.system.rawValue
        self.language = Language(rawValue: raw) ?? .system
    }

    /// Convenience lookup. Reading `effective` establishes a
    /// SwiftUI observation dependency on `language`, so every call
    /// site that goes through this method re-renders when the user
    /// switches.
    func t(_ key: L) -> String {
        L.translations[key]?[effective]
            ?? L.translations[key]?[.en]
            ?? key.rawValue
    }

    /// Formatted variant for strings with a single `%@` placeholder.
    func t(_ key: L, _ arg: String) -> String {
        String(format: t(key), arg)
    }

    /// Convenience for pluralized counts — picks between the
    /// singular and plural strings keyed on `count == 1`.
    func t(count: Int, singular: L, plural: L) -> String {
        t(count == 1 ? singular : plural, "\(count)")
    }

    private enum Keys {
        static let language = "vigil.language"
    }
}
