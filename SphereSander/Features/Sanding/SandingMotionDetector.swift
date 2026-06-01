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
    private var activityHold = 0.0
    private var activationCharge = 0.0
    private var scrapePulseCharge = 0.0
    private var lastScrapePulseTimestamp: TimeInterval?
    private var scrapePulseArmed = true
    private var dustDirection = SIMD2<Double>(-1, 0)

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
        activityHold = 0
        activationCharge = 0
        scrapePulseCharge = 0
        lastScrapePulseTimestamp = nil
        scrapePulseArmed = true
        dustDirection = SIMD2<Double>(-1, 0)
    }

    private func process(_ motion: CMDeviceMotion) {
        let timestamp = motion.timestamp
        let previousTimestamp = lastTimestamp
        let dt = min(max(timestamp - (previousTimestamp ?? timestamp), 1.0 / 120.0), 1.0 / 15.0)
        lastTimestamp = timestamp

        let acceleration = SIMD3<Double>(
            motion.userAcceleration.x,
            motion.userAcceleration.y,
            motion.userAcceleration.z
        )

        guard previousTimestamp != nil else {
            previousAcceleration = acceleration
            onSignal?(.idle)
            return
        }

        let deltaAcceleration = acceleration - previousAcceleration
        previousAcceleration = acceleration

        let strokeAccelerationMagnitude = magnitude(acceleration)
        let jerk = min(magnitude(deltaAcceleration) / dt, 36.0)
        let rotation = sqrt(
            motion.rotationRate.x * motion.rotationRate.x
            + motion.rotationRate.y * motion.rotationRate.y
            + motion.rotationRate.z * motion.rotationRate.z
        )

        let movementScore = ((strokeAccelerationMagnitude - 0.060) / 0.25).clamped(to: 0...1)
        let textureScore = ((jerk - 2.30) / 11.0).clamped(to: 0...1)
        let sandingScore = sqrt(movementScore * textureScore)
        let strokeEnergy = strokeAccelerationMagnitude * 1.05 + rotation * 0.018 + jerk * 0.010
        let rawPower = ((strokeEnergy - 0.082) / 0.35).clamped(to: 0...1)
        let outputPower = max(rawPower, sandingScore)
        let rawContact = updateActivityHold(
            sandingScore: sandingScore,
            outputPower: outputPower,
            timestamp: timestamp,
            dt: dt
        )
        let rawRoughness = (0.52 + textureScore * 0.34 + rawContact * 0.12).clamped(to: 0...1)
        let shapedIntensity = (0.22 + pow(outputPower, 0.70) * 0.78) * rawContact
        let currentDustDirection = updateDustDirection(with: acceleration, contact: rawContact)

        smoothedContact = smooth(smoothedContact, toward: rawContact, rise: 0.38, fall: 0.11)
        smoothedIntensity = smooth(smoothedIntensity, toward: shapedIntensity, rise: 0.42, fall: 0.14)
        smoothedRoughness = smooth(smoothedRoughness, toward: rawRoughness, rise: 0.24, fall: 0.10)

        onSignal?(
            SandingSignal(
                intensity: smoothedIntensity,
                roughness: smoothedRoughness,
                strokeSpeed: strokeAccelerationMagnitude,
                contactConfidence: smoothedContact,
                dustDirectionX: currentDustDirection.x,
                dustDirectionY: currentDustDirection.y
            )
        )
    }

    private func updateActivityHold(
        sandingScore: Double,
        outputPower: Double,
        timestamp: TimeInterval,
        dt: TimeInterval
    ) -> Double {
        let startThreshold = 0.30
        let keepThreshold = 0.15
        let pulseGate = updateScrapePulseGate(sandingScore: sandingScore, timestamp: timestamp, dt: dt)

        if sandingScore > startThreshold, pulseGate > 0 {
            activationCharge = min(1.0, activationCharge + dt * (0.75 + outputPower * 4.4) * pulseGate)
        } else if outputPower > keepThreshold, activityHold > 0 {
            activationCharge = max(0, activationCharge - dt * 1.10)
        } else {
            activationCharge = max(0, activationCharge - dt * 4.2)
        }

        let gate = ((activationCharge - 0.30) / 0.34).clamped(to: 0...1)

        if gate > 0 {
            activityHold = max(activityHold * 0.84, (0.30 + outputPower * 0.70) * gate)
        } else {
            activityHold = max(0, activityHold - dt * 3.0)
        }

        return activityHold
    }

    private func updateScrapePulseGate(sandingScore: Double, timestamp: TimeInterval, dt: TimeInterval) -> Double {
        let highThreshold = 0.42
        let lowThreshold = 0.20

        if sandingScore > highThreshold, scrapePulseArmed {
            if let lastScrapePulseTimestamp {
                let interval = timestamp - lastScrapePulseTimestamp

                if (0.07...0.42).contains(interval) {
                    scrapePulseCharge = min(1.0, scrapePulseCharge + 0.36)
                } else if interval < 0.70 {
                    scrapePulseCharge = min(1.0, scrapePulseCharge + 0.14)
                } else {
                    scrapePulseCharge = max(scrapePulseCharge, 0.08)
                }
            } else {
                scrapePulseCharge = max(scrapePulseCharge, 0.08)
            }

            lastScrapePulseTimestamp = timestamp
            scrapePulseArmed = false
        } else if sandingScore < lowThreshold {
            scrapePulseArmed = true
        }

        scrapePulseCharge = max(0, scrapePulseCharge - dt * 0.62)
        return ((scrapePulseCharge - 0.40) / 0.38).clamped(to: 0...1)
    }

    private func updateDustDirection(with acceleration: SIMD3<Double>, contact: Double) -> SIMD2<Double> {
        let screenAcceleration = SIMD2<Double>(acceleration.x, -acceleration.y)
        let screenMagnitude = length(screenAcceleration)

        guard screenMagnitude > 0.018 else {
            return dustDirection
        }

        let trailingDirection = -screenAcceleration / screenMagnitude
        let response = contact > 0.08 ? 0.24 : 0.10
        let blended = dustDirection * (1 - response) + trailingDirection * response

        if length(blended) > 0.001 {
            dustDirection = normalize(blended)
        }

        return dustDirection
    }

    private func smooth(_ current: Double, toward target: Double, rise: Double, fall: Double) -> Double {
        let factor = target > current ? rise : fall
        return current + (target - current) * factor
    }

    private func magnitude(_ vector: SIMD3<Double>) -> Double {
        sqrt(vector.x * vector.x + vector.y * vector.y + vector.z * vector.z)
    }
}
