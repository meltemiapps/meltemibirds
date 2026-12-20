// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

@main
struct MeltemiBirdsApp: App {
    @State private var model = Model(isPhone: true)
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView().environment(model).environment(\.locale, Lang.shared.locale)
                .preferredColorScheme(.dark).tint(.maquis)
                .task { model.start() }
                .onChange(of: phase, initial: true) { _, new in
                    guard new == .active else { return }
                    Lang.shared.reload()
                    Task { await model.refreshForecast() }
                }
        }
    }
}

enum Tab: String, CaseIterable, Identifiable {
    case today, birds, places, journal, settings
    var id: Self { self }
    @MainActor var title: String {
        switch self { case .today: L("Today"); case .birds: L("Birds"); case .places: L("Places"); case .journal: L("Journal"); case .settings: L("Settings") }
    }
    var symbol: String {
        switch self { case .today: "sun.horizon.fill"; case .birds: "bird.fill"; case .places: "map.fill"; case .journal: "book.closed.fill"; case .settings: "gearshape.fill" }
    }
}

/// Where a link inside the app leads.
enum Route: Hashable { case bird(Int), list(Catalog.Filter, String), spot(Hotspot), habitat(Habitat), privacy, license, sources }

/// Tabs on iPhone and in narrow iPad windows, a sidebar everywhere else.
struct RootView: View {
    @Environment(Model.self) private var model
    @Environment(\.horizontalSizeClass) private var width
    @State private var tab: Tab? = .today
    @State private var paths: [Tab: [Route]] = [:]

    var body: some View {
        Group {
            if width == .regular {
                NavigationSplitView {
                    List(Tab.allCases, selection: $tab) { s in
                        Label(s.title, systemImage: s.symbol).foregroundStyle(tab == s ? Color.trench : .white).tag(s).accessibilityIdentifier("go-\(s.rawValue)")
                    }
                    .navigationTitle(Text(verbatim: "Meltemi Birds"))
                    .safeAreaInset(edge: .bottom) { LogoView(size: 96).padding() }
                } detail: { stack(tab ?? .today).id(tab) }
            } else {
                TabView(selection: $tab) {
                    ForEach(Tab.allCases) { s in stack(s).tabItem { Label(s.title, systemImage: s.symbol) }.tag(Optional(s)) }
                }
            }
        }
        .alert(L("Your changes could not be saved."), isPresented: .constant(model.saveFailed)) { Button(L("Try again")) { model.save() } }
        .sheet(isPresented: Binding(get: { model.choosingPlace }, set: { model.choosingPlace = $0 })) { PlacePicker() }
        .onOpenURL(perform: open)
        .sensoryFeedback(.selection, trigger: tab) { _, _ in model.state.haptics }
    }

    /// meltemibirds://bird/123 or meltemibirds://journal
    private func open(_ url: URL) {
        guard url.scheme == "meltemibirds", let host = url.host() else { return }
        if host == "bird", let id = Int(url.lastPathComponent) { tab = .birds; paths[.birds] = [.bird(id)] } else if let t = Tab(rawValue: host) { tab = t; paths[t] = [] }
    }
    private func stack(_ s: Tab) -> some View {
        NavigationStack(path: Binding(get: { paths[s] ?? [] }, set: { paths[s] = $0 })) {
            page(s).navigationDestination(for: Route.self) { r in
                switch r {
                case .bird(let id): BirdView(id: id)
                case .list(let f, let title): BirdList(filter: f, title: title)
                case .spot(let h): SpotView(spot: h)
                case .habitat(let h): HabitatView(habitat: h)
                case .privacy: PrivacyView()
                case .license: LicenseView()
                case .sources: SourcesView()
                }
            }
        }
    }
    @ViewBuilder private func page(_ s: Tab) -> some View {
        switch s { case .today: TodayView(); case .birds: BirdsView(); case .places: PlacesView(); case .journal: JournalView(); case .settings: SettingsView() }
    }
}

/// A scrolling column of glass cards over the water.
struct Page<Content: View>: View {
    let title: String
    var habitat = Habitat.coast
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(spacing: 16) { content }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: 820).frame(maxWidth: .infinity)
        }
        .foregroundStyle(.white)
        .background { AegeanBackground(habitat: habitat) }
        .navigationTitle(Text(verbatim: title)).navigationBarTitleDisplayMode(.inline)
    }
}

/// Side by side, or one under the other at the accessibility text sizes.
struct FlexRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View {
        if size.isAccessibilitySize { VStack(alignment: .leading, spacing: spacing) { content }.frame(maxWidth: .infinity, alignment: .leading) } else { HStack(spacing: spacing) { content } }
    }
}
