import CoreHaptics
import Foundation

final class HapticSandingEngine {
    static var isSupported: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    private let loopDuration: TimeInterval = 2.0
    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
    private var shouldPlay = false

    func start() throws {
        guard Self.isSupported else { return }

        shouldPlay = true

        if engine == nil {
            try makeEngine()
        }

        try engine?.start()

        if player == nil {
            try makeLoopingPlayer()
            try player?.start(atTime: CHHapticTimeImmediate)
        }
    }

    func stop() {
        shouldPlay = false
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
        engine?.stop()
    }

    func update(with signal: SandingSignal) {
        guard Self.isSupported, shouldPlay else { return }

        let intensity = Float((signal.isContacting ? 0.20 + signal.intensity * 0.68 : 0).clamped(to: 0...1))
        let sharpness = Float((0.46 + signal.roughness * 0.42).clamped(to: 0...1))
        let parameters = [
            CHHapticDynamicParameter(
                parameterID: .hapticIntensityControl,
                value: intensity,
                relativeTime: 0
            ),
            CHHapticDynamicParameter(
                parameterID: .hapticSharpnessControl,
                value: sharpness,
                relativeTime: 0
            )
        ]

        try? player?.sendParameters(parameters, atTime: CHHapticTimeImmediate)
    }

    private func makeEngine() throws {
        let engine = try CHHapticEngine()

        engine.stoppedHandler = { [weak self] _ in
            self?.player = nil
        }

        engine.resetHandler = { [weak self] in
            guard let self, self.shouldPlay else { return }

            do {
                try self.engine?.start()
                try self.makeLoopingPlayer()
                try self.player?.start(atTime: CHHapticTimeImmediate)
            } catch {
                self.shouldPlay = false
            }
        }

        self.engine = engine
    }

    private func makeLoopingPlayer() throws {
        let pattern = try CHHapticPattern(events: makeEvents(), parameters: [])
        let player = try engine?.makeAdvancedPlayer(with: pattern)
        player?.loopEnabled = true
        player?.loopEnd = loopDuration
        self.player = player
    }

    private func makeEvents() -> [CHHapticEvent] {
        var events = [
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.20),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.54)
                ],
                relativeTime: 0,
                duration: loopDuration
            )
        ]

        let spacing = 0.052
        let count = Int(loopDuration / spacing)

        for index in 0..<count {
            let time = Double(index) * spacing
            let noise = abs(sin(Double(index) * 1.731))
            let intensity = Float(0.22 + noise * 0.50)
            let sharpness = Float(0.52 + abs(sin(Double(index) * 0.873)) * 0.30)

            events.append(
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                    ],
                    relativeTime: time
                )
            )
        }

        return events
    }
}
