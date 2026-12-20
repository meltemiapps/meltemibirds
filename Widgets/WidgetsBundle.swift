// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import ActivityKit
import MeltemiCore
import SwiftUI
import WidgetKit

@main struct MeltemiBirdsWidgets: WidgetBundle { var body: some Widget { BirdWidget(); LightWidget(); SeasonWidget(); OutingLiveActivity() } }

/// Birds with stories that are recorded in the chosen country this month.
struct SeasonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MeltemiSeason", provider: BirdProvider()) { SeasonWidgetView(entry: $0) }
            .configurationDisplayName("In season").description("Birds to look for in your country this month.").supportedFamilies([.systemMedium, .systemLarge])
    }
}
struct SeasonWidgetView: View {
    let entry: BirdEntry
    @Environment(\.widgetFamily) private var family
    init(entry: BirdEntry) { self.entry = entry; Lang.shared.reload() }
    var body: some View {
        let n = family == .systemLarge ? 5 : 2, c = Calendar.current
        let birds = (0..<n).compactMap { c.date(byAdding: .day, value: $0 + 1, to: entry.date) }.compactMap { Library.birdOfTheDay($0, country: entry.state.country) }
        VStack(alignment: .leading, spacing: 8) {
            Label(L("Around you this month"), systemImage: "calendar").font(.caption.bold()).foregroundStyle(Color.maquis)
            ForEach(birds) { b in
                Link(destination: URL(string: "meltemibirds://bird/\(b.id)")!) {
                    HStack(spacing: 10) {
                        Color.clear.overlay { FeaturedPhoto(bird: b) }.frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) { Text(b.name(Lang.shared.code)).font(.subheadline.bold()); Text(Texts.habitat(b.habitat)).font(.caption2).foregroundStyle(Color.soft) }.lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        Image(systemName: b.habitat.symbol).foregroundStyle(Color.maquis)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .environment(\.locale, Lang.shared.locale).modifier(WidgetLook(family: family, habitat: birds.first?.habitat ?? .maquis)).widgetURL(URL(string: "meltemibirds://birds"))
    }
}

struct OutingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OutingAttributes.self) { context in OutingBanner(a: context.attributes, s: context.state) } dynamicIsland: { context in
            let s = context.state, start = context.attributes.start
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { LogoView(size: 44) }
                DynamicIslandExpandedRegion(.trailing) { Text(start, style: .timer).font(.title3.bold().monospacedDigit()).frame(maxWidth: 90, alignment: .trailing).multilineTextAlignment(.trailing) }
                DynamicIslandExpandedRegion(.bottom) { OutingNumbers(s: s) }
            } compactLeading: { Image(systemName: "bird.fill").foregroundStyle(Color.maquis) }
            compactTrailing: { Text(verbatim: "\(s.species)").font(.caption.bold()) }
            minimal: { Image(systemName: "bird.fill").foregroundStyle(Color.maquis) }
            .widgetURL(URL(string: "meltemibirds://journal")).keylineTint(.maquis)
        }
    }
}
private struct OutingNumbers: View {
    let s: OutingAttributes.ContentState
    var body: some View {
        HStack {
            Label(L("Species: \(Texts.number(s.species))"), systemImage: "bird.fill").font(.subheadline.bold())
            Spacer()
            if let l = s.last { Text(l).font(.subheadline) } else if let d = s.sunset { Label(Texts.time(d), systemImage: "sunset.fill").font(.subheadline) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }
}
private struct OutingBanner: View {
    let a: OutingAttributes, s: OutingAttributes.ContentState
    init(a: OutingAttributes, s: OutingAttributes.ContentState) { self.a = a; self.s = s; Lang.shared.reload() }
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                LogoView(size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Outing")).font(.headline)
                    HStack(spacing: 8) { Text(a.place); if let d = s.sunset { Label(Texts.time(d), systemImage: "sunset.fill") } }.font(.subheadline).foregroundStyle(Color.soft)
                }
                Spacer()
                Text(a.start, style: .timer).font(.title2.bold().monospacedDigit()).frame(maxWidth: 100, alignment: .trailing).multilineTextAlignment(.trailing)
            }
            OutingNumbers(s: s)
        }
        .environment(\.locale, Lang.shared.locale).foregroundStyle(.white).padding(16).background(Habitat.coast.gradient).activityBackgroundTint(.aegean).activitySystemActionForegroundColor(.white)
    }
}
