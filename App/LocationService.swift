// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import CoreLocation
import Observation

/// Reads the position once, only after the person asks for it. Only the rounded result is kept.
@Observable @MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    enum Status { case idle, searching, denied, failed }
    private(set) var status = Status.idle
    private(set) var found: Position?
    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }
    func find() {
        status = .searching
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: status = .denied
        }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in if self.status == .searching, self.manager.authorizationStatus != .notDetermined { self.find() } }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        let place = Position(latitude: c.latitude, longitude: c.longitude).rounded
        Task { @MainActor in self.status = .idle; self.found = place }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let denied = (error as? CLError)?.code == .denied
        Task { @MainActor in self.status = denied ? .denied : .failed }
    }
}
