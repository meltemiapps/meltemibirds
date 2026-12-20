// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

public enum Languages {
    /// Greek and English first, then the rest by code.
    public static let supported = ["el", "en", "be", "bg", "bs", "ca", "cs", "cy", "da", "de", "es", "et", "fi", "fr", "ga", "hr", "hu", "is", "it", "lt", "lv",
                                   "mk", "mt", "nb", "nl", "pl", "pt-PT", "ro", "ru", "sk", "sl", "sq", "sr", "sv", "tr", "uk"]

    /// The first of the device's languages that the app has. When it has none, the fallback: English, or Greek if the person chose that.
    public static func resolve(preferred: [String], fallback: String = "en") -> String {
        for p in preferred {
            switch Locale.Language(identifier: p).languageCode?.identifier ?? p {
            case "pt": return "pt-PT"
            case "no", "nn", "nb": return "nb"
            case let base where supported.contains(base): return base
            default: continue
            }
        }
        return fallback == "el" ? "el" : "en"
    }
    /// The code used in the bird database.
    public static func data(_ code: String) -> String { code == "pt-PT" ? "pt" : code }
    /// Lower case without accents, so that "αλκυονη" finds "Αλκυόνη".
    public static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil).lowercased().replacingOccurrences(of: "ς", with: "σ")
    }
}
