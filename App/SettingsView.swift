// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

struct SettingsView: View {
    @Environment(Model.self) private var model

    var body: some View {
        @Bindable var lang = Lang.shared
        Page(title: L("Settings")) {
            VStack(alignment: .leading, spacing: 12) {
                FlexRow {
                    Text(L("Language")).font(.headline); Spacer(minLength: 0)
                    Picker(L("Language"), selection: $lang.choice) {
                        Text(L("Same as device")).tag(String?.none)
                        ForEach(Languages.supported, id: \.self) { Text(verbatim: Lang.ownName($0)).tag(Optional($0)) }
                    }
                    .fixedSize().dynamicTypeSize(...DynamicTypeSize.accessibility1).accessibilityIdentifier("language")
                }
                FlexRow {
                    Text(L("If the device’s language is missing")).font(.subheadline); Spacer(minLength: 0)
                    Picker(L("If the device’s language is missing"), selection: $lang.fallback) { Text(verbatim: "Ελληνικά").tag("el"); Text(verbatim: "English").tag("en") }.fixedSize().dynamicTypeSize(...DynamicTypeSize.accessibility1).accessibilityIdentifier("fallback")
                }
                HStack {
                    Text(L("Haptics")).font(.subheadline); Spacer()
                    Toggle(L("Haptics"), isOn: Binding(get: { model.state.haptics }, set: { on in model.change { $0.haptics = on } }))
                }
            }
            .labelsHidden().glassCard()
            .onChange(of: lang.code) { model.languageChanged() }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L("Weather forecast")).font(.headline); Spacer()
                    Toggle(L("Weather forecast"), isOn: Binding(get: { model.state.usesForecast }, set: { on in
                        model.change { $0.usesForecast = on; if !on { $0.forecast = []; $0.forecastDate = nil } }
                        Task { await model.refreshForecast(force: true) }
                    }))
                    .labelsHidden().accessibilityIdentifier("forecast-toggle")
                }
                Text(L("Off by default. When on, this device asks MET Norway directly, sending the place rounded to about a kilometre. MET Norway also sees your IP address, as with any website.")).font(.footnote).foregroundStyle(Color.soft)
            }
            .glassCard()
            NavigationLink(value: Route.privacy) { Label(L("Privacy"), systemImage: "hand.raised.fill") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("privacy")
            NavigationLink(value: Route.license) { Label(L("Licence: GPLv3"), systemImage: "doc.text.fill") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("license")
            NavigationLink(value: Route.sources) { Label(L("Sources"), systemImage: "books.vertical.fill") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("sources")
            VStack(spacing: 8) {
                LogoView(size: 110)
                Text(verbatim: "Meltemi Birds").font(.system(.title2, design: .serif).weight(.semibold))
                Text(verbatim: "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))").font(.footnote).foregroundStyle(Color.soft)
                Link("meltemiapps.co.uk", destination: URL(string: "https://www.meltemiapps.co.uk")!)
            }
            .frame(maxWidth: .infinity).glassCard()
        }
    }
}

struct PrivacyView: View {
    @State private var report: PrivacyAudit.Report?
    var body: some View {
        Page(title: L("Privacy")) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Meltemi Birds collects nothing.")).font(.system(.title2, design: .serif).weight(.semibold)).accessibilityIdentifier("collects-nothing")
                Text(L("No accounts, no adverts, no analytics and no tracking. Your place, journal and favourites stay on your devices."))
                Text(L("The app uses the internet only if you turn on the forecast. Then it asks MET Norway directly."))
            }
            .glassCard()
            VStack(alignment: .leading, spacing: 10) {
                Text(L("Check this app now")).font(.headline)
                if let r = report {
                    check(L("No known tracking code found"), r.findings.isEmpty)
                    check(L("Privacy manifest declares no tracking and no collected data"), r.hasManifest && r.declaresNoTracking)
                    check(L("GPLv3 licence included"), r.hasLicense)
                } else { ProgressView().tint(.white) }
            }
            .glassCard().accessibilityIdentifier(report?.passes == true ? "audit-passed" : "audit")
        }
        .task { report = await Task.detached { PrivacyAudit.audit(bundle: Bundle.main.bundleURL) }.value }
    }
    private func check(_ text: String, _ ok: Bool) -> some View {
        Label(text, systemImage: ok ? "checkmark.circle.fill" : "xmark.octagon.fill").foregroundStyle(ok ? Color.maquis : Color(hex: 0xFBBF24))
    }
}

struct LicenseView: View {
    @State private var text = ""
    var body: some View {
        Page(title: L("Licence: GPLv3")) {
            Text(L("Meltemi Birds is free software. You may use, study, share and change it under the GNU General Public License, version 3 or later.")).glassCard()
            Text(verbatim: text).font(.system(.caption, design: .monospaced)).glassCard()
        }
        .task { text = Bundle.main.url(forResource: "LICENSE", withExtension: nil).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "" }
    }
}

struct SourcesView: View {
    var body: some View {
        Page(title: L("Sources")) {
            ForEach(Self.sources, id: \.0) { name, what, url in
                VStack(alignment: .leading, spacing: 4) {
                    if let u = URL(string: url) { Link(destination: u) { Text(verbatim: name).multilineTextAlignment(.leading) }.font(.headline) }
                    Text(verbatim: what).font(.footnote).foregroundStyle(Color.soft)
                }
                .glassCard()
            }
            Text(L("The country lists count open records since 2000. A missing bird can still live there, and places with many observers have longer lists.")).font(.footnote).glassCard()
        }
    }
    static let sources = [("IOC World Bird List 15.2", "Gill F, Donsker D & Rasmussen P (Eds), 2026. CC BY 3.0", "https://www.worldbirdnames.org"),
                          ("Wikidata", "CC0 1.0", "https://www.wikidata.org"), ("Wikipedia", "CC BY-SA 4.0", "https://www.wikipedia.org"),
                          ("Wikimedia Commons", "CC0, CC BY, CC BY-SA, public domain", "https://commons.wikimedia.org"),
                          ("GBIF.org", "Occurrence records, CC0 1.0 and CC BY 4.0", "https://www.gbif.org"),
                          ("Natural Earth", "Public domain", "https://www.naturalearthdata.com"), ("MET Norway", "CC BY 4.0", "https://api.met.no")]
}
