import Foundation
import CarPlay
import UIKit

/// CarPlay ekranı bağlandığında/ayrıldığında sahne yaşam döngüsünü yönetir.
///
/// Navigasyon dışı (şablon tabanlı) uygulamalarda CarPlay, `didConnect(_:)` /
/// `didDisconnectInterfaceController(_:)` varyantlarını çağırır. Navigasyon
/// yetkisi (`carplay-maps`) ile çalışan kurulumlarda ise pencere alan
/// varyantlar kullanılır; iki durumu da desteklemek için dördü de uygulanır.
@MainActor
final class CarPlaySceneDelegate: NSObject, CPTemplateApplicationSceneDelegate {
    private var coordinator: CarPlayCoordinator?

    // MARK: Navigasyon dışı (şablon) uygulama varyantı

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        connect(interfaceController)
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        disconnect()
    }

    // MARK: Navigasyon (pencereli) uygulama varyantı

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController,
        to window: CPWindow
    ) {
        connect(interfaceController)
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnect interfaceController: CPInterfaceController,
        from window: CPWindow
    ) {
        disconnect()
    }

    // MARK: Ortak kurulum

    private func connect(_ interfaceController: CPInterfaceController) {
        guard coordinator == nil else { return }
        let coordinator = CarPlayCoordinator(interfaceController: interfaceController)
        self.coordinator = coordinator
        interfaceController.setRootTemplate(coordinator.makeRootTemplate(), animated: true, completion: nil)
        CarPlaySession.shared.sceneDidConnect()
    }

    private func disconnect() {
        guard coordinator != nil else { return }
        coordinator?.invalidate()
        coordinator = nil
        CarPlaySession.shared.sceneDidDisconnect()
    }
}
