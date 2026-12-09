import Foundation

/// Languages Vigil's UI can display in. The order here is the order
/// shown in the Settings picker — English first (base), then the
/// rest alphabetically by native display name.
///
/// `.system` follows `Locale.preferredLanguages` and falls back to
/// English if the system language isn't in our translated set. It's
/// the default for new installs so users don't need to discover the
/// picker to see their native language (when it's supported).
enum Language: String, CaseIterable, Codable, Identifiable {
    case system = "system"
    case en     = "en"
    case es     = "es"
    case ptBR   = "pt-BR"
    case fr     = "fr"
    case de     = "de"
    case ja     = "ja"
    case zhHans = "zh-Hans"

    var id: String { rawValue }

    /// Human-readable label shown in the picker. We display each
    /// name in *its own* language (native name) so the picker is
    /// self-explanatory regardless of the user's current locale.
    var displayName: String {
        switch self {
        case .system: return "System"
        case .en:     return "English"
        case .es:     return "Español"
        case .ptBR:   return "Português (Brasil)"
        case .fr:     return "Français"
        case .de:     return "Deutsch"
        case .ja:     return "日本語"
        case .zhHans: return "简体中文"
        }
    }

    /// Resolve `.system` to whichever of the supported languages
    /// best matches `Locale.preferredLanguages`. Non-matching
    /// system languages fall back to English. Non-`.system` values
    /// return themselves unchanged.
    static func resolveSystem() -> Language {
        for identifier in Locale.preferredLanguages {
            let lang = Language.from(identifier: identifier)
            if lang != .system { return lang }
        }
        return .en
    }

    /// Best-effort identifier → Language. Handles both full BCP-47
    /// tags ("pt-BR", "zh-Hans") and bare language codes ("pt", "zh").
    private static func from(identifier: String) -> Language {
        let lower = identifier.lowercased()
        if lower.hasPrefix("en") { return .en }
        if lower.hasPrefix("es") { return .es }
        if lower.hasPrefix("pt") { return .ptBR }
        if lower.hasPrefix("fr") { return .fr }
        if lower.hasPrefix("de") { return .de }
        if lower.hasPrefix("ja") { return .ja }
        if lower.hasPrefix("zh") { return .zhHans }
        return .system
    }
}
