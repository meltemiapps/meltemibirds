// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import ActivityKit
import MeltemiCore
import SwiftUI

/// Shows the outing on the Lock Screen and in the Dynamic Island. Updates are local: no push server is used.
@MainActor enum Outings {
    private static func content(_ m: Model) -> ActivityContent<OutingAttributes.ContentState> {
        let s = m.state.outingSightings
        var sunset: Date?
        if case .rises(_, let down) = SunClock(m.state.here).light(on: .now, calendar: Texts.calendar), down > .now { sunset = down }
        let last = s.last.flatMap { Catalog.shared?.species($0.species, language: Lang.shared.code)?.name }
        return ActivityContent(state: .init(species: Set(s.map(\.species)).count, birds: s.reduce(0) { $0 + $1.count }, last: last, sunset: sunset), staleDate: .now + 8 * 3600)
    }
    static func start(_ m: Model) {
        m.change { $0.outing = Outing(start: .now, place: $0.country) }
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let o = m.state.outing else { return }
        _ = try? Activity.request(attributes: OutingAttributes(place: Lang.shared.country(o.place), start: o.start), content: content(m))
    }
    static func update(_ m: Model) { let c = content(m); Task { for a in Activity<OutingAttributes>.activities { await a.update(c) } } }
    static func stop(_ m: Model) {
        let c = content(m)
        m.change { $0.outing = nil }
        Task { for a in Activity<OutingAttributes>.activities { await a.end(c, dismissalPolicy: .immediate) } }
    }
}

struct JournalView: View {
    @Environment(Model.self) private var model
    @State private var names: [Int: String] = [:]
    @State private var file: URL?

    var body: some View {
        let state = model.state, days = Dictionary(grouping: state.sightings) { Calendar.current.startOfDay(for: $0.date) }.sorted { $0.key > $1.key }
        Page(title: L("Journal"), habitat: .maquis) {
            VStack(alignment: .leading, spacing: 12) {
                if let o = state.outing {
                    FlexRow { Label(L("Outing"), systemImage: "figure.walk").font(.headline); Spacer(minLength: 0); Text(o.start > Model.now ? o.start : o.start + Date.now.timeIntervalSince(Model.now), style: .timer).font(.title3.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: 130, alignment: .trailing).multilineTextAlignment(.trailing) }
                    Text(L("Species: \(Texts.number(Set(state.outingSightings.map(\.species)).count))")).accessibilityIdentifier("outing-species")
                    Button { Outings.stop(model) } label: { Label(L("End the outing"), systemImage: "stop.fill") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("outing-stop")
                } else {
                    Text(L("Going out? Start an outing to count birds on your Lock Screen.")).font(.subheadline)
                    Button { Outings.start(model) } label: { Label(L("Start an outing"), systemImage: "figure.walk") }.buttonStyle(GlassButtonStyle(prominent: true)).accessibilityIdentifier("outing-start")
                }
            }
            .glassCard()
            FlexRow {
                number(state.lifeList.count, L("Life list")).accessibilityIdentifier("life-list")
                number(Set(state.sightings.map(\.country)).count, L("Countries"))
                NavigationLink(value: Route.list(.init(ids: Array(state.favourites)), L("Favourites"))) { number(state.favourites.count, L("Favourites")) }.buttonStyle(.plain)
            }
            if state.sightings.isEmpty { Text(L("No birds yet. Open a bird and tap “I saw this bird”.")).font(.subheadline).glassCard().accessibilityIdentifier("journal-empty") }
            ForEach(days, id: \.key) { day, list in
                VStack(alignment: .leading, spacing: 10) {
                    Text(Texts.day(day)).font(.headline)
                    ForEach(list.sorted { $0.date > $1.date }) { s in
                        HStack(spacing: 12) {
                            NavigationLink(value: Route.bird(s.species)) {
                                HStack(spacing: 12) {
                                    PhotoView(id: s.species).frame(width: 48, height: 48).clipShape(.rect(cornerRadius: 12, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) { Text(names[s.species] ?? s.scientific).font(.subheadline.bold()); Text(verbatim: "\(Texts.time(s.date)) · \(Lang.shared.country(s.country))").font(.caption).foregroundStyle(Color.soft) }
                                    Spacer(minLength: 0)
                                    Text(verbatim: "× \(Texts.number(s.count))").font(.headline)
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            Button(role: .destructive) { model.change { $0.sightings.removeAll { $0.id == s.id } }; Outings.update(model) } label: { Image(systemName: "trash").frame(width: 44, height: 44) }.accessibilityLabel(L("Delete")).accessibilityIdentifier("delete-sighting")
                        }
                    }
                }
                .glassCard()
            }
            if let file, !state.sightings.isEmpty { ShareLink(item: file) { Label(L("Export as a table (CSV)"), systemImage: "square.and.arrow.up") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("export") }
            Text(L("Your journal stays on your devices. Nobody else can read it unless you share it.")).font(.caption).foregroundStyle(Color.soft)
        }
        .task(id: "\(Lang.shared.code)-\(state.sightings.count)-\(state.sightings.last?.count ?? 0)") {
            let ids = Array(state.lifeList), l = Lang.shared.code
            let found = await Task.detached { Catalog.shared?.species(.init(ids: ids), language: l) ?? [] }.value
            names = Dictionary(found.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
            let url = URL.temporaryDirectory.appending(path: "Meltemi-Birds.csv"), text = state.csv { names[$0.species] ?? "" }
            try? Data(("\u{FEFF}" + text).utf8).write(to: url, options: [.atomic, .completeFileProtection]); file = url
        }
    }
    private func number(_ n: Int, _ title: String) -> some View {
        VStack(spacing: 4) { Text(verbatim: Texts.number(n)).font(.system(.title, design: .serif).weight(.semibold)); Text(title).font(.caption).foregroundStyle(Color.soft).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center) }
            .frame(maxWidth: .infinity).glassCard(padding: 12, radius: 20).accessibilityElement(children: .combine)
    }
}
