import UIKit

/// CarPlay'in "stark" (şablon dışı) penceresini oluşturan sahne delegesi.
/// Bu yol yalnızca `SBStarkCapable` yetkisi verilmiş TrollStore kurulumlarında çalışır;
/// App Store'daki normal CarPlay şablon akışını kullanmaz.
final class VideoCarPlaySceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var controller: VideoCarPlayController?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let carPlayController = VideoCarPlayController()
        controller = carPlayController

        let window = UIWindow(windowScene: windowScene)
        window.backgroundColor = .black
        window.rootViewController = carPlayController
        self.window = window
        window.makeKeyAndVisible()

        CarVideoSession.shared.register(controller: carPlayController)
        CarVideoSession.shared.setActive(true)
        VideoRuntime.beginCarPlaySession()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        CarVideoSession.shared.setActive(true)
        VideoRuntime.beginCarPlaySession()
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        CarVideoSession.shared.setActive(false)
        if let controller = controller {
            CarVideoSession.shared.unregister(controller: controller)
            controller.teardown()
        }
        VideoRuntime.endCarPlaySession()
        controller = nil
        window = nil
    }
}
