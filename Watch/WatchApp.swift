// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

@main
struct MeltemiBirdsWatchApp: App {
    @State private var model = Model(isPhone: false)
    @State private var page = UserDefaults.standard.string(forKey: "page") ?? "today"
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                TabView(selection: $page) {
                    TodayPage().watchPage("today", .coast)
                    LightPage().watchPage("light", .sea)
                    LogPage().watchPage("log", .maquis)
                    JournalPage().watchPage("journal", .forest)
                }
                .tabViewStyle(.verticalPage)
                .navigationDestination(for: Int.self) { WatchBird(id: $0) }
            }
            .environment(model).environment(\.locale, Lang.shared.locale).tint(.maquis)
            .task { model.start() }
        }
    }
}

private extension View {
    func watchPage(_ tag: String, _ h: Habitat) -> some View { frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.white).containerBackground(for: .tabView) { h.gradient }.tag(tag) }
}

struct BundledPhoto: View {
    let id: Int
    var body: some View { if let d = Library.photo(id), let i = UIImage(data: d) { Image(uiImage: i).resizable().scaledToFill() } else { Habitat.coast.gradient.overlay { Image(systemName: "bird.fill") } } }
}

struct TodayPage: View {
    @Environment(Model.self) private var model
    var body: some View {
        if let b = Library.birdOfTheDay(Model.now, country: model.state.country) {
            NavigationLink(value: b.id) {
                VStack(spacing: 4) {
                    Color.clear.overlay { BundledPhoto(id: b.id) }.clipShape(.rect(cornerRadius: 18, style: .continuous))
                    Text(b.name(Lang.shared.code)).font(.headline).multilineTextAlignment(.center)
                    Text(verbatim: b.scientific).font(.caption2.italic()).foregroundStyle(Color.maquis)
                }
                .lineLimit(2).minimumScaleFactor(0.7)
            }
            .buttonStyle(.plain)
        }
    }
}

struct LightPage: View {
    @Environment(Model.self) private var model
    var body: some View {
        let sun = SunClock(model.state.here), now = Model.now, m = sun.moment(at: now, calendar: Texts.calendar)
        ScrollView {
            VStack(spacing: 6) {
                Image(systemName: Texts.symbol(m)).font(.title2).foregroundStyle(Color.maquis)
                Text(Texts.moment(m)).font(.headline)
                if let w = sun.next(after: now, calendar: Texts.calendar) { Text(w.start <= now ? L("Best light now") : L("Next best light")).font(.caption2).foregroundStyle(Color.soft); Text(Texts.range(w)).font(.body.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6) }
                Text(Texts.advice(m)).font(.caption).multilineTextAlignment(.center).foregroundStyle(Color.soft)
            }
        }
    }
}

/// Frequent birds of the country this month. One tap logs one bird.
struct LogPage: View {
    @Environment(Model.self) private var model
    @State private var birds: [Species] = []
    var body: some View {
        List {
            Section(L("I saw this bird")) {
                ForEach(birds) { s in
                    Button { model.log(s.id, s.scientific) } label: {
                        HStack { Text(s.name); Spacer(); let n = model.state.sightings.filter { $0.species == s.id && Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.count }; if n > 0 { Text(verbatim: "\(n)").bold().foregroundStyle(Color.maquis) } }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .sensoryFeedback(.success, trigger: model.state.sightings) { _, _ in model.state.haptics }
        .task(id: "\(model.state.country)-\(Lang.shared.code)") { let f = Catalog.Filter(country: model.state.country, month: model.month), l = Lang.shared.code; birds = await Task.detached { Catalog.shared?.species(f, language: l, limit: 30) ?? [] }.value }
    }
}

struct JournalPage: View {
    @Environment(Model.self) private var model
    var body: some View {
        VStack(spacing: 6) {
            LogoView(size: 44)
            Text(verbatim: Texts.number(model.state.lifeList.count)).font(.system(.largeTitle, design: .serif).weight(.semibold))
            Text(L("Life list")).font(.headline)
            Text(Lang.shared.country(model.state.country)).font(.caption).foregroundStyle(Color.soft)
        }
    }
}

struct WatchBird: View {
    let id: Int
    @Environment(Model.self) private var model
    var body: some View {
        let f = Library.story(id)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                BundledPhoto(id: id).frame(height: 100).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 16, style: .continuous))
                Text(f?.name(Lang.shared.code) ?? "").font(.headline)
                Text(f?.text(Lang.shared.code) ?? "").font(.footnote)
                if let f { Button { model.log(f.id, f.scientific) } label: { Label(L("I saw this bird"), systemImage: "checkmark.seal.fill") } }
            }
        }
        .containerBackground(Color.aegean.gradient, for: .navigation)
    }
}
