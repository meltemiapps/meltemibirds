// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import Foundation
import WatchConnectivity

/// Keeps the iPhone and the Apple Watch in step over Apple's WatchConnectivity. It links only the person's own paired devices.
final class Sync: NSObject, WCSessionDelegate, Sendable {
    struct Payload: Codable, Sendable { var state: AppState; var language: String? }

    private let received: @MainActor @Sendable (Payload) -> Void
    private let ready: @MainActor @Sendable () -> Void

    init(received: @escaping @MainActor @Sendable (Payload) -> Void, ready: @escaping @MainActor @Sendable () -> Void) {
        self.received = received; self.ready = ready
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// The system delivers the newest context, even when the other app is closed now.
    func send(_ p: Payload) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, let data = try? JSONEncoder().encode(p) else { return }
        #if os(iOS)
        guard WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        #endif
        try? WCSession.default.updateApplicationContext(["state": data])
    }

    private func take(_ context: [String: Any]) {
        guard let data = context["state"] as? Data, let p = try? JSONDecoder().decode(Payload.self, from: data) else { return }
        Task { @MainActor in received(p) }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {
        guard state == .activated else { return }
        take(session.receivedApplicationContext)
        Task { @MainActor in ready() }
    }
    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { take(context) }
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
    func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor in ready() } }
    #endif
}
