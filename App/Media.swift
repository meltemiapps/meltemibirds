// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import AVKit
import ImageIO
import MeltemiCore
import SwiftUI

/// Decodes the bundled photos away from the main thread and keeps the recent ones in memory.
enum Photos {
    nonisolated(unsafe) private static let cache: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.totalCostLimit = 48_000_000; return c }()
    static func cached(_ id: Int, _ pixels: Int) -> UIImage? { cache.object(forKey: "\(id)-\(pixels)" as NSString) }
    static func load(_ id: Int, _ pixels: Int) async -> UIImage? {
        if let i = cached(id, pixels) { return i }
        return await Task.detached(priority: .userInitiated) {
            guard let data = Catalog.shared?.photo(id), let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: pixels, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return nil }
            let i = UIImage(cgImage: image); cache.setObject(i, forKey: "\(id)-\(pixels)" as NSString, cost: image.bytesPerRow * image.height)
            return i
        }.value
    }
}

struct PhotoView: View {
    let id: Int
    var habitat = Habitat.coast
    var pixels = 240
    @State private var image: UIImage?
    var body: some View {
        // The photo only fills the space it is given, whatever its own shape.
        Color.clear.overlay {
            // Clipping hides the overflow of a filled photo but not its touch area, so the photo itself takes no touches.
            if let i = image ?? Photos.cached(id, pixels) { Image(uiImage: i).resizable().scaledToFill().allowsHitTesting(false) }
            else { ZStack { habitat.gradient; Image(systemName: "bird.fill").font(.title2).foregroundStyle(.white.opacity(0.45)) } }
        }
        .clipped().contentShape(.rect).accessibilityHidden(true)
        .task(id: id) { image = await Photos.load(id, pixels) }
    }
}

/// Plays a bundled bird sound. It stops when the page closes.
@MainActor @Observable final class SoundPlayer: NSObject, AVAudioPlayerDelegate {
    private(set) var isPlaying = false
    @ObservationIgnored private var player: AVAudioPlayer?
    func toggle(_ url: URL) {
        if isPlaying { stop(); return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        player = try? AVAudioPlayer(contentsOf: url); player?.delegate = self
        isPlaying = player?.play() ?? false
    }
    func stop() { player?.stop(); player = nil; isPlaying = false }
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully ok: Bool) { Task { @MainActor in stop() } }
}

struct VideoCard: View {
    let url: URL
    @State private var player: AVPlayer?
    var body: some View {
        VideoPlayer(player: player).aspectRatio(16 / 9, contentMode: .fit).clipShape(.rect(cornerRadius: 18, style: .continuous))
            .onAppear { if player == nil { let p = AVPlayer(url: url); p.isMuted = true; player = p } }
            .onDisappear { player?.pause() }
            .accessibilityIdentifier("video")
    }
}
