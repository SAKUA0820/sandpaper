import Combine
import Foundation

@MainActor
final class SandingViewModel: ObservableObject {
    @Published private(set) var isSanding = false
    @Published private(set) var signal = SandingSignal.idle
    @Published private(set) var hapticsAvailable = HapticSandingEngine.isSupported
    @Published private(set) var errorMessage: String?
    @Published var hapticsEnabled = true
    @Published var audioEnabled = true

    private let motionDetector = SandingMotionDetector()
    private let hapticEngine = HapticSandingEngine()
    private let audioEngine = SandingAudioEngine()

    init() {
        if !hapticsAvailable {
            hapticsEnabled = false
        }

        motionDetector.onSignal = { [weak self] signal in
            Task { @MainActor in
                self?.apply(signal)
            }
        }
    }

    deinit {
        motionDetector.stop()
        hapticEngine.stop()
        audioEngine.stop()
    }

    func toggleSanding() {
        isSanding ? stopSanding() : startSanding()
    }

    func startSanding() {
        errorMessage = nil

        do {
            if hapticsEnabled {
                try hapticEngine.start()
            }

            if audioEnabled {
                try audioEngine.start()
            }

            motionDetector.start()
            isSanding = true
        } catch {
            errorMessage = error.localizedDescription
            stopSanding()
        }
    }

    func stopSanding() {
        motionDetector.stop()
        hapticEngine.stop()
        audioEngine.stop()
        signal = .idle
        isSanding = false
    }

    func setHapticsEnabled(_ enabled: Bool) {
        guard hapticsAvailable else {
            hapticsEnabled = false
            return
        }

        hapticsEnabled = enabled

        if enabled, isSanding {
            do {
                try hapticEngine.start()
            } catch {
                errorMessage = error.localizedDescription
                hapticsEnabled = false
            }
        } else if !enabled {
            hapticEngine.stop()
        }
    }

    func setAudioEnabled(_ enabled: Bool) {
        audioEnabled = enabled

        if enabled, isSanding {
            do {
                try audioEngine.start()
                audioEngine.update(with: signal)
            } catch {
                errorMessage = error.localizedDescription
                audioEnabled = false
            }
        } else if !enabled {
            audioEngine.stop()
        }
    }

    private func apply(_ signal: SandingSignal) {
        self.signal = signal

        if hapticsEnabled {
            hapticEngine.update(with: signal)
        }

        if audioEnabled {
            audioEngine.update(with: signal)
        }
    }
}
