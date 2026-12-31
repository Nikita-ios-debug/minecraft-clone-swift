import AVFoundation
import Foundation

final class SoundManager {
    static let shared = SoundManager()

    enum SoundType {
        case thud
        case pop
        case step
    }

    private let sampleRate: Float = 44100
    private let engine = AVAudioEngine()
    private let format: AVAudioFormat
    private var isSetup = false

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)
            ?? AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44100, channels: 1, interleaved: false)!
    }

    private func ensureEngine() {
        guard !isSetup else { return }
        isSetup = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        engine.prepare()
        try? engine.start()
    }

    func play(freq: Float, duration: Float = 0.1, type: SoundType = .thud) {
        ensureEngine()
        guard engine.isRunning else { return }

        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)

        let frameCount = AVAudioFrameCount(max(1, Int(sampleRate * duration)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else {
            engine.detach(player)
            return
        }
        buffer.frameLength = frameCount

        for i in 0..<Int(frameCount) {
            let t = Float(i) / sampleRate
            let env = Float(exp(-Double(t * (type == .pop ? 20 : 10))))
            let sample: Float
            switch type {
            case .thud:
                sample = sin(2 * Float.pi * freq * t) * env * 0.5
            case .pop:
                sample = (sin(2 * Float.pi * freq * t) + sin(2 * Float.pi * freq * 2 * t) * 0.5) * env * 0.3
            case .step:
                sample = Float.random(in: -1...1) * env * 0.3
            }
            channel[i] = sample
        }

        player.scheduleBuffer(buffer, at: nil, options: .interrupts) { [weak self] in
            DispatchQueue.main.async {
                self?.engine.detach(player)
            }
        }
        player.play()
    }

    func playBreak(_ type: BlockType) {
        let freq: Float
        switch type {
        case .stone, .brick: freq = 80
        case .wood: freq = 120
        case .glass: freq = 800
        default: freq = 100
        }
        play(freq: freq, duration: 0.12, type: type == .glass ? .pop : .thud)
    }

    func playPlace() {
        play(freq: 150, duration: 0.08, type: .pop)
    }

    func playStep() {
        play(freq: 70, duration: 0.06, type: .step)
    }

    func playJump() {
        play(freq: 200, duration: 0.1, type: .pop)
    }
}
