// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation
import MeltemiCore

/// Words for the values in MeltemiCore.
@MainActor enum Texts {
    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.locale = Lang.shared.locale; c.timeZone = .current; return c }
    static func time(_ d: Date) -> String { d.formatted(.dateTime.hour().minute().locale(Lang.shared.locale)) }
    static func day(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Lang.shared.locale)) }
    static func range(_ w: SunClock.Window) -> String { "\(time(w.start)) – \(time(w.end))" }
    static func month(_ m: Int) -> String { let s = calendar.standaloneMonthSymbols; return s.indices.contains(m - 1) ? s[m - 1] : "" }
    static func shortMonth(_ m: Int) -> String { let s = calendar.shortStandaloneMonthSymbols; return s.indices.contains(m - 1) ? s[m - 1] : "" }
    static func monthLetter(_ m: Int) -> String { let s = calendar.veryShortStandaloneMonthSymbols; return s.indices.contains(m - 1) ? s[m - 1] : "" }
    static func number(_ n: Int) -> String { n.formatted(.number.locale(Lang.shared.locale)) }
    static func degrees(_ v: Double) -> String { Measurement(value: v, unit: UnitTemperature.celsius).formatted(.measurement(width: .abbreviated, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0))).locale(Lang.shared.locale)) }

    static func habitat(_ h: Habitat) -> String {
        switch h {
        case .sea: L("Open sea"); case .coast: L("Coast"); case .wetland: L("Wetland"); case .forest: L("Forest"); case .maquis: L("Maquis and scrub")
        case .grassland: L("Grassland and fields"); case .mountain: L("Mountain"); case .town: L("Town and village"); case .desert: L("Desert"); case .ice: L("Polar ice")
        }
    }
    static func advice(_ h: Habitat) -> String {
        switch h {
        case .sea: L("Watch from a headland or a ferry deck. Wind towards the shore brings seabirds closer.")
        case .coast: L("Come in the two hours before high tide, when waders gather close to the shore.")
        case .wetland: L("Stay on the dykes and use the hides. Keep the Sun behind you to see colours on the water.")
        case .forest: L("Stop and listen first. Most forest birds are heard before they are seen.")
        case .maquis: L("Walk slowly along the edge of the bushes at first light. Warblers sing from the top twigs.")
        case .grassland: L("Scan fence posts and wires, and stay on the track. Many birds here nest on the ground.")
        case .mountain: L("Wait for warm air after mid-morning, when eagles and vultures begin to soar. Weather changes fast.")
        case .town: L("Look up at old roofs, parks and harbours. Early Sunday mornings are the quietest.")
        case .desert: L("Go at first light and watch any water. Carry more water than you think you need.")
        case .ice: L("Travel with a guide, keep well back from colonies and never block a bird’s way to the sea.")
        }
    }
    static func group(_ g: BirdGroup) -> String {
        switch g {
        case .raptors: L("Eagles, hawks and falcons"); case .owls: L("Owls"); case .waterfowl: L("Ducks, geese and swans"); case .divers: L("Grebes and divers"); case .herons: L("Herons, storks and pelicans")
        case .cranes: L("Cranes, rails and bustards"); case .waders: L("Waders"); case .gulls: L("Gulls and terns"); case .seabirds: L("Seabirds"); case .penguins: L("Penguins"); case .gamebirds: L("Partridges and pheasants")
        case .pigeons: L("Pigeons and doves"); case .cuckoos: L("Cuckoos and turacos"); case .nightjars: L("Nightjars"); case .swifts: L("Swifts and hummingbirds"); case .kingfishers: L("Kingfishers, bee-eaters and hoopoes")
        case .woodpeckers: L("Woodpeckers and toucans"); case .parrots: L("Parrots"); case .crows: L("Crows, shrikes and orioles"); case .larks: L("Larks and swallows"); case .warblers: L("Tits and warblers")
        case .thrushes: L("Thrushes, flycatchers and starlings"); case .finches: L("Finches, buntings and sparrows"); case .tropical: L("Songbirds of the tropics and the south"); case .flightless: L("Ostriches, kiwis and their kin")
        }
    }
    static func symbol(_ g: BirdGroup) -> String {
        switch g { case .owls, .nightjars: "moon.stars.fill"; case .waterfowl, .divers, .herons, .cranes: "drop.fill"; case .seabirds, .gulls, .waders: "water.waves"; case .penguins: "snowflake"; case .woodpeckers, .warblers: "tree.fill"; case .tropical, .parrots: "leaf.fill"; default: "bird.fill" }
    }
    static func status(_ s: Status) -> String {
        switch s { case .LC: L("Least concern"); case .NT: L("Near threatened"); case .VU: L("Vulnerable"); case .EN: L("Endangered"); case .CR: L("Critically endangered"); case .EW: L("Extinct in the wild"); case .EX: L("Extinct"); case .DD: L("Too little data") }
    }
    static func tier(_ t: Presence.Tier) -> String { switch t { case .common: L("Often recorded"); case .regular: L("Regularly recorded"); case .rare: L("Rarely recorded") } }

    static func moment(_ m: SunClock.Moment) -> String { switch m { case .dawn: L("Dawn chorus"); case .morning: L("Morning"); case .midday: L("Midday"); case .evening: L("Evening light"); case .night: L("Night") } }
    static func symbol(_ m: SunClock.Moment) -> String { switch m { case .dawn: "sunrise.fill"; case .morning: "sun.horizon.fill"; case .midday: "sun.max.fill"; case .evening: "sunset.fill"; case .night: "moon.stars.fill" } }
    static func advice(_ m: SunClock.Moment) -> String {
        switch m {
        case .dawn: L("The best time of the day. Birds sing and feed before the air warms.")
        case .morning: L("Still very active. Try woods, hedges and water edges.")
        case .midday: L("Small birds rest. Look up for soaring raptors, or sit near water.")
        case .evening: L("Birds feed again and fly to their roosts. Watch lakes and reed beds.")
        case .night: L("Listen for owls and nightjars. Do not shine lights at birds.")
        }
    }
    static func weather(_ a: DayWeather.Advice) -> String {
        switch a {
        case .good: L("Good weather for birds. Small songbirds are easy to find in light wind.")
        case .shelter: L("Windy. Look on the sheltered side of hills and hedges, and watch the sea from a safe place.")
        case .afterRain: L("Showers. Go out as soon as the rain stops, when birds come out to feed.")
        case .wet: L("Heavy rain. A hide or a window is the best place today.")
        case .heat: L("Very hot. Go at dawn, carry water and look near springs.")
        case .cold: L("Cold. Birds need their energy, so do not make them fly. Unfrozen water draws many of them.")
        }
    }
    /// Spring, summer, autumn and winter, turned round south of the equator.
    static func season(_ month: Int, south: Bool) -> String {
        switch ((south ? month + 5 : month - 1) % 12 + 1) {
        case 3...5: L("Spring: migrants return and males sing. Islands and capes can fill with birds overnight.")
        case 6...8: L("Summer: parents feed their young. Keep away from nests and colonies.")
        case 9...11: L("Autumn: raptors, storks and waders move to their winter homes. Watch straits and lagoons.")
        default: L("Winter: ducks, geese and waders gather in lakes and deltas. Days are short, so start early.")
        }
    }
}
