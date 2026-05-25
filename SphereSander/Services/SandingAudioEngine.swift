import AudioToolbox
import AVFoundation
import Foundation

final class SandingAudioEngine {
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var noiseSeed: UInt64 = 0x1234ABCD55AA7711
    private var scrapePhase = 0.0
    private var sampleRate = 48_000.0
    private var currentAmplitude: Float = 0
    private var targetAmplitude: Float = 0
    private var targetRoughness: Float = 0.35

    func start() throws {
        if sourceNode == nil {
            makeSourceNode()
        }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
        #endif

        guard !engine.isRunning else { return }
        engine.prepare()
        try engine.start()
    }

    func stop() {
        targetAmplitude = 0
        currentAmplitude = 0
        engine.pause()
    }

    func update(with signal: SandingSignal) {
        targetAmplitude = signal.isContacting
            ? Float((0.035 + signal.intensity * 0.22).clamped(to: 0...0.28))
            : 0
        targetRoughness = Float(signal.roughness.clamped(to: 0...1))
    }

    private func makeSourceNode() {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        let source = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else {
                Self.clear(audioBufferList: audioBufferList, frameCount: frameCount)
                return noErr
            }

            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let roughness = Double(self.targetRoughness)
            let grainRate = 80.0 + roughness * 520.0
            let gateThreshold = 0.78 - roughness * 0.42

            for frame in 0..<Int(frameCount) {
                self.currentAmplitude += (self.targetAmplitude - self.currentAmplitude) * 0.0025
                self.scrapePhase += (Double.pi * 2.0 * grainRate) / self.sampleRate

                if self.scrapePhase > Double.pi * 2.0 {
                    self.scrapePhase -= Double.pi * 2.0
                }

                let gate = sin(self.scrapePhase) > gateThreshold ? 1.0 : 0.26
                let noise = Double(self.nextWhiteNoise())
                let filtered = noise * gate * Double(self.currentAmplitude)
                let sample = Float(filtered).clamped(to: -0.35...0.35)

                for bufferIndex in 0..<buffers.count {
                    guard let pointer = buffers[bufferIndex].mData?.assumingMemoryBound(to: Float.self) else {
                        continue
                    }
                    pointer[frame] = sample
                }
            }

            return noErr
        }

        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        sourceNode = source
    }

    private func nextWhiteNoise() -> Float {
        noiseSeed = noiseSeed &* 2862933555777941757 &+ 3037000493
        let value = Float((noiseSeed >> 40) & 0x00FF_FFFF) / Float(0x00FF_FFFF)
        return value * 2 - 1
    }

    private static func clear(audioBufferList: UnsafeMutablePointer<AudioBufferList>, frameCount: AVAudioFrameCount) {
        let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)

        for frame in 0..<Int(frameCount) {
            for bufferIndex in 0..<buffers.count {
                guard let pointer = buffers[bufferIndex].mData?.assumingMemoryBound(to: Float.self) else {
                    continue
                }
                pointer[frame] = 0
            }
        }
    }
}

private extension Float {
    func clamped(to range: ClosedRange<Float>) -> Float {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
