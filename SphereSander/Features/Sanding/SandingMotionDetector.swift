import CoreMotion
import Foundation
import simd

final class SandingMotionDetector {
    var onSignal: ((SandingSignal) -> Void)?

    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()
    private var previousAcceleration = SIMD3<Double>(repeating: 0)
    private var lastTimestamp: TimeInterval?
    private var smoothedIntensity = 0.0
    private var smoothedRoughness = 0.35
    private var smoothedContact = 0.0

    init() {
        queue.name = "SphereSander.Motion"
        queue.qualityOfService = .userInteractive
        queue.maxConcurrentOperationCount = 1
    }

    func start() {
        guard motionManager.isDeviceMotionAvailable else {
            onSignal?(.idle)
            return
        }

        reset()
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.process(motion)
        }
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
        reset()
        onSignal?(.idle)
    }

    private func reset() {
        previousAcceleration = SIMD3<Double>(repeating: 0)
        lastTimestamp = nil
        smoothedIntensity = 0
        smoothedRoughness = 0.35
        smoothedContact = 0
    }

    private func process(_ motion: CMDeviceMotion) {
        let timestamp = motion.timestamp
        let dt = min(max(timestamp - (lastTimestamp ?? timestamp), 1.0 / 120.0), 1.0 / 15.0)
        lastTimestamp = timestamp

        let acceleration = SIMD3<Double>(
            motion.userAcceleration.x,
            motion.userAcceleration.y,
            motion.userAcceleration.z
        )
        let deltaAcceleration = acceleration - previousAcceleration
        previousAcceleration = acceleration

        let lateralAcceleration = sqrt(acceleration.x * acceleration.x + acceleration.y * acceleration.y)
        let jerk = magnitude(deltaAcceleration) / dt
        let rotation = sqrt(
            motion.rotationRate.x * motion.rotationRate.x
            + motion.rotationRate.y * motion.rotationRate.y
            + motion.rotationRate.z * motion.rotationRate.z
        )

        let screenNormalAlignment = abs(motion.gravity.z).clamped(to: 0...1)
        let strokeEnergy = lateralAcceleration * 0.78 + rotation * 0.22 + jerk * 0.018
        let rawContact = ((strokeEnergy - 0.10) / 1.12).clamped(to: 0...1)
            * (0.42 + screenNormalAlignment * 0.58)
        let rawIntensity = ((strokeEnergy - 0.06) / 1.35).clamped(to: 0...1)
        let rawRoughness = (0.28 + min(jerk / 45.0, 0.72)).clamped(to: 0...1)

        smoothedContact = smooth(smoothedContact, toward: rawContact, rise: 0.28, fall: 0.13)
        smoothedIntensity = smooth(smoothedIntensity, toward: rawIntensity * smoothedContact, rise: 0.32, fall: 0.16)
        smoothedRoughness = smooth(smoothedRoughness, toward: rawRoughness, rise: 0.22, fall: 0.08)

        onSignal?(
            SandingSignal(
                intensity: smoothedIntensity,
                roughness: smoothedRoughness,
                strokeSpeed: lateralAcceleration,
                contactConfidence: smoothedContact
            )
        )
    }

    private func smooth(_ current: Double, toward target: Double, rise: Double, fall: Double) -> Double {
        let factor = target > current ? rise : fall
        return current + (target - current) * factor
    }

    private func magnitude(_ vector: SIMD3<Double>) -> Double {
        sqrt(vector.x * vector.x + vector.y * vector.y + vector.z * vector.z)
    }
}
