// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

/// Everything the app knows about one bird.
struct BirdView: View {
    let id: Int
    @Environment(Model.self) private var model
    @State private var details: Details?
    @State private var sound = SoundPlayer()
    @State private var logged = 0

    struct Details: Sendable {
        var bird: Species, family = "", article: Catalog.Article?, presence: Presence?, countries: [String: Presence.Tier] = [:], names: [String: String] = [:], relatives: [Species] = [], credits: [Credit] = []
    }

    var body: some View {
        Page(title: details?.bird.name ?? "", habitat: details?.bird.habitat ?? .coast) {
            if let d = details { content(d) } else { ProgressView().tint(.white).padding(40) }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let on = model.state.favourites.contains(id)
                Button { model.change { if on { $0.favourites.remove(id) } else { $0.favourites.insert(id) } } } label: { Label(L("Favourite"), systemImage: on ? "star.fill" : "star") }.accessibilityIdentifier("favourite")
            }
        }
        .sensoryFeedback(.success, trigger: logged) { _, _ in model.state.haptics }
        .onDisappear { sound.stop() }
        .task(id: "\(id)-\(Lang.shared.code)-\(model.state.country)") {
            let id = id, l = Lang.shared.code, c = model.state.country
            details = await Task.detached {
                guard let k = Catalog.shared, let b = k.species(id, language: l) else { return nil }
                return Details(bird: b, family: k.family(b.family, language: l), article: k.article(id, language: l), presence: k.presence(id, in: c), countries: k.countries(id), names: k.names(id), relatives: k.relatives(of: b, language: l), credits: k.credits(id))
            }.value
        }
    }

    @ViewBuilder private func content(_ d: Details) -> some View {
        let b = d.bird, story = Library.story(id)
        VStack(alignment: .leading, spacing: 0) {
            PhotoView(id: id, habitat: b.habitat, pixels: 1200).frame(height: 300)
            VStack(alignment: .leading, spacing: 8) {
                Text(b.name).font(.system(.largeTitle, design: .serif).weight(.semibold)).accessibilityAddTraits(.isHeader).accessibilityIdentifier("bird-name")
                Text(verbatim: b.scientific).font(.title3.italic()).foregroundStyle(Color.maquis)
                if let p = d.credits.first(where: { $0.kind == .photo }) { Text(verbatim: "© \(p.author) · \(p.license)").font(.caption2).foregroundStyle(Color.soft).lineLimit(2) }
            }
            .padding(16)
        }
        .clipShape(.rect(cornerRadius: 26, style: .continuous)).glassCard(padding: 0)

        Button { model.log(id, b.scientific); logged += 1; Outings.update(model) } label: { Label(model.state.lifeList.contains(id) ? L("Seen again") : L("I saw this bird"), systemImage: "checkmark.seal.fill") }.buttonStyle(GlassButtonStyle(prominent: true)).accessibilityIdentifier("log")

        if let url = Catalog.shared?.sound(id) {
            Button { sound.toggle(url) } label: { Label(sound.isPlaying ? L("Stop") : L("Hear its voice"), systemImage: sound.isPlaying ? "stop.fill" : "speaker.wave.2.fill") }.buttonStyle(GlassButtonStyle()).accessibilityIdentifier("sound")
        }
        if let story {
            VStack(alignment: .leading, spacing: 10) {
                Label(L("Story and history"), systemImage: "book.fill").font(.headline).foregroundStyle(Color.maquis)
                Text(story.text(Lang.shared.code)).font(.system(.body, design: .serif)).lineSpacing(5).accessibilityIdentifier("story")
                if story.story[Lang.shared.code] == nil { Text(L("This text is not in your language yet, so it is shown in English.")).font(.caption).foregroundStyle(Color.soft) }
            }
            .glassCard()
        }
        if let url = Catalog.shared?.video(id) { VideoCard(url: url).glassCard(padding: 10) }
        if let a = d.article {
            VStack(alignment: .leading, spacing: 10) {
                Label(L("About this bird"), systemImage: "text.book.closed.fill").font(.headline).foregroundStyle(Color.maquis)
                Text(verbatim: a.body).font(.system(.body, design: .serif)).lineSpacing(4)
                if a.language != Languages.data(Lang.shared.code) { Text(L("This text is not in your language yet, so it is shown in English.")).font(.caption).foregroundStyle(Color.soft) }
                if let u = link(a) { Link(destination: u) { Text(L("From Wikipedia, CC BY-SA 4.0, shortened")) }.font(.caption) }
            }
            .glassCard()
        }
        VStack(alignment: .leading, spacing: 12) {
            Label(L("Where and when"), systemImage: "map.fill").font(.headline).foregroundStyle(Color.maquis)
            WorldMap(tiers: d.countries, spots: [], focus: nil).frame(height: 170)
            if let p = d.presence {
                Text(verbatim: "\(Lang.shared.country(model.state.country)): \(Texts.tier(p.tier))").font(.subheadline.bold()).accessibilityIdentifier("presence")
                if p.months.contains(where: { $0 > 0 }) {
                MonthBars(levels: p.months, month: model.month).accessibilityElement().accessibilityLabel(L("Months when it is recorded"))
                    .accessibilityValue(ListFormatter.localizedString(byJoining: (1...12).filter { p.level($0) >= 2 }.map(Texts.month)))
                }
            } else { Text(L("No open records in \(Lang.shared.country(model.state.country)).")).font(.subheadline) }
            NavigationLink(value: Route.habitat(b.habitat)) { Label(Texts.habitat(b.habitat), systemImage: b.habitat.symbol) }.font(.subheadline.bold())
            Text(Texts.advice(b.habitat)).font(.subheadline).foregroundStyle(Color.soft)
        }
        .glassCard()
        VStack(alignment: .leading, spacing: 10) {
            Label(L("Family and status"), systemImage: "point.3.connected.trianglepath.dotted").font(.headline).foregroundStyle(Color.maquis)
            fact(L("Group"), Texts.group(b.group)); fact(L("Order"), b.order); fact(L("Family"), d.family == b.family ? b.family : "\(d.family) (\(b.family))")
            if let a = b.author { fact(L("First described by"), a) }
            if let s = b.status { fact(L("Conservation status"), Texts.status(s)) }
        }
        .glassCard()
        if !d.relatives.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label(L("Related birds"), systemImage: "bird.fill").font(.headline).foregroundStyle(Color.maquis)
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 12) {
                        ForEach(d.relatives) { s in
                            NavigationLink(value: Route.bird(s.id)) {
                                VStack(alignment: .leading, spacing: 6) {
                                    PhotoView(id: s.id, habitat: s.habitat, pixels: 360).frame(width: 110, height: 90).clipShape(.rect(cornerRadius: 14, style: .continuous))
                                    Text(s.name).font(.caption.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading).frame(width: 110, alignment: .topLeading)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden).frame(minHeight: 134)
            }
            .glassCard()
        }
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Languages.supported.filter { d.names[Languages.data($0)] != nil }, id: \.self) { l in fact(Lang.ownName(l), d.names[Languages.data(l)] ?? "") }
            }
            .padding(.top, 8)
        } label: { Label(L("Names in other languages"), systemImage: "character.bubble.fill").font(.headline) }.glassCard()
        if !d.credits.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(L("Credits")).font(.headline)
                ForEach(d.credits, id: \.self) { c in
                    let text = "\(c.kind == .photo ? L("Photo") : c.kind == .sound ? L("Sound") : L("Video")): \(c.author), \(c.license), Wikimedia Commons"
                    if let u = URL(string: c.page) { Link(destination: u) { Text(verbatim: text).multilineTextAlignment(.leading) } } else { Text(verbatim: text) }
                }
                .font(.caption)
                Text(L("Photos, sounds and videos were resized or shortened for this app.")).font(.caption2).foregroundStyle(Color.soft)
            }
            .glassCard()
        }
    }
    private func link(_ a: Catalog.Article) -> URL? {
        a.title.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .alphanumerics).flatMap { URL(string: "https://\(a.language == "nb" ? "no" : a.language).wikipedia.org/wiki/\($0)") }
    }
    private func fact(_ name: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) { Text(name).foregroundStyle(Color.soft); Spacer(minLength: 16); Text(value).multilineTextAlignment(.trailing) }
            VStack(alignment: .leading, spacing: 1) { Text(name).font(.caption).foregroundStyle(Color.soft); Text(value) }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.subheadline)
    }
}
