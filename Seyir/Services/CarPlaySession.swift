import Foundation
import Combine

/// CarPlay oturum durumunu hem gerçek CarPlay sahnesinden hem de Kısayol
/// otomasyonlarından gelen URL çağrılarından takip eder.
final class CarPlaySession: ObservableObject {
    static let shared = CarPlaySession()

    @Published private(set) var isConnected = false
    @Published private(set) var connectedAt: Date?

    private var sceneActive = false
    private var shortcutActive = false

    private init() {}

    // MARK: CarPlay sahnesi

    func sceneDidConnect() {
        sceneActive = true
        if connectedAt == nil { connectedAt = Date() }
        refresh()
        TripRecorder.shared.carPlayDidConnect()
    }

    func sceneDidDisconnect() {
        sceneActive = false
        refresh()
        TripRecorder.shared.carPlayDidDisconnect()
    }

    // MARK: Kısayol / URL otomasyonu

    func shortcutDidConnect() {
        shortcutActive = true
        if connectedAt == nil { connectedAt = Date() }
        refresh()
        TripRecorder.shared.carPlayDidConnect()
    }

    func shortcutDidDisconnect() {
        shortcutActive = false
        refresh()
        TripRecorder.shared.carPlayDidDisconnect()
    }

    private func refresh() {
        let connected = sceneActive || shortcutActive
        if isConnected != connected {
            isConnected = connected
        }
        if !connected {
            connectedAt = nil
        }
    }
}
