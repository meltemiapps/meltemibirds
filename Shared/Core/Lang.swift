// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import Foundation
import Observation

enum AppGroup {
    static let id = "group.uk.co.meltemiapps.meltemibirds"
    /// Settings shared with the widgets.
    nonisolated(unsafe) static let defaults = UserDefaults(suiteName: id) ?? .standard
    static let store = Store(folder: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) ?? URL.applicationSupportDirectory)
}

/// The app's language: the device's by default, or the one picked in Settings. It applies at once, without a restart.
@MainActor @Observable
final class Lang {
    static let shared = Lang(defaults: AppGroup.defaults)
    @ObservationIgnored private let defaults: UserDefaults

    /// nil follows the device.
    var choice: String? { didSet { defaults.set(choice, forKey: "language"); refresh() } }
    /// Used when the device's languages are all missing here: "en" or "el".
    var fallback: String { didSet { defaults.set(fallback, forKey: "fallback"); refresh() } }
    private(set) var code = "en"
    private(set) var bundle = Bundle.main
    private(set) var locale = Locale.current

    init(defaults: UserDefaults) {
        self.defaults = defaults
        choice = Self.valid(defaults.string(forKey: "language"))
        fallback = defaults.string(forKey: "fallback") == "el" ? "el" : "en"
        refresh()
    }

    /// Reads the choice again. Widgets call this because the app may have changed it.
    func reload() {
        let c = Self.valid(defaults.string(forKey: "language")), f = defaults.string(forKey: "fallback") == "el" ? "el" : "en"
        if c != choice { choice = c }
        if f != fallback { fallback = f }
        refresh()
    }
    private static func valid(_ code: String?) -> String? { code.flatMap { Languages.supported.contains($0) ? $0 : nil } }

    private func refresh() {
        let new = choice ?? Languages.resolve(preferred: Locale.preferredLanguages, fallback: fallback)
        guard new != code || bundle == .main else { return }
        code = new
        bundle = Bundle.main.path(forResource: new, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        // The language with the device's region and its 12 or 24 hour setting.
        var c = Locale.Components(identifier: new)
        c.region = Locale.current.region ?? c.region
        c.hourCycle = Locale.current.hourCycle
        locale = Locale(components: c)
    }

    /// The language's name in that language, such as Ελληνικά.
    static func ownName(_ code: String) -> String {
        let l = Locale(identifier: code), name = l.localizedString(forLanguageCode: code == "pt-PT" ? "pt" : code) ?? code
        return name.prefix(1).uppercased(with: l) + name.dropFirst()
    }
    func country(_ code: String) -> String { locale.localizedString(forRegionCode: code) ?? code }
}

/// Looks up a text in the chosen language. Views that call it redraw when the language changes.
@MainActor func L(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: Lang.shared.bundle, locale: Lang.shared.locale)
}
