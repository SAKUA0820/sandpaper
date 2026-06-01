import Foundation

struct SandingSignal: Equatable {
    var intensity: Double
    var roughness: Double
    var strokeSpeed: Double
    var contactConfidence: Double
    var dustDirectionX: Double
    var dustDirectionY: Double

    var isContacting: Bool {
        intensity > 0.040 && contactConfidence > 0.22
    }

    static let idle = SandingSignal(
        intensity: 0,
        roughness: 0.35,
        strokeSpeed: 0,
        contactConfidence: 0,
        dustDirectionX: -1,
        dustDirectionY: 0
    )
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
