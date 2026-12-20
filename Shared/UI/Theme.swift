// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI

extension Color {
    init(hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let trench = Color(hex: 0x061A2B)
    static let aegean = Color(hex: 0x0E4A6E)
    static let coast = Color(hex: 0x38BDF8)
    static let maquis = Color(hex: 0x6EE7B7)
    static let soft = Color.white.opacity(0.86)
}

/// Each habitat lends its own light to the Aegean water.
extension Habitat {
    var glow: Color {
        switch self {
        case .sea: Color(hex: 0x1C86C7); case .coast: Color(hex: 0x2FA4C9); case .wetland: Color(hex: 0x2E9C8F); case .forest: Color(hex: 0x2C7A55); case .maquis: Color(hex: 0x5E8F55)
        case .grassland: Color(hex: 0x8A8A45); case .mountain: Color(hex: 0x6C86A8); case .town: Color(hex: 0xA2714F); case .desert: Color(hex: 0xA8834A); case .ice: Color(hex: 0x8CC4DC)
        }
    }
    var symbol: String {
        switch self {
        case .sea: "water.waves"; case .coast: "beach.umbrella.fill"; case .wetland: "drop.fill"; case .forest: "tree.fill"; case .maquis: "leaf.fill"
        case .grassland: "sun.haze.fill"; case .mountain: "mountain.2.fill"; case .town: "building.2.fill"; case .desert: "sun.max.fill"; case .ice: "snowflake"
        }
    }
    var gradient: LinearGradient { LinearGradient(colors: [glow.mix(with: .aegean, by: 0.35), .aegean, .trench], startPoint: .topLeading, endPoint: .bottomTrailing) }
}

enum Aegean {
    static let rim = LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.12), .coast.opacity(0.35), .maquis.opacity(0.28), .white.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Deep water lit from one corner in the colour of the habitat. The light drifts slowly, and holds still with Reduce Motion, in Low Power Mode or behind another app.
struct AegeanBackground: View {
    var habitat = Habitat.coast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    private var still: Bool { reduceMotion || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled || ProcessInfo.processInfo.arguments.contains("-uitest") }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15, paused: still)) { context in
            let t = still ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
            let a = Float(0.07 * sin(t / 7)), b = Float(0.07 * cos(t / 9))
            MeshGradient(width: 3, height: 3,
                         points: [[0, 0], [0.5, 0], [1, 0], [0, 0.45 + a], [0.52 + b, 0.42 + a], [1, 0.5 - b], [0, 1], [0.5, 1], [1, 1]],
                         colors: [.aegean, .aegean.mix(with: habitat.glow, by: 0.4), habitat.glow.mix(with: .trench, by: 0.15), Color(hex: 0x0B3A58), .aegean.mix(with: .trench, by: 0.25), .aegean.mix(with: habitat.glow, by: 0.3), .trench, Color(hex: 0x08273F), .trench])
        }
        .ignoresSafeArea().accessibilityHidden(true)
    }
}

/// A pane of glass. System Liquid Glass from version 26, a frosted material before that, plain deep blue when the person asks for less transparency.
struct GlassCard: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = 26
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let inner = content.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
        Group {
            if solid || contrast == .increased { inner.background(Color.trench, in: shape) }
            else if #available(iOS 26, watchOS 26, *) { inner.glassEffect(.regular.tint(Color.trench.opacity(0.5)), in: shape) }
            else { inner.background { shape.fill(.ultraThinMaterial).overlay { shape.fill(Color.trench.opacity(0.45)) } } }
        }
        .overlay { shape.strokeBorder(Aegean.rim, lineWidth: 0.8).allowsHitTesting(false) }
    }
}

struct GlassButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label.font(.headline).multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.vertical, 12).frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(prominent ? Color.trench : .white)
        Group {
            if #available(iOS 26, watchOS 26, *) { label.glassEffect(prominent ? .regular.tint(.maquis).interactive() : .regular.interactive(), in: .capsule) }
            else { label.background(prominent ? AnyShapeStyle(Color.maquis) : AnyShapeStyle(.ultraThinMaterial), in: .capsule).overlay { Capsule().strokeBorder(Aegean.rim, lineWidth: 0.8) } }
        }
        .opacity(configuration.isPressed ? 0.75 : isEnabled ? 1 : 0.5).contentShape(.capsule)
    }
}

extension View {
    func glassCard(padding: CGFloat = 16, radius: CGFloat = 26) -> some View { modifier(GlassCard(padding: padding, radius: radius)) }
}

/// The glass falcon of the app icon.
struct LogoView: View {
    var size: CGFloat = 40
    var body: some View {
        Image(size > 56 ? "Logo" : "LogoSmall").resizable().scaledToFill().frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.225, style: .continuous)).accessibilityHidden(true)
    }
}

/// Twelve bars, January first. The current month is bright.
struct MonthBars: View {
    let levels: [Int]
    let month: Int
    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(1...12, id: \.self) { m in
                let level = levels.indices.contains(m - 1) ? levels[m - 1] : 0
                VStack(spacing: 4) {
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 3).fill(m == month ? Color.maquis : level == 0 ? .white.opacity(0.2) : .coast.opacity(0.85)).frame(height: 4 + CGFloat(level) * 14)
                    Text(Texts.monthLetter(m)).font(.caption2).foregroundStyle(m == month ? Color.maquis : .soft).lineLimit(1).minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 64)
    }
}
