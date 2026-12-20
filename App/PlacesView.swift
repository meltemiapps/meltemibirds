// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

/// A map drawn on the device from public domain outlines. No map server is asked.
struct WorldMap: View {
    let tiers: [String: Presence.Tier]
    let spots: [Hotspot]
    /// A country to zoom to, or nil for the whole world.
    let focus: Position?
    var body: some View {
        Canvas { g, size in
            let span = focus == nil ? 360.0 : 34.0, midX = focus?.longitude ?? 10, midY = focus?.latitude ?? 18
            let squeeze = focus == nil ? 1.0 : cos(midY * .pi / 180), k = focus == nil ? min(size.width / 360, size.height / 142) : size.width / (span * squeeze)
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: size.width / 2 + (x - midX) * k * squeeze, y: size.height / 2 - (y - midY) * k) }
            for c in World.countries {
                var path = Path()
                for r in c.rings {
                    for i in stride(from: 0, to: r.count - 1, by: 2) { let p = point(Double(r[i]) / 100, Double(r[i + 1]) / 100); if i == 0 { path.move(to: p) } else { path.addLine(to: p) } }
                    path.closeSubpath()
                }
                let color: Color = switch tiers[c.id] { case .common: .maquis; case .regular: .maquis.opacity(0.6); case .rare: .coast.opacity(0.45); case nil: .white.opacity(0.14) }
                g.fill(path, with: .color(color)); g.stroke(path, with: .color(.trench.opacity(0.6)), lineWidth: 0.4)
            }
            for s in spots {
                let p = point(s.longitude, s.latitude), dot = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                g.fill(dot, with: .color(.maquis)); g.stroke(dot, with: .color(.white), lineWidth: 1.5)
            }
        }
        .background(Color.trench.opacity(0.35)).clipShape(.rect(cornerRadius: 18, style: .continuous))
        .accessibilityElement().accessibilityLabel(L("Map"))
    }
}

struct PlacesView: View {
    @Environment(Model.self) private var model
    @State private var choosing = false
    @State private var count = 0

    var body: some View {
        let state = model.state, here = Library.hotspots(in: state.country), near = Library.nearest(to: state.here).filter { h in !here.contains(h) }
        Page(title: L("Places"), habitat: here.first?.habitat ?? .coast) {
            Button { choosing = true } label: { Label(Lang.shared.country(state.country), systemImage: "globe.europe.africa.fill") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("places-country")
            VStack(alignment: .leading, spacing: 12) {
                WorldMap(tiers: [state.country: .regular], spots: Library.hotspots, focus: state.here).frame(height: 240)
                NavigationLink(value: Route.list(.init(country: state.country), Lang.shared.country(state.country))) { Label(L("Species: \(Texts.number(count))"), systemImage: "bird.fill") }.font(.headline).accessibilityIdentifier("country-species")
            }
            .glassCard()
            if !here.isEmpty { spots(L("Good places in this country"), here) }
            if !near.isEmpty { spots(L("Nearest good places"), near) }
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Habitats")).font(.headline)
                ForEach(Habitat.allCases, id: \.self) { h in
                    NavigationLink(value: Route.habitat(h)) {
                        HStack { Image(systemName: h.symbol).foregroundStyle(Color.maquis).frame(width: 30); Text(Texts.habitat(h)); Spacer(); Image(systemName: "chevron.forward").foregroundStyle(Color.soft) }.frame(minHeight: 32).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("habitat-\(h.rawValue)")
                }
            }
            .glassCard()
            GoodHabits()
        }
        .task(id: state.country) { let c = state.country; count = await Task.detached { Catalog.shared?.count(in: c) ?? 0 }.value }
        .sheet(isPresented: $choosing) { PlacePicker() }
    }
    private func spots(_ title: String, _ list: [Hotspot]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            ForEach(list) { h in
                NavigationLink(value: Route.spot(h)) {
                    HStack(spacing: 12) {
                        Image(systemName: h.habitat.symbol).foregroundStyle(Color.maquis).frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(h.title(Lang.shared.code)).font(.subheadline.bold()).multilineTextAlignment(.leading)
                            Text(verbatim: "\(Lang.shared.country(h.country)) · \(h.months.map(Texts.shortMonth).joined(separator: ", "))").font(.caption).foregroundStyle(Color.soft).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        if h.months.contains(model.month) { Text(L("Good now")).font(.caption2.bold()).padding(.horizontal, 8).padding(.vertical, 4).background(Color.maquis, in: .capsule).foregroundStyle(Color.trench) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityIdentifier("spot-\(h.id)")
            }
        }
        .glassCard()
    }
}

struct GoodHabits: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L("Good habits"), systemImage: "heart.fill").font(.headline).foregroundStyle(Color.maquis)
            ForEach([L("Keep your distance. If a bird changes what it is doing, you are too close."), L("Never share the exact place of a nest or of a rare breeding bird."), L("Do not play bird sounds outdoors in the nesting season. They exhaust the birds."), L("Found an injured bird? Keep it dark, warm and quiet, do not feed it, and call a wildlife rescue centre."), L("Tell someone where you go, check the weather and respect protected areas.")], id: \.self) { t in
                Label { Text(t).font(.subheadline) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.maquis) }
            }
        }
        .glassCard()
    }
}

