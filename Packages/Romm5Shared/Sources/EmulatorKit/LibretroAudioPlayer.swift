import AVFAudio
import Foundation

@MainActor
final class LibretroAudioPlayer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat

    init(sampleRate: Double) throws {
        let resolvedSampleRate = sampleRate > 0 ? sampleRate : 48_000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: resolvedSampleRate, channels: 2) else {
            throw LibretroAudioPlayerError.unavailable
        }
        self.format = format

        #if os(iOS) || os(tvOS)
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playback)
        try audioSession.setActive(true)
        #endif

        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.start()
        player.play()
    }

    func enqueue(interleavedStereoSamples samples: [Int16], frames: Int) {
        guard frames > 0,
              samples.count >= frames * 2,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channels = buffer.floatChannelData else { return }

        buffer.frameLength = AVAudioFrameCount(frames)
        for frame in 0..<frames {
            channels[0][frame] = Float(samples[frame * 2]) / 32_768
            channels[1][frame] = Float(samples[frame * 2 + 1]) / 32_768
        }
        player.scheduleBuffer(buffer)
    }
}

private enum LibretroAudioPlayerError: LocalizedError {
    case unavailable

    var errorDescription: String? { "Audio output could not be configured." }
}
