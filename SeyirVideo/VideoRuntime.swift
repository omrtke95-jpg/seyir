import UIKit
import AVFoundation

/// CarPlay ekranında tam ekran medya oynatılırken ses oturumunu ve ekran uyanıklığını yönetir.
@MainActor
enum VideoRuntime {
    static func beginCarPlaySession() {
        activateAudio()
        UIApplication.shared.isIdleTimerDisabled = true
    }

    static func endCarPlaySession() {
        UIApplication.shared.isIdleTimerDisabled = false
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    static func activateAudio() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true)
        } catch {
            // Ses oturumu kurulamazsa video yine de görüntülenebilir; yalnızca ses etkilenir.
            print("SeyirVideo: ses oturumu kurulamadı: \(error)")
        }
    }
}