struct SpotView: View {
    let spot: Hotspot
    @Environment(Model.self) private var model
    @State private var birds: [Species] = []
    var body: some View {
        Page(title: spot.title(Lang.shared.code), habitat: spot.habitat) {
            VStack(alignment: .leading, spacing: 10) {
                WorldMap(tiers: [spot.country: .regular], spots: [spot], focus: spot.position).frame(height: 200)
                Text(spot.title(Lang.shared.code)).font(.system(.title2, design: .serif).weight(.semibold))
                Label(Texts.habitat(spot.habitat), systemImage: spot.habitat.symbol).font(.subheadline)
                Text(Texts.advice(spot.habitat)).font(.subheadline).foregroundStyle(Color.soft)
                Text(L("Best months")).font(.headline)
                MonthBars(levels: (1...12).map { spot.months.contains($0) ? 3 : 0 }, month: model.month)
                if let u = URL(string: "https://maps.apple.com/?ll=\(spot.latitude),\(spot.longitude)&q=\(spot.name["en"]?.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")") { Link(destination: u) { Label(L("Open in Maps"), systemImage: "arrow.triangle.turn.up.right.diamond.fill") }.font(.subheadline.bold()) }
            }
            .glassCard()
            BirdStack(title: L("Birds to look for"), birds: birds)
            GoodHabits()
        }
        .task(id: Lang.shared.code) { let ids = spot.birds, l = Lang.shared.code; birds = await Task.detached { Catalog.shared?.species(.init(ids: ids), language: l) ?? [] }.value }
    }
}

struct BirdStack: View {
    let title: String
    let birds: [Species]
    var body: some View {
        if !birds.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.headline)
                ForEach(birds) { s in NavigationLink(value: Route.bird(s.id)) { BirdRow(bird: s).contentShape(.rect) }.buttonStyle(.plain) }
            }
            .glassCard()
        }
    }
}

struct HabitatView: View {
    let habitat: Habitat
    @Environment(Model.self) private var model
    @State private var birds: [Species] = []
    var body: some View {
        Page(title: Texts.habitat(habitat), habitat: habitat) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: habitat.symbol).font(.largeTitle).foregroundStyle(Color.maquis)
                Text(Texts.advice(habitat))
            }
            .glassCard()
            BirdStack(title: Lang.shared.country(model.state.country), birds: birds)
            NavigationLink(value: Route.list(.init(habitat: habitat), Texts.habitat(habitat))) { Label(L("All birds of this habitat"), systemImage: "list.bullet") }.buttonStyle(GlassButtonStyle())
            Text(L("The habitat is the typical one of each bird family. Single species can differ.")).font(.caption).foregroundStyle(Color.soft)
        }
        .task(id: "\(Lang.shared.code)-\(model.state.country)") { let f = Catalog.Filter(habitat: habitat, country: model.state.country), l = Lang.shared.code; birds = await Task.detached { Catalog.shared?.species(f, language: l, limit: 8) ?? [] }.value }
    }
}
