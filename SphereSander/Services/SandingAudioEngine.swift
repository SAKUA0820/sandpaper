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
    private var dustNoise = 0.0
    private var woodBody = 0.0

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
            ? Float((0.024 + signal.intensity * 0.20).clamped(to: 0...0.26))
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
            let grainRate = 34.0 + roughness * 150.0
            let gateDepth = 0.28 + roughness * 0.42

            for frame in 0..<Int(frameCount) {
                self.currentAmplitude += (self.targetAmplitude - self.currentAmplitude) * 0.0018
                self.scrapePhase += (Double.pi * 2.0 * grainRate) / self.sampleRate

                if self.scrapePhase > Double.pi * 2.0 {
                    self.scrapePhase -= Double.pi * 2.0
                }

                let white = Double(self.nextWhiteNoise())
                self.dustNoise += (white - self.dustNoise) * (0.035 + roughness * 0.035)
                self.woodBody += (self.dustNoise - self.woodBody) * 0.018

                let grain = (sin(self.scrapePhase) + 1.0) * 0.5
                let gate = 1.0 - gateDepth + grain * gateDepth
                let fineDust = (white - self.dustNoise) * 0.055 * roughness
                let scrape = self.woodBody * 1.25 + self.dustNoise * 0.42 + fineDust
                let sample = Float(scrape * gate * Double(self.currentAmplitude)).clamped(to: -0.20...0.20)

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
