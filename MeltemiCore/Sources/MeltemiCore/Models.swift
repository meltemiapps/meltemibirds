// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

public enum Habitat: String, Codable, CaseIterable, Sendable { case sea, coast, wetland, forest, maquis, grassland, mountain, town, desert, ice }

/// Friendly groups. Every bird family belongs to one.
public enum BirdGroup: String, Codable, CaseIterable, Sendable {
    case raptors, owls, waterfowl, divers, herons, cranes, waders, gulls, seabirds, penguins, gamebirds, pigeons, cuckoos, nightjars, swifts, kingfishers, woodpeckers,
         parrots, crows, larks, warblers, thrushes, finches, tropical, flightless
}

/// IUCN Red List categories, as recorded in Wikidata.
public enum Status: String, Codable, CaseIterable, Sendable { case LC, NT, VU, EN, CR, EW, EX, DD }

public struct Species: Identifiable, Hashable, Sendable {
    public let id: Int
    public let scientific, order, family: String
    public let group: BirdGroup
    public let habitat: Habitat
    public let status: Status?
    public let author, breeding, winter: String?
    public let name: String
    public let hasPhoto, hasSound, hasVideo: Bool
    public init(id: Int, scientific: String, order: String = "", family: String = "", group: BirdGroup, habitat: Habitat, status: Status? = nil, author: String? = nil, breeding: String? = nil, winter: String? = nil, name: String, hasPhoto: Bool = false, hasSound: Bool = false, hasVideo: Bool = false) {
        self.id = id; self.scientific = scientific; self.order = order; self.family = family; self.group = group; self.habitat = habitat; self.status = status; self.author = author
        self.breeding = breeding; self.winter = winter; self.name = name; self.hasPhoto = hasPhoto; self.hasSound = hasSound; self.hasVideo = hasVideo
    }
}

/// How often a species is recorded in a country, and in which months.
public struct Presence: Hashable, Sendable {
    public enum Tier: Int, Codable, Sendable { case rare = 1, regular, common }
    public let tier: Tier
    /// Twelve levels from 0 to 3, January first, relative to all bird records of that month.
    public let months: [Int]
    public init(tier: Tier, packed: Int) { self.tier = tier; months = (0..<12).map { packed >> (2 * $0) & 3 } }
    public func level(_ month: Int) -> Int { months[(month - 1 + 12) % 12] }
}

public struct Credit: Hashable, Sendable {
    public enum Kind: String, Sendable { case photo, sound, video }
    public let kind: Kind
    public let author, license, page: String
}

/// A short story bundled with the app and its widgets.
public struct Featured: Codable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let scientific: String
    public let group: BirdGroup
    public let habitat: Habitat
    public let names: [String: String]
    public let story: [String: String]
    /// Country code to a string of twelve digits, 0 to 3.
    public let seen: [String: String]
    public func name(_ language: String) -> String { names[Languages.data(language)] ?? names["en"] ?? scientific }
    public func text(_ language: String) -> String { story[language] ?? story["en"] ?? "" }
}

public struct Hotspot: Codable, Identifiable, Hashable, Sendable {
    public let id, country: String
    public let name: [String: String]
    public let latitude, longitude: Double
    public let habitat: Habitat
    public let months: [Int]
    public let birds: [Int]
    public func title(_ language: String) -> String { name[language] ?? name["en"] ?? id }
}
