// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

struct TodayView: View {
    @Environment(Model.self) private var model
    @State private var choosing = false
    @State private var around: [Species] = []

    var body: some View {
        let now = Model.now, state = model.state, bird = Library.birdOfTheDay(now, country: state.country), sun = SunClock(state.here)
        Page(title: "Meltemi Birds", habitat: bird?.habitat ?? .coast) {
            Button { choosing = true } label: { Label(Lang.shared.country(state.country), systemImage: state.position == nil ? "globe.europe.africa.fill" : "location.fill") }
                .buttonStyle(GlassButtonStyle()).accessibilityIdentifier("choose-place")
            if let bird { BirdOfTheDayCard(bird: bird) }
            LightCard(sun: sun, now: now)
            WeatherCard(now: now)
            if !around.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Around you this month")).font(.headline)
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 12) {
                            ForEach(around) { s in
                                NavigationLink(value: Route.bird(s.id)) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        PhotoView(id: s.id, habitat: s.habitat, pixels: 400).frame(width: 132, height: 110).clipShape(.rect(cornerRadius: 16, style: .continuous))
                                        Text(s.name).font(.footnote.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading).frame(width: 132, alignment: .topLeading)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.hidden).frame(minHeight: 156)
                    NavigationLink(value: Route.list(.init(country: state.country, month: model.month), L("Around you this month"))) { Label(L("See all"), systemImage: "list.bullet") }.font(.subheadline.bold()).foregroundStyle(Color.maquis).accessibilityIdentifier("see-all")
                }
                .glassCard()
            }
            Label { Text(Texts.season(model.month, south: state.here.latitude < 0)).font(.subheadline) } icon: { Image(systemName: "calendar").foregroundStyle(Color.maquis) }.glassCard()
        }
        .task(id: "\(state.country)-\(Lang.shared.code)") {
            let f = Catalog.Filter(country: state.country, month: model.month), l = Lang.shared.code
            around = await Task.detached { Catalog.shared?.species(f, language: l, limit: 16) ?? [] }.value
        }
        .sheet(isPresented: $choosing) { PlacePicker() }
    }
}

struct BirdOfTheDayCard: View {
    let bird: Featured
    var body: some View {
        NavigationLink(value: Route.bird(bird.id)) {
            VStack(alignment: .leading, spacing: 0) {
                PhotoView(id: bird.id, habitat: bird.habitat, pixels: 1000).frame(height: 240)
                    .overlay(alignment: .topLeading) { Label(L("Bird of the day"), systemImage: "sparkles").font(.caption.bold()).padding(.horizontal, 12).padding(.vertical, 7).background(.ultraThinMaterial, in: .capsule).padding(12) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(bird.name(Lang.shared.code)).font(.system(.title2, design: .serif).weight(.semibold)).accessibilityIdentifier("bird-of-the-day")
                    Text(verbatim: bird.scientific).font(.subheadline.italic()).foregroundStyle(Color.maquis)
                    Text(bird.text(Lang.shared.code)).font(.subheadline).foregroundStyle(Color.soft).lineLimit(3).multilineTextAlignment(.leading)
                }
                .padding(16)
            }
            .clipShape(.rect(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain).glassCard(padding: 0)
    }
}

/// The next good hours, counted down, and what to do right now.
struct LightCard: View {
    let sun: SunClock
    let now: Date
    var body: some View {
        let moment = sun.moment(at: now, calendar: Texts.calendar)
        VStack(alignment: .leading, spacing: 10) {
            Label { Text(Texts.moment(moment)).font(.headline) } icon: { Image(systemName: Texts.symbol(moment)).foregroundStyle(Color.maquis) }
            Text(Texts.advice(moment)).font(.subheadline).foregroundStyle(Color.soft)
            if let w = sun.next(after: now, calendar: Texts.calendar) {
                Divider().overlay(.white.opacity(0.3))
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.start <= now ? L("Best light now") : L("Next best light")).font(.caption).foregroundStyle(Color.soft)
                        Text(Texts.range(w)).font(.title3.bold().monospacedDigit())
                    }
                    Spacer()
                    Image(systemName: Texts.symbol(w.moment)).font(.title2).foregroundStyle(Color.maquis)
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("best-light")
            }
        }
        .glassCard()
    }
}

struct WeatherCard: View {
    @Environment(Model.self) private var model
    let now: Date
    var body: some View {
        if model.state.usesForecast {
            VStack(alignment: .leading, spacing: 10) {
                if let w = model.state.weather(on: now) {
                    HStack {
                        Label(L("Weather for birdwatching"), systemImage: "cloud.sun.fill").font(.headline); Spacer()
                        Text(verbatim: "\(w.score)").font(.title2.bold()).foregroundStyle(Color.maquis)
                    }
                    Text(Texts.weather(w.advice)).font(.subheadline).foregroundStyle(Color.soft)
                    HStack(spacing: 18) { Label(L("\(w.beaufort) Beaufort"), systemImage: "wind"); Label { Text(verbatim: "\(Texts.degrees(w.low)) / \(Texts.degrees(w.high))") } icon: { Image(systemName: "thermometer.medium") } }.font(.footnote)
                } else if model.forecastStatus == .failed {
                    Text(L("The forecast did not arrive.")).font(.subheadline)
                    Button(L("Try again")) { Task { await model.refreshForecast(force: true) } }.buttonStyle(GlassButtonStyle())
                } else { ProgressView().tint(.white) }
                Text(L("Data from MET Norway, CC BY 4.0")).font(.caption2).foregroundStyle(Color.soft)
            }
            .glassCard()
        }
    }
}

/// Every country, with search. The position is read once and only on request.
struct PlacePicker: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var location = LocationService()
    var body: some View {
        let all = World.countries.map { ($0.id, Lang.shared.country($0.id)) }.sorted { $0.1.compare($1.1, locale: Lang.shared.locale) == .orderedAscending }
        let q = Languages.fold(search), shown = q.isEmpty ? all : all.filter { Languages.fold($0.1).contains(q) }
        NavigationStack {
            List {
                Section {
                    Button { location.find() } label: { Label(L("Use my location"), systemImage: "location.fill") }.accessibilityIdentifier("use-location")
                    Text(message).font(.footnote).foregroundStyle(Color.soft)
                }
                Section {
                    ForEach(shown, id: \.0) { code, name in
                        Button { model.change { $0.move(to: code) }; dismiss() } label: { HStack { Text(name); Spacer(); if code == model.state.country { Image(systemName: "checkmark") } } }.foregroundStyle(.white).accessibilityIdentifier("country-\(code)")
                    }
                }
            }
            .scrollContentBackground(.hidden).background { AegeanBackground() }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(L("Country")))
            .navigationTitle(L("Choose a place")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Close")) { dismiss() } } }
            .onChange(of: location.found) { _, p in
                guard let p else { return }
                model.change { $0.move(to: World.country(at: p) ?? $0.country, position: p) }; dismiss()
                Task { await model.refreshForecast(force: true) }
            }
        }
        .preferredColorScheme(.dark)
    }
    private var message: String {
        switch location.status {
        case .denied: L("Location is off for this app. You can turn it on in the Settings app, or pick a place below.")
        case .failed: L("Your location was not found. Pick a place below.")
        default: L("Read once, rounded to about a kilometre and kept on your devices.")
        }
    }
}
