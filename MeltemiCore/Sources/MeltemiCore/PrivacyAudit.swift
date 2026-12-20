// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

/// Checks the app's own bundle for the promises it makes. The same lists are used by scripts/audit.sh and by the tests.
public enum PrivacyAudit {
    public struct Finding: Equatable, Sendable { public let file: String; public let marker: String }
    public struct Report: Equatable, Sendable {
        public var findings: [Finding] = []
        public var hasLicense = false, hasManifest = false, declaresNoTracking = false
        public var passes: Bool { findings.isEmpty && hasLicense && hasManifest && declaresNoTracking }
    }

    /// Names of analytics, advertising and tracking kits. Written in halves so that this list does not find itself.
    public static let forbidden: [String] = [("Firebase", "Analytics"), ("Google", "Analytics"), ("Google", "MobileAds"), ("Crash", "lytics"), ("FBSDK", "CoreKit"), ("Apps", "Flyer"),
        ("Mix", "panel"), ("Ampli", "tude"), ("Segment", "Analytics"), ("Post", "Hog"), ("Sentry", "SDK"), ("Flur", "ry"), ("Adjust", "Sdk"), ("Branch", "SDK"), ("One", "Signal"),
        ("ATTracking", "Manager"), ("ASIdentifier", "Manager"), ("google-analytics", ".com"), ("app-measurement", ".com"), ("graph.facebook", ".com")].map { $0.0 + $0.1 }

    public static func scan(_ data: Data, file: String) -> [Finding] {
        forbidden.filter { data.range(of: Data($0.utf8)) != nil }.map { Finding(file: file, marker: $0) }
    }

    public static func audit(bundle url: URL) -> Report {
        var r = Report()
        let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey])?.compactMap { $0 as? URL } ?? []
        for f in files where (try? f.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
            guard let data = try? Data(contentsOf: f, options: .mappedIfSafe) else { continue }
            r.findings += scan(data, file: f.lastPathComponent)
            if f.lastPathComponent == "LICENSE" { r.hasLicense = isGPL3(String(decoding: data, as: UTF8.self)) }
            if f.lastPathComponent == "PrivacyInfo.xcprivacy", let p = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                r.hasManifest = true
                r.declaresNoTracking = p["NSPrivacyTracking"] as? Bool == false && (p["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true
                    && (p["NSPrivacyTrackingDomains"] as? [Any])?.isEmpty == true
            }
        }
        return r
    }

    public static func isGPL3(_ text: String) -> Bool { text.contains("GNU GENERAL PUBLIC LICENSE") && text.contains("Version 3, 29 June 2007") }
}
