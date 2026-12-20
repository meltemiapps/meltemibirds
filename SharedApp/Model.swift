// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation
import MeltemiCore
import Observation
import WidgetKit

/// The app's data and every change to it. The iPhone, iPad and Apple Watch apps all use this one.
@MainActor @Observable
final class Model {
    static let isUITest = ProcessInfo.processInfo.arguments.contains("-uitest")
    enum ForecastStatus { case idle, loading, failed }

    private(set) var state: AppState
    /// The country list is shown from the root, so every page opens the same one.
    var choosingPlace = false
    private(set) var saveFailed = false
    private(set) var forecastStatus = ForecastStatus.idle
    @ObservationIgnored private let store: Store
    @ObservationIgnored private let client: ForecastClient
    @ObservationIgnored private var sync: Sync?
    @ObservationIgnored private let isPhone: Bool

    init(isPhone: Bool, client: ForecastClient = ForecastClient()) {
        self.isPhone = isPhone; self.client = client
        var store = AppGroup.store
        if Self.isUITest {
            // UI tests start from a clean folder of their own and never touch real data.
            store = Store(folder: URL.temporaryDirectory.appending(path: "uitest"))
            try? FileManager.default.removeItem(at: store.folder)
            Lang.shared.choice = nil; Lang.shared.fallback = "en"
        }
        self.store = store
        state = store.load()
        if Self.isUITest { state.move(to: "GR") }
        if ProcessInfo.processInfo.arguments.contains("-demo") { state = .demo(now: Self.now) }
    }

    /// The current time, or the one a test or a screenshot asks for with -now 2026-05-24T06:00:00Z.
    nonisolated static var now: Date {
        guard let s = UserDefaults.standard.string(forKey: "now"), let d = ISO8601DateFormatter().date(from: s) else { return .now }
        return d
    }
    var month: Int { Calendar.current.component(.month, from: Self.now) }

    func start() {
        guard !Self.isUITest, sync == nil else { return }
        sync = Sync(received: { [weak self] in self?.receive($0) }, ready: { [weak self] in self?.send() })
    }

    func change(_ edit: (inout AppState) -> Void) {
        var new = state
        edit(&new)
        guard new != state else { return }
        state = new; save(); send()
        WidgetCenter.shared.reloadAllTimelines()
    }
    func save() { do { try store.save(state); saveFailed = false } catch { saveFailed = true } }
    func languageChanged() { send(); WidgetCenter.shared.reloadAllTimelines() }
    func log(_ id: Int, _ scientific: String) { change { $0.record(Sighting(species: id, scientific: scientific, date: .now, country: $0.country)) } }

    /// Does nothing unless the person turned the forecast on. Asks at most once every two hours for the same place.
    func refreshForecast(force: Bool = false) async {
        guard state.usesForecast, forecastStatus != .loading, !Self.isUITest else { return }
        if !force, let d = state.forecastDate, abs(d.timeIntervalSinceNow) < 7200 { return }
        forecastStatus = .loading
        let here = state.here
        do {
            let days = try await client.days(for: here, calendar: .current)
            // The person may have chosen another place or turned the forecast off in the meantime.
            if state.here == here && state.usesForecast { change { $0.forecast = days; $0.forecastDate = .now } }
            forecastStatus = .idle
        } catch { forecastStatus = .failed }
    }

    // MARK: Apple Watch
    private func send() { sync?.send(.init(state: state, language: Lang.shared.choice)) }
    private func receive(_ p: Sync.Payload) {
        if isPhone {
            // The watch only adds birds it logged. Everything else is decided on the iPhone.
            let new = p.state.sightings.filter { s in !known.contains(s.id) && !state.sightings.contains { $0.id == s.id } }
            if !new.isEmpty { change { $0.merge(new) } }
            known.formUnion(p.state.sightings.map(\.id))
        } else {
            let mine = state.sightings.filter { s in !known.contains(s.id) && !p.state.sightings.contains { $0.id == s.id } }
            Lang.shared.choice = p.language
            state = p.state; state.merge(mine)
            known.formUnion(p.state.sightings.map(\.id))
            save(); if !mine.isEmpty { send() }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
    /// Sightings both devices have seen already, so that one deleted on the iPhone does not come back.
    @ObservationIgnored private var known: Set<UUID> {
        get { Set((AppGroup.defaults.stringArray(forKey: "known") ?? []).compactMap(UUID.init)) }
        set { AppGroup.defaults.set(newValue.map(\.uuidString), forKey: "known") }
    }
}

extension AppState {
    /// Sample content for tests and screenshots.
    static func demo(now: Date) -> AppState {
        var s = AppState(country: "GR"); s.position = Position(latitude: 37.98, longitude: 23.73)
        for (i, f) in Library.featured.prefix(6).enumerated() { s.sightings.append(Sighting(species: f.id, scientific: f.scientific, date: now - Double(i) * 1500 - 300, count: i % 3 + 1, country: "GR")) }
        s.outing = Outing(start: now - 4200, place: "GR")
        s.favourites = Set(Library.featured.prefix(3).map(\.id))
        return s
    }
}
