// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
#if os(iOS)
import ActivityKit
import Foundation

struct OutingAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable { var species: Int; var birds: Int; var last: String?; var sunset: Date? }
    var place: String
    var start: Date
}
#endif
