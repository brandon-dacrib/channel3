import CoreGraphics
import Foundation
import LibretroHostC

public enum BundledLibretroCore: String, CaseIterable, Sendable {
    case sameBoy
    case snes9x

    var frameworkName: String {
        switch self {
        case .sameBoy: "SameBoyCore"
        case .snes9x: "Snes9xCore"
        }
    }
}

public enum LibretroSessionError: LocalizedError, Equatable {
    case missingBundledCore(BundledLibretroCore)
    case startup(String)
    case loadROM(String)

    public var errorDescription: String? {
        switch self {
        case let .missingBundledCore(core):
            "The app-bundled \(core.rawValue) core is unavailable."
        case let .startup(message), let .loadROM(message):
            message
        }
    }
}

/// A single, main-actor libretro frontend for a compiled allowlist of modules.
/// ROM bytes are read locally and remain in process memory; no content or core is downloaded.
@MainActor
public final class LibretroSession: ObservableObject {
    @Published public private(set) var frame: CGImage?
    @Published public private(set) var framesRendered: UInt64 = 0
    @Published public private(set) var audioFramesQueued: UInt64 = 0
    @Published public private(set) var audioOutputError: String?

    // libretro owns process-global callback state. Access is confined to the
    // main actor; `unsafe` permits its deterministic teardown from deinit.
    private nonisolated(unsafe) var session: OpaquePointer?
    private var audioPlayer: LibretroAudioPlayer?

    /// The core path is derived from the signed application bundle; callers
    /// cannot select a module from a ROM, Documents, or network location.
    public convenience init(core: BundledLibretroCore, romURL: URL, systemDirectoryURL: URL, bundle: Bundle = .main) throws {
        let frameworkURL = bundle.bundleURL
            .appending(path: "Frameworks", directoryHint: .isDirectory)
            .appending(path: "\(core.frameworkName).framework", directoryHint: .isDirectory)
        let executableURL = frameworkURL
            .appending(path: core.frameworkName, directoryHint: .notDirectory)
        guard FileManager.default.fileExists(atPath: executableURL.path) else {
            throw LibretroSessionError.missingBundledCore(core)
        }
        try self.init(bundledCoreURL: executableURL, romURL: romURL, systemDirectoryURL: systemDirectoryURL)
    }

    private init(bundledCoreURL coreURL: URL, romURL: URL, systemDirectoryURL: URL) throws {
        var error = Array<CChar>(repeating: 0, count: 1_024)
        let created = coreURL.withUnsafeFileSystemRepresentation { corePath in
            systemDirectoryURL.withUnsafeFileSystemRepresentation { systemPath in
                romm5_libretro_create(corePath, systemPath, &error, error.count)
            }
        }
        guard let created else {
            throw LibretroSessionError.startup(errorMessage(error))
        }
        session = created

        let loaded = romURL.withUnsafeFileSystemRepresentation { romPath in
            romm5_libretro_load_rom(created, romPath, &error, error.count)
        }
        guard loaded else {
            romm5_libretro_destroy(created)
            session = nil
            throw LibretroSessionError.loadROM(errorMessage(error))
        }

        do {
            audioPlayer = try LibretroAudioPlayer(sampleRate: romm5_libretro_audio_sample_rate(created))
        } catch {
            audioOutputError = error.localizedDescription
        }
    }

    deinit {
        if let session { romm5_libretro_destroy(session) }
    }

    public func reset() {
        if let session { romm5_libretro_reset(session) }
    }

    public func step(_ input: GameInput = GameInput()) {
        guard let session else { return }
        let coreInput = Romm5LibretroInput(
            up: input.up, down: input.down, left: input.left, right: input.right,
            primary: input.primary, secondary: input.secondary,
            tertiary: input.tertiary, quaternary: input.quaternary,
            left_shoulder: input.leftShoulder, right_shoulder: input.rightShoulder,
            start: input.start, select: input.select
        )
        guard romm5_libretro_run(session, coreInput) else { return }
        publishFrame(session)
        enqueueAudio(session)
    }

    private func publishFrame(_ session: OpaquePointer) {
        let width = Int(romm5_libretro_frame_width(session))
        let height = Int(romm5_libretro_frame_height(session))
        let pitch = Int(romm5_libretro_frame_pitch(session))
        guard let pixels = romm5_libretro_frame(session), width > 0, height > 0, pitch >= width * 4 else { return }
        let data = Data(bytes: pixels, count: pitch * height)
        frame = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: pitch,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: CGDataProvider(data: data as CFData)!,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
        framesRendered = romm5_libretro_frame_count(session)
    }

    private func enqueueAudio(_ session: OpaquePointer) {
        let frames = Int(romm5_libretro_pending_audio_frames(session))
        guard frames > 0 else { return }
        var samples = [Int16](repeating: 0, count: frames * 2)
        let copiedFrames = samples.withUnsafeMutableBufferPointer {
            romm5_libretro_copy_audio(session, $0.baseAddress, frames)
        }
        guard copiedFrames > 0 else { return }
        guard let audioPlayer else { return }
        audioPlayer.enqueue(interleavedStereoSamples: samples, frames: Int(copiedFrames))
        audioFramesQueued += UInt64(copiedFrames)
    }

    private func errorMessage(_ bytes: [CChar]) -> String {
        String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
