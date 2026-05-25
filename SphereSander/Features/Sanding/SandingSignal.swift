import Foundation

struct SandingSignal: Equatable {
    var intensity: Double
    var roughness: Double
    var strokeSpeed: Double
    var contactConfidence: Double

    var isContacting: Bool {
        intensity > 0.018 && contactConfidence > 0.08
    }

    static let idle = SandingSignal(
        intensity: 0,
        roughness: 0.35,
        strokeSpeed: 0,
        contactConfidence: 0
    )
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
