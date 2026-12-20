// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI
import WidgetKit

struct BirdEntry: TimelineEntry { let date: Date; let state: AppState; var bird: Featured? { Library.birdOfTheDay(date, country: state.country) } }

/// One entry for now and one for each change of the day: every midnight, and every time the best light begins or ends. Nothing is fetched here.
struct BirdProvider: TimelineProvider {
    func placeholder(in context: Context) -> BirdEntry { BirdEntry(date: .now, state: AppState(country: "GR")) }
    func getSnapshot(in context: Context, completion: @escaping (BirdEntry) -> Void) { completion(BirdEntry(date: .now, state: AppGroup.store.load())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<BirdEntry>) -> Void) {
        let state = AppGroup.store.load(), now = Date.now, c = Calendar.current, sun = SunClock(state.here)
        let days = (0...3).compactMap { c.date(byAdding: .day, value: $0, to: c.startOfDay(for: now)) }
        let times = days + days.flatMap { sun.windows(on: $0, calendar: c) }.flatMap { [$0.start, $0.end] }
        completion(Timeline(entries: ([now] + Set(times).filter { $0 > now }.sorted()).map { BirdEntry(date: $0, state: state) }, policy: .atEnd))
    }
}

/// The bundled photo, made small enough for a widget's memory.
struct FeaturedPhoto: View {
    let bird: Featured
    var body: some View {
        if let data = Library.photo(bird.id), let image = UIImage(data: data) { Image(uiImage: image).resizable().scaledToFill() } else { bird.habitat.gradient }
    }
}

struct BirdWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MeltemiBird", provider: BirdProvider()) { BirdWidgetView(entry: $0) }
            .configurationDisplayName("Bird of the day").description("A bird of your country for every day, with its story.")
            #if os(watchOS)
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
            #else
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
            #endif
    }
}

struct BirdWidgetView: View {
    let entry: BirdEntry
    @Environment(\.widgetFamily) private var family
    init(entry: BirdEntry) { self.entry = entry; Lang.shared.reload() }
    var body: some View {
        let bird = entry.bird, name = bird?.name(Lang.shared.code) ?? ""
        Group {
            switch family {
            case .accessoryInline: Label(name, systemImage: "bird.fill")
            case .accessoryCircular: ZStack { AccessoryWidgetBackground(); Image(systemName: "bird.fill").font(.title2).widgetAccentable() }
            #if os(watchOS)
            case .accessoryCorner: Image(systemName: "bird.fill").font(.title2).widgetLabel { Text(name) }
            #endif
            case .accessoryRectangular:
                VStack(alignment: .leading) { Label(L("Bird of the day"), systemImage: "bird.fill").font(.caption2).widgetAccentable(); Text(name).font(.headline); Text(verbatim: bird?.scientific ?? "").font(.caption).italic() }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
            #if os(iOS)
            case .systemLarge:
                if let bird {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.overlay { FeaturedPhoto(bird: bird) }.clipped()
                        VStack(alignment: .leading, spacing: 5) { words(bird); Text(bird.text(Lang.shared.code)).font(.footnote).foregroundStyle(Color.soft).lineLimit(5) }.padding(16)
                    }
                }
            case .systemMedium:
                if let bird {
                    HStack(spacing: 0) {
                        Color.clear.overlay { FeaturedPhoto(bird: bird) }.clipped().frame(width: 140)
                        VStack(alignment: .leading, spacing: 5) { words(bird); Text(bird.text(Lang.shared.code)).font(.caption).foregroundStyle(Color.soft).lineLimit(4) }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            #endif
            default:
                if let bird {
                    Color.clear.overlay { FeaturedPhoto(bird: bird) }.clipped()
                        .overlay(alignment: .bottom) { VStack(alignment: .leading, spacing: 1) { words(bird) }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(LinearGradient(colors: [.clear, .trench.opacity(0.9)], startPoint: .top, endPoint: .bottom)) }
                }
            }
        }
        .environment(\.locale, Lang.shared.locale)
        .modifier(WidgetLook(family: family, habitat: bird?.habitat ?? .coast)).widgetURL(URL(string: "meltemibirds://bird/\(bird?.id ?? 0)"))
    }
    @ViewBuilder private func words(_ b: Featured) -> some View {
        Text(b.name(Lang.shared.code)).font(.system(.headline, design: .serif)).lineLimit(2).minimumScaleFactor(0.7)
        Text(verbatim: b.scientific).font(.caption2.italic()).foregroundStyle(Color.maquis).lineLimit(1).minimumScaleFactor(0.7)
    }
}

/// Counts down to the next good hours for birds at the chosen place.
struct LightWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MeltemiLight", provider: BirdProvider()) { LightWidgetView(entry: $0) }
            .configurationDisplayName("Best light").description("Counts down to the hours when birds are most active.")
            #if os(watchOS)
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
            #else
            .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            #endif
    }
}

struct LightWidgetView: View {
    let entry: BirdEntry
    @Environment(\.widgetFamily) private var family
    init(entry: BirdEntry) { self.entry = entry; Lang.shared.reload() }
    var body: some View {
        Group {
            if let w = SunClock(entry.state.here).next(after: entry.date, calendar: Texts.calendar) {
                let open = w.start <= entry.date, title = open ? L("Best light now") : L("Next best light"), target = open ? w.end : w.start, symbol = Texts.symbol(w.moment)
                switch family {
                case .accessoryInline: Label { Text(verbatim: "\(title) \(Texts.time(w.start))") } icon: { Image(systemName: symbol) }
                case .accessoryCircular: ZStack { AccessoryWidgetBackground(); VStack(spacing: 0) { Image(systemName: symbol).font(.caption).widgetAccentable(); Text(Texts.time(target)).font(.caption2.bold()).minimumScaleFactor(0.5).lineLimit(1) }.padding(4) }
                #if os(watchOS)
                case .accessoryCorner: Image(systemName: symbol).font(.title3).widgetLabel { Text(Texts.range(w)) }
                #endif
                case .accessoryRectangular: VStack(alignment: .leading) { Label(title, systemImage: symbol).font(.headline).widgetAccentable(); Text(Texts.range(w)); Text(target, style: .relative).font(.caption) }.lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .leading)
                default:
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: symbol).font(.title).foregroundStyle(Color.maquis)
                        Spacer(minLength: 0)
                        Text(title).font(.caption).foregroundStyle(Color.soft)
                        Text(target, style: .relative).font(.system(.title3, design: .serif).weight(.semibold))
                        Text(Texts.range(w)).font(.caption.bold()).foregroundStyle(Color.maquis)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            } else { Image(systemName: "sun.max.fill") }       // the Sun does not rise or set here in these days
        }
        .environment(\.locale, Lang.shared.locale)
        .modifier(WidgetLook(family: family, habitat: .coast)).widgetURL(URL(string: "meltemibirds://today"))
    }
}

struct WidgetLook: ViewModifier {
    let family: WidgetFamily
    let habitat: Habitat
    func body(content: Content) -> some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: content.containerBackground(.clear, for: .widget)
        #if os(watchOS)
        case .accessoryCorner: content.containerBackground(.clear, for: .widget)
        #endif
        default: content.foregroundStyle(.white).containerBackground(for: .widget) { habitat.gradient }
        }
    }
}
