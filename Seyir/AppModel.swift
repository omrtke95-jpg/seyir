import Foundation
import SwiftUI

enum AppTab: Hashable {
    case home, history, stats, settings
}

struct TripPresentation: Identifiable, Equatable {
    let id: UUID
}

/// Uygulama genelindeki gezinme durumu (bildirim ve URL yönlendirmeleri dahil).
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var selectedTab: AppTab = .home
    @Published var presentedTrip: TripPresentation?

    private init() {}

    func openTrip(id: UUID) {
        // Soğuk açılışta SwiftUI hiyerarşisi hazır olana kadar kısa bir gecikme.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.presentedTrip = TripPresentation(id: id)
        }
    }

    /// seyir://carplay/connected
    /// seyir://carplay/disconnected
    /// seyir://start
    /// seyir://stop
    /// seyir://trip/<uuid>
    func handle(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let host = components.host?.lowercased() ?? ""
        let parts = components.pathComponents.filter { $0 != "/" }.map { $0.lowercased() }

        switch host {
        case "carplay":
            switch parts.first {
            case "connected":
                CarPlaySession.shared.shortcutDidConnect()
            case "disconnected":
                CarPlaySession.shared.shortcutDidDisconnect()
            default:
                break
            }
        case "start":
            TripRecorder.shared.startManualTrip()
        case "stop":
            TripRecorder.shared.stopManualTrip()
        case "trip":
            if let first = parts.first, let id = UUID(uuidString: first) {
                openTrip(id: id)
            }
        default:
            break
        }
    }
}
