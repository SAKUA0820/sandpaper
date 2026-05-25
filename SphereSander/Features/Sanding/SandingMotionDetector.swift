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
    private var strokeAxis = SIMD3<Double>(1, 0, 0)
    private var lastStrokeDirection = 0
    private var lastDirectionChangeTimestamp: TimeInterval?
    private var strokeRhythm = 0.0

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
        strokeAxis = SIMD3<Double>(1, 0, 0)
        lastStrokeDirection = 0
        lastDirectionChangeTimestamp = nil
        strokeRhythm = 0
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

        let strokeAccelerationMagnitude = magnitude(acceleration)
        let jerk = magnitude(deltaAcceleration) / dt
        let rotation = sqrt(
            motion.rotationRate.x * motion.rotationRate.x
            + motion.rotationRate.y * motion.rotationRate.y
            + motion.rotationRate.z * motion.rotationRate.z
        )

        updateStrokeRhythm(
            accelerationVector: acceleration,
            accelerationMagnitude: strokeAccelerationMagnitude,
            timestamp: timestamp,
            dt: dt
        )

        let strokeEnergy = strokeAccelerationMagnitude * 0.95 + rotation * 0.07 + jerk * 0.012
        let rawMotion = ((strokeEnergy - 0.022) / 0.32).clamped(to: 0...1)
        let rhythmGate = ((strokeRhythm - 0.10) / 0.38).clamped(to: 0...1)
        let rawContact = rawMotion * rhythmGate
        let rawRoughness = (0.52 + min(jerk / 52.0, 0.34) + rhythmGate * 0.14).clamped(to: 0...1)
        let shapedIntensity = (0.14 + sqrt(rawMotion) * 0.86) * rawContact

        smoothedContact = smooth(smoothedContact, toward: rawContact, rise: 0.36, fall: 0.18)
        smoothedIntensity = smooth(smoothedIntensity, toward: shapedIntensity, rise: 0.40, fall: 0.22)
        smoothedRoughness = smooth(smoothedRoughness, toward: rawRoughness, rise: 0.24, fall: 0.10)

        onSignal?(
            SandingSignal(
                intensity: smoothedIntensity,
                roughness: smoothedRoughness,
                strokeSpeed: strokeAccelerationMagnitude,
                contactConfidence: smoothedContact
            )
        )
    }

    private func updateStrokeRhythm(
        accelerationVector: SIMD3<Double>,
        accelerationMagnitude: Double,
        timestamp: TimeInterval,
        dt: TimeInterval
    ) {
        if accelerationMagnitude > 0.014 {
            var normalized = accelerationVector / accelerationMagnitude

            if dot(normalized, strokeAxis) < 0 {
                normalized = -normalized
            }

            let blendedAxis = strokeAxis * 0.86 + normalized * 0.14

            if magnitude(blendedAxis) > 0.001 {
                strokeAxis = normalize(blendedAxis)
            }
        }

        let strokeAcceleration = dot(accelerationVector, strokeAxis)
        let directionThreshold = 0.014
        let direction: Int

        if strokeAcceleration > directionThreshold {
            direction = 1
        } else if strokeAcceleration < -directionThreshold {
            direction = -1
        } else {
            direction = 0
        }

        if direction != 0, lastStrokeDirection != 0, direction != lastStrokeDirection {
            if let lastDirectionChangeTimestamp {
                let interval = timestamp - lastDirectionChangeTimestamp

                if (0.07...0.70).contains(interval) {
                    strokeRhythm = min(1.0, strokeRhythm + 0.46)
                } else if interval < 0.95 {
                    strokeRhythm = min(1.0, strokeRhythm + 0.16)
                }
            } else {
                strokeRhythm = min(1.0, strokeRhythm + 0.22)
            }

            lastDirectionChangeTimestamp = timestamp
        }

        if direction != 0 {
            lastStrokeDirection = direction
        }

        strokeRhythm = max(0, strokeRhythm - dt * 0.74)
    }

    private func smooth(_ current: Double, toward target: Double, rise: Double, fall: Double) -> Double {
        let factor = target > current ? rise : fall
        return current + (target - current) * factor
    }

    private func magnitude(_ vector: SIMD3<Double>) -> Double {
        sqrt(vector.x * vector.x + vector.y * vector.y + vector.z * vector.z)
    }
}
