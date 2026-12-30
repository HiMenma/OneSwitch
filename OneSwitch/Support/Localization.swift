import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L10n.t("language.option.system")
        case .zhHans: return L10n.t("language.option.zhHans")
        case .english: return L10n.t("language.option.english")
        }
    }

    fileprivate var localizationCode: String? {
        switch self {
        case .system: return nil
        case .zhHans: return "zh-Hans"
        case .english: return "en"
        }
    }
}

/// Resolves localized strings from the bundle that matches the selected app
/// language. `.system` uses `Bundle.main`, which follows the user's system
/// preferred languages; explicit choices load the matching `.lproj` bundle.
final class LocalizationStore: @unchecked Sendable {
    private let lock = NSLock()
    private var currentLanguage: AppLanguage = .system
    private var currentBundle: Bundle = .main

    private static let englishBundle: Bundle? = {
        guard let path = Bundle.main.path(forResource: "en", ofType: "lproj") else { return nil }
        return Bundle(path: path)
    }()

    private static func bundle(for language: AppLanguage) -> Bundle {
        guard let code = language.localizationCode,
              let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }

    func language() -> AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return currentLanguage
    }

    func setLanguage(_ language: AppLanguage) {
        let bundle = Self.bundle(for: language)
        lock.lock()
        currentLanguage = language
        currentBundle = bundle
        lock.unlock()
    }

    func string(forKey key: String) -> String {
        lock.lock()
        let bundle = currentBundle
        lock.unlock()

        let value = bundle.localizedString(forKey: key, value: nil, table: "Localizable")
        if value != key { return value }

        // Fall back to English (the development region) when a key is missing
        // from the selected localization.
        if bundle !== Bundle.main, let english = Self.englishBundle {
            let fallback = english.localizedString(forKey: key, value: nil, table: "Localizable")
            if fallback != key { return fallback }
        }
        if bundle !== Bundle.main {
            let fallback = Bundle.main.localizedString(forKey: key, value: nil, table: "Localizable")
            if fallback != key { return fallback }
        }
        return key
    }
}

enum L10n {
    static let store = LocalizationStore()

    static func setLanguage(_ language: AppLanguage) {
        store.setLanguage(language)
    }

    static var language: AppLanguage {
        store.language()
    }

    static func t(_ key: String) -> String {
        store.string(forKey: key)
    }

    static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: store.string(forKey: key), arguments: args)
    }
}
