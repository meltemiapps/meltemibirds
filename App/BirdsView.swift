// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

struct BirdsView: View {
    @Environment(Model.self) private var model
    @Environment(\.dynamicTypeSize) private var size
    @State private var search = ""
    @State private var counts: [BirdGroup: Int] = [:]

    var body: some View {
        Group {
            if search.trimmingCharacters(in: .whitespaces).isEmpty { groups } else { BirdList(filter: .init(search: search), title: L("Birds")) }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(L("Name in any spelling, or scientific name"))).autocorrectionDisabled()
        .task { counts = await Task.detached { Catalog.shared?.counts() ?? [:] }.value }
    }
    private var groups: some View {
        Page(title: L("Birds"), habitat: .forest) {
            Text(L("\(Texts.number(counts.values.reduce(0, +))) species of the world, offline")).font(.subheadline).foregroundStyle(Color.soft).accessibilityIdentifier("species-count")
            FlexRow {
                NavigationLink(value: Route.list(.init(country: model.state.country), Lang.shared.country(model.state.country))) { Label(Lang.shared.country(model.state.country), systemImage: "mappin.and.ellipse") }.accessibilityIdentifier("birds-of-country")
                NavigationLink(value: Route.list(.init(ids: Library.featured.map(\.id)), L("Birds with stories"))) { Label(L("Birds with stories"), systemImage: "book.fill") }.accessibilityIdentifier("birds-with-stories")
            }
            .buttonStyle(GlassButtonStyle())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: size.isAccessibilitySize ? 300 : 160), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(BirdGroup.allCases, id: \.self) { g in
                    NavigationLink(value: Route.list(.init(group: g), Texts.group(g))) {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: Texts.symbol(g)).font(.title3).foregroundStyle(Color.maquis)
                            Text(Texts.group(g)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                            Text(verbatim: Texts.number(counts[g] ?? 0)).font(.caption).foregroundStyle(Color.soft)
                        }
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading).glassCard(padding: 14, radius: 22)
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("group-\(g.rawValue)")
                }
            }
        }
    }
}

struct BirdList: View {
    @Environment(Model.self) private var model
    @State var filter: Catalog.Filter
    let title: String
    @State private var birds: [Species]?
    private let fixed: Catalog.Filter
    init(filter: Catalog.Filter, title: String) { _filter = State(initialValue: filter); fixed = filter; self.title = title }

    var body: some View {
        List {
            if let birds {
                Text(L("Species: \(Texts.number(birds.count))")).font(.footnote).foregroundStyle(Color.soft).listRowBackground(Color.clear).accessibilityIdentifier("list-count")
                ForEach(birds) { s in NavigationLink(value: Route.bird(s.id)) { BirdRow(bird: s, seen: model.state.lifeList.contains(s.id)) }.listRowBackground(Color.clear).accessibilityIdentifier("bird-\(s.id)") }
                if birds.isEmpty { Text(L("No birds found. Try fewer filters.")).listRowBackground(Color.clear) }
            } else { ProgressView().tint(.white).listRowBackground(Color.clear) }
        }
        .listStyle(.plain).scrollContentBackground(.hidden).foregroundStyle(.white).background { AegeanBackground(habitat: filter.habitat ?? .coast) }
        .navigationTitle(Text(verbatim: title)).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Toggle(L("Recorded in \(Lang.shared.country(model.state.country))"), isOn: Binding(get: { filter.country != nil }, set: { filter.country = $0 ? model.state.country : nil; if !$0 { filter.month = nil } }))
                    Toggle(L("Present this month"), isOn: Binding(get: { filter.month != nil }, set: { filter.month = $0 ? model.month : nil; if $0 { filter.country = filter.country ?? model.state.country } }))
                    Toggle(L("Threatened species"), isOn: $filter.threatened)
                    Picker(L("Habitat"), selection: $filter.habitat) { Text(L("Any habitat")).tag(Habitat?.none); ForEach(Habitat.allCases, id: \.self) { Text(Texts.habitat($0)).tag(Optional($0)) } }.pickerStyle(.menu)
                } label: { Label(L("Filters"), systemImage: "line.3.horizontal.decrease.circle") }.accessibilityIdentifier("filters")
            }
        }
        .onChange(of: fixed) { _, new in filter.search = new.search }
        .task(id: Key(filter: filter, language: Lang.shared.code)) {
            if !filter.search.isEmpty { try? await Task.sleep(for: .milliseconds(180)); if Task.isCancelled { return } }
            let f = filter, l = Lang.shared.code
            let found = await Task.detached { Catalog.shared?.species(f, language: l, limit: f.search.isEmpty ? 12_000 : 300) ?? [] }.value
            if !Task.isCancelled { birds = found }
        }
    }
    private struct Key: Equatable { let filter: Catalog.Filter; let language: String }
}

struct BirdRow: View {
    let bird: Species
    var seen = false
    var body: some View {
        HStack(spacing: 14) {
            PhotoView(id: bird.id, habitat: bird.habitat).frame(width: 64, height: 64).clipShape(.rect(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(bird.name).font(.headline)
                Text(verbatim: bird.scientific).font(.subheadline.italic()).foregroundStyle(Color.soft)
                HStack(spacing: 8) {
                    Image(systemName: bird.habitat.symbol).foregroundStyle(Color.maquis)
                    if bird.hasSound { Image(systemName: "speaker.wave.2.fill") }
                    if bird.hasVideo { Image(systemName: "play.rectangle.fill") }
                    if let s = bird.status, [.VU, .EN, .CR, .EW, .EX].contains(s) { Text(Texts.status(s)) }
                }
                .font(.caption2).foregroundStyle(Color.soft)
            }
            Spacer(minLength: 0)
            if seen { Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.maquis).accessibilityLabel(L("In your life list")) }
        }
        .padding(.vertical, 2).accessibilityElement(children: .combine)
    }
}
