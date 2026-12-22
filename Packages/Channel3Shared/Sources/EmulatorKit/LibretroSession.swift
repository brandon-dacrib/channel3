import CoreGraphics
import Foundation
import LibretroHostC

public struct GameInput: Sendable {
    public var up = false
    public var down = false
    public var left = false
    public var right = false
    public var primary = false
    public var secondary = false
    public var tertiary = false
    public var quaternary = false
    public var leftShoulder = false
    public var rightShoulder = false
    public var start = false
    public var select = false
    /// Analog sticks as -1…1 (positive Y is up, matching Game Controller
    /// framework axes) and the second shoulder pair. `up`…`right` carry the
    /// D-pad only; the session's `LibretroInputProfile` decides whether the
    /// left stick also steers (digital consoles) or stays analog (Nintendo 64).
    public var leftStickX: Float = 0
    public var leftStickY: Float = 0
    public var rightStickX: Float = 0
    public var rightStickY: Float = 0
    public var leftTrigger = false
    public var rightTrigger = false

    public init() {}

    /// libretro's analog range is -0x7FFF…0x7FFF with positive Y pointing
    /// down; the controller framework reports -1…1 with positive Y up.
    static func libretroAxis(_ value: Float, invert: Bool = false) -> Int16 {
        let clamped = max(-1, min(1, invert ? -value : value))
        return Int16((clamped * 0x7FFF).rounded())
    }
}

public enum BundledLibretroCore: String, CaseIterable, Sendable {
    case bsnes
    case blastem
    case gearsystem
    case fceumm
    case nestopia
    case gambatte
    case mgba
    case opera
    case puae
    case mame2003Plus
    case mame2003
    case fbneo
    case stella2014
    case atari800
    case prosystem
    case virtualJaguar
    case handy
    case viceX64sc
    case gearColeco
    case prboom
    case dosboxPure
    case mednafenNgp
    case melonds
    case desmume
    case mupen64plusNext
    case parallelN64
    case mednafenPcfx
    case mednafenPsxHw
    case pcsxRearmed
    case ppsspp
    case picodrive
    case mednafenPceFast
    case mednafenSaturn
    case yabause
    case mednafenVb
    case mednafenWswan

    public var frameworkName: String {
        switch self {
        case .bsnes: "BsnesCore"
        case .blastem: "BlastEmCore"
        case .gearsystem: "GearsystemCore"
        case .fceumm: "FCEummCore"
        case .nestopia: "NestopiaCore"
        case .gambatte: "GambatteCore"
        case .mgba: "MGbaCore"
        case .opera: "OperaCore"
        case .puae: "PUAECore"
        case .mame2003Plus: "MAME2003PlusCore"
        case .mame2003: "MAME2003Core"
        case .fbneo: "FBNeoCore"
        case .stella2014: "Stella2014Core"
        case .atari800: "Atari800Core"
        case .prosystem: "ProSystemCore"
        case .virtualJaguar: "VirtualJaguarCore"
        case .handy: "HandyCore"
        case .viceX64sc: "ViceX64scCore"
        case .gearColeco: "GearColecoCore"
        case .prboom: "PrBoomCore"
        case .dosboxPure: "DOSBoxPureCore"
        case .mednafenNgp: "MednafenNGPCore"
        case .melonds: "MelonDSCore"
        case .desmume: "DeSmuMECore"
        case .mupen64plusNext: "Mupen64PlusNextCore"
        case .parallelN64: "ParallelN64Core"
        case .mednafenPcfx: "MednafenPCFXCore"
        case .mednafenPsxHw: "MednafenPSXHWCore"
        case .pcsxRearmed: "PCSXReARMedCore"
        case .ppsspp: "PPSSPPCore"
        case .picodrive: "PicoDriveCore"
        case .mednafenPceFast: "MednafenPCEFastCore"
        case .mednafenSaturn: "MednafenSaturnCore"
        case .yabause: "YabauseCore"
        case .mednafenVb: "MednafenVBCore"
        case .mednafenWswan: "MednafenWSwanCore"
        }
    }

    public var displayName: String {
        switch self {
        case .bsnes: "bsnes"
        case .blastem: "BlastEm"
        case .gearsystem: "Gearsystem"
        case .fceumm: "FCEUmm"
        case .nestopia: "Nestopia"
        case .gambatte: "Gambatte"
        case .mgba: "mGBA"
        case .opera: "Opera"
        case .puae: "PUAE"
        case .mame2003Plus: "MAME 2003-Plus"
        case .mame2003: "MAME 2003"
        case .fbneo: "FinalBurn Neo"
        case .stella2014: "Stella 2014"
        case .atari800: "Atari800"
        case .prosystem: "ProSystem"
        case .virtualJaguar: "Virtual Jaguar"
        case .handy: "Handy"
        case .viceX64sc: "VICE x64sc"
        case .gearColeco: "Gearcoleco"
        case .prboom: "PrBoom"
        case .dosboxPure: "DOSBox Pure"
        case .mednafenNgp: "Mednafen NGP"
        case .melonds: "melonDS"
        case .desmume: "DeSmuME"
        case .mupen64plusNext: "Mupen64Plus-Next"
        case .parallelN64: "Parallel N64"
        case .mednafenPcfx: "Mednafen PC-FX"
        case .mednafenPsxHw: "Mednafen PSX HW"
        case .pcsxRearmed: "PCSX-ReARMed"
        case .ppsspp: "PPSSPP"
        case .picodrive: "PicoDrive"
        case .mednafenPceFast: "Mednafen PCE"
        case .mednafenSaturn: "Mednafen Saturn"
        case .yabause: "Yabause"
        case .mednafenVb: "Mednafen VB"
        case .mednafenWswan: "Mednafen WonderSwan"
        }
    }

    /// The content extensions each core accepts, mirroring the `valid_extensions`
    /// line of its libretro info file. Used to pick the playable file out of a
    /// ROM archive; it is a preference rather than a gate, so an unrecognized
    /// extension still reaches the core.
    public var contentExtensions: [String] {
        switch self {
        case .bsnes: ["sfc", "smc", "swc", "fig", "bs", "st"]
        case .blastem: ["bin", "gen", "md", "smd"]
        case .gearsystem: ["sms", "gg", "sg", "bin", "rom"]
        case .fceumm, .nestopia: ["nes", "fds", "unf", "unif"]
        case .gambatte: ["gb", "gbc", "dmg"]
        case .mgba: ["gba", "gb", "gbc"]
        case .opera: ["iso", "bin", "chd", "cue"]
        // PUAE's info file lists `zip` only because RetroArch expands it first;
        // the core itself wants the disk image, so it is deliberately absent.
        case .puae: ["adf", "adz", "dms", "fdi", "ipf", "hdf", "hdz", "lha", "uae", "m3u", "cue", "ccd", "nrg", "mds", "iso", "chd"]
        case .mame2003Plus, .mame2003, .fbneo: ["zip", "7z", "chd"]
        case .stella2014: ["a26", "bin"]
        case .atari800: ["xex", "atr", "atx", "cdm", "cas", "bin", "a52"]
        case .prosystem: ["a78", "bin"]
        case .virtualJaguar: ["j64", "jag", "rom", "abs", "cof", "bin", "prg"]
        case .handy: ["lnx", "o"]
        case .viceX64sc: ["d64", "d71", "d80", "d81", "d82", "g64", "x64", "t64", "tap", "prg", "p00", "crt", "bin", "m3u", "nib", "vsf"]
        case .gearColeco: ["col", "cv", "bin", "rom"]
        case .prboom: ["wad", "iwad", "pwad", "lmp"]
        case .dosboxPure: ["zip", "dosz", "exe", "com", "bat", "iso", "cue", "ins", "img", "ima", "vhd", "m3u", "m3u8", "conf"]
        case .mednafenNgp: ["ngp", "ngc", "npc"]
        case .melonds: ["nds", "dsi"]
        case .desmume: ["nds", "bin"]
        case .mupen64plusNext, .parallelN64: ["n64", "v64", "z64", "bin", "ndd", "u1"]
        case .mednafenPcfx: ["cue", "ccd", "toc", "chd"]
        case .mednafenPsxHw: ["cue", "toc", "m3u", "ccd", "exe", "pbp", "chd"]
        case .pcsxRearmed: ["bin", "cue", "img", "mdf", "pbp", "toc", "cbn", "m3u", "chd"]
        case .ppsspp: ["elf", "iso", "cso", "prx", "pbp", "chd"]
        case .picodrive: ["bin", "gen", "smd", "md", "32x", "cue", "iso", "sms", "68k", "chd", "m3u"]
        case .mednafenPceFast: ["pce", "cue", "ccd", "iso", "img", "bin", "chd"]
        case .mednafenSaturn, .yabause: ["cue", "toc", "ccd", "m3u", "chd", "iso", "bin"]
        case .mednafenVb: ["vb", "vboy", "bin"]
        case .mednafenWswan: ["ws", "wsc", "pc2"]
        }
    }

    /// True when the core opens ZIP containers itself — MAME-family romsets are
    /// *defined* by their zip, and DOSBox Pure mounts one as a drive. Their
    /// content must be handed over untouched rather than expanded first.
    public var acceptsArchivedContent: Bool {
        contentExtensions.contains("zip")
    }

    /// System-directory firmware a core cannot boot without. Channel3 distributes
    /// no BIOS files and has no way for the user to supply them, so a core
    /// listed here can never run a game in this app and the platform must be
    /// blocked *before* launch rather than left to black-screen.
    ///
    /// Only cores verified against their vendored source appear here, and only
    /// hard requirements. Cores that fall back to a built-in replacement are
    /// deliberately absent even though their compatibility suffers for it:
    /// PCSX-ReARMed uses its HLE BIOS, melonDS its bundled FreeBIOS, PUAE the
    /// embedded AROS Kickstart, and VICE embeds the C64 KERNAL/BASIC/chargen
    /// outright. Those boot, so they stay playable.
    public var requiredBIOSFileNames: [String] {
        switch self {
        // Gearcoleco logs "BIOS not found" and keeps running, so a missing
        // BIOS reaches the user as a black screen rather than an error.
        case .gearColeco: ["colecovision.rom", "coleco.rom"]
        case .mednafenSaturn: ["sega_101.bin", "mpr-17933.bin"]
        case .mednafenPcfx: ["pcfx.rom"]
        default: []
        }
    }

    /// Whether this core needs firmware Channel3 does not and cannot provide.
    public var requiresExternalBIOS: Bool {
        !requiredBIOSFileNames.isEmpty
    }

    /// Cores that can only draw through an OpenGL ES / Vulkan context the
    /// host does not provide yet (docs/n64-support-plan.md); the library must
    /// not offer them for play until the hardware-render host lands.
    /// Mupen64Plus-Next is not listed: its Angrylion software RDP (pinned in
    /// `launchCoreOptions`) renders on the CPU, so it is playable now as a
    /// slow preview while GLideN64 waits for a GL context.
    public var requiresHardwareRenderer: Bool {
        switch self {
        case .parallelN64, .ppsspp: true
        default: false
        }
    }

    /// How the core reads the RetroPad; see `LibretroInputProfile`. Only
    /// Mupen64Plus-Next is translated. ParaLLEl N64 shares its input plugin
    /// lineage but is not offered for play, so it stays on the default until
    /// its mapping is verified against its own source.
    public var inputProfile: LibretroInputProfile {
        switch self {
        case .mupen64plusNext: .nintendo64
        default: .retroPad
        }
    }

    /// Core options the app pins before every load of this core, on top of
    /// the core's own declared defaults. Keys are the core's option names.
    public var launchCoreOptions: [String: String] {
        switch self {
        case .mupen64plusNext:
            // Angrylion is the CPU-side RDP: it hands the host ordinary pixel
            // frames, which is all the software frontend can present today.
            // HLE RSP and the cached interpreter are the only choices that
            // exist in the tvOS build (no JIT, ParaLLEl compiled out).
            // Angrylion needs an LLE RSP: asked for HLE, the core swaps the
            // renderer back to GLideN64 and then fails for want of a GL
            // context ("the bundled core rejected this ROM" in build 49).
            // CXD4 is the LLE RSP compiled in (LLE=1); ParaLLEl RSP needs a
            // JIT tvOS cannot run.
            [
                "mupen64plus-rdp-plugin": "angrylion",
                "mupen64plus-rsp-plugin": "cxd4",
                "mupen64plus-cpucore": "cached_interpreter",
                // "Independent C-button Controls": every N64 button gets its
                // own libretro id, which `LibretroInputProfile.nintendo64`
                // fills. Without it the core reserves libretro A/X for a
                // held-R2 C-button mode and physical A/X do nothing.
                "mupen64plus-alt-map": "True",
            ]
        default:
            [:]
        }
    }

    public func isAvailable(in bundle: Bundle = .main) -> Bool {
        let executableURL = bundle.bundleURL
            .appending(path: "Frameworks", directoryHint: .isDirectory)
            .appending(path: "\(frameworkName).framework", directoryHint: .isDirectory)
            .appending(path: frameworkName, directoryHint: .notDirectory)
        return FileManager.default.fileExists(atPath: executableURL.path)
    }
}

public enum LibretroSessionError: LocalizedError, Equatable {
    case missingBundledCore(BundledLibretroCore)
    case startup(String)
    case loadROM(String)

    public var errorDescription: String? {
        switch self {
        case let .missingBundledCore(core):
            "The app-bundled \(core.displayName) core is unavailable."
        case let .startup(message), let .loadROM(message):
            message
        }
    }
}

public enum LibretroSaveStateError: LocalizedError, Equatable {
    case unsupported
    case saveFailed
    case loadFailed

    public var errorDescription: String? {
        switch self {
        case .unsupported: "This emulator core does not support save points."
        case .saveFailed: "The emulator could not create a save point."
        case .loadFailed: "The emulator could not load that save point."
        }
    }
}

/// A single, main-actor libretro frontend for a compiled allowlist of modules.
/// ROM bytes are read locally and remain in process memory; no content or core is downloaded.
@MainActor
public final class LibretroSession: ObservableObject {
    @Published public private(set) var frame: CGImage?
    @Published public private(set) var framesRendered: UInt64 = 0
    /// The aspect ratio (width / height) the core intends its picture to be
    /// shown at, which is not the frame's pixel aspect: NES cores emit
    /// 256×240 and declare 4:3, because that is the shape of the picture a
    /// television drew from those pixels. Nil when the core declares none,
    /// in which case the frame's own aspect is the best available answer.
    /// Follows the core's later geometry changes (resolution switches).
    @Published public private(set) var displayAspectRatio: CGFloat?
    /// Audio frames handed to the output over the session's life (the
    /// running total, never the backlog). See `audioQueueDepthFrames` for
    /// what is actually waiting to play.
    @Published public private(set) var audioFramesScheduled: UInt64 = 0
    /// Audio frames the governor discarded to hold the queue under its
    /// ceiling. A handful over a session is timer jitter; a steady climb
    /// means the frontend is stepping faster than `framesPerSecond`.
    @Published public private(set) var audioFramesDropped: UInt64 = 0
    @Published public private(set) var audioOutputError: String?
    /// The options the core declared, with the value each currently has.
    /// Complete once the session exists (cores declare them in
    /// `retro_set_environment`); refreshed after `setOption`. Keys the app
    /// pins at launch are listed with `isPinnedByApp` set.
    @Published public private(set) var coreOptions: [CoreOption] = []
    /// The core's declared frame rate (`retro_system_timing.fps`), refreshed
    /// every step so a mid-game timing change (a PAL disc) is followed. The
    /// frontend must run `step` at this rate, not the display's.
    public private(set) var framesPerSecond: Double = 0
    /// The core's declared audio sample rate, refreshed every step.
    public private(set) var audioSampleRate: Double = 0

    // libretro owns process-global callback state. Access is confined to the
    // main actor; `unsafe` permits its deterministic teardown from deinit.
    /// How this core reads the RetroPad; every `step` translates through it.
    public let inputProfile: LibretroInputProfile
    /// The player's stick/D-pad override from the resolved controller
    /// profile; `.automatic` leaves the decision to `inputProfile`.
    public var stickMode: ControllerStickMode = .automatic
    private nonisolated(unsafe) var session: OpaquePointer?
    /// Where `setOption` persists, and the core it persists under; nil for
    /// a session opened from a bare module path (tests), which keeps nothing.
    private let coreOptionStore: CoreOptionStore?
    private let coreIdentifier: String?
    private let pinnedOptionKeys: Set<String>
    private var audioOutput: LibretroAudioOutput?
    private let makeAudioOutput: @MainActor (Double) throws -> LibretroAudioOutput
    private let audioGovernor = AudioQueueGovernor()

    /// Underruns and starved frames of outputs already closed (a core that
    /// changed its sample rate), so the totals below span the session.
    private var retiredAudioUnderruns: UInt64 = 0
    private var retiredAudioStarvedFrames: UInt64 = 0

    /// Audio frames queued and not yet rendered — the delay this queue adds
    /// between the picture and its sound, exclusive of the output device's
    /// own latency. Bounded by `AudioQueueGovernor`; the on-device tests
    /// assert on it.
    public var audioQueueDepthFrames: Int { audioOutput?.queuedFrames ?? 0 }
    /// Times the audio queue ran dry mid-play since the session opened. Each
    /// one is an audible gap followed by a rebuffer. A handful over a session
    /// is main-thread stalls; a steady climb means the core is being stepped
    /// too slowly for the audio it has to produce.
    public var audioUnderrunCount: UInt64 { retiredAudioUnderruns + (audioOutput?.underrunCount ?? 0) }
    /// The silence those underruns cost, in audio frames.
    public var audioStarvedFrames: UInt64 { retiredAudioStarvedFrames + (audioOutput?.starvedFrames ?? 0) }
    /// How much the queue must hold before playback (re)starts, in frames at
    /// the current timing.
    public var audioStartThresholdFrames: Int {
        audioGovernor.startFrames(sampleRate: audioSampleRate, framesPerSecond: framesPerSecond)
    }
    /// `audioQueueDepthFrames` in seconds at the output's sample rate.
    public var audioQueueDepthSeconds: TimeInterval {
        guard let audioOutput, audioOutput.sampleRate > 0 else { return 0 }
        return Double(audioOutput.queuedFrames) / audioOutput.sampleRate
    }
    /// The most audio the governor lets wait, in frames at the current timing.
    public var audioQueueCeilingFrames: Int {
        audioGovernor.ceilingFrames(sampleRate: audioSampleRate, framesPerSecond: framesPerSecond)
    }
    /// The audio counters on one line, for the log entry the app writes when
    /// play stops. A real session on the television is the one place no test
    /// reaches, and this is how it reports whether the queue ran dry or the
    /// governor discarded sound (`docs/audio-learnings.md` §9). Numbers only.
    public var audioHealthSummary: String {
        let produced = audioFramesScheduled + audioFramesDropped
        let droppedPercent = produced > 0 ? Double(audioFramesDropped) / Double(produced) * 100 : 0
        let milliseconds: (Double) -> Double = { [audioSampleRate] frames in
            audioSampleRate > 0 ? frames / audioSampleRate * 1_000 : 0
        }
        return String(
            format: "rate=%.0f fps=%.4f accepted=%llu dropped=%llu (%.2f%%) underruns=%llu starved=%.0f ms "
                + "depth=%.1f ms threshold=%.1f ms ceiling=%.1f ms",
            audioSampleRate, framesPerSecond, audioFramesScheduled, audioFramesDropped, droppedPercent,
            audioUnderrunCount, milliseconds(Double(audioStarvedFrames)),
            audioQueueDepthSeconds * 1_000, milliseconds(Double(audioStartThresholdFrames)),
            milliseconds(Double(audioQueueCeilingFrames))
        )
    }

    /// Loads a bundled core, runs its startup and teardown through the real
    /// host callbacks, and unloads it without any ROM content. Exists for
    /// per-core qualification tests.
    public static func probeBundledCore(_ core: BundledLibretroCore, systemDirectoryURL: URL, bundle: Bundle = .main) throws {
        guard core.isAvailable(in: bundle) else {
            throw LibretroSessionError.missingBundledCore(core)
        }
        let executableURL = bundle.bundleURL
            .appending(path: "Frameworks", directoryHint: .isDirectory)
            .appending(path: "\(core.frameworkName).framework", directoryHint: .isDirectory)
            .appending(path: core.frameworkName, directoryHint: .notDirectory)
        var error = Array<CChar>(repeating: 0, count: 1_024)
        let probed = executableURL.withUnsafeFileSystemRepresentation { corePath in
            systemDirectoryURL.withUnsafeFileSystemRepresentation { systemPath in
                channel3_libretro_probe(corePath, systemPath, &error, error.count)
            }
        }
        guard probed else {
            throw LibretroSessionError.startup(errorMessage(error))
        }
    }

    /// Exercises the core's retro_load_game entry point with a disposable
    /// probe file. A false result means the core rejected the intentionally
    /// minimal content; it is still useful because entering and returning from
    /// the real load routine catches device-only ABI and stack regressions.
    @discardableResult
    public static func probeBundledCoreLoad(
        _ core: BundledLibretroCore,
        systemDirectoryURL: URL,
        romURL: URL,
        bundle: Bundle = .main
    ) throws -> Bool {
        try probeBundledCoreLoadFailure(core, systemDirectoryURL: systemDirectoryURL, romURL: romURL, bundle: bundle) == nil
    }

    /// As `probeBundledCoreLoad`, but returns *why* the core refused the
    /// content (its last logged error, when it gave one), or `nil` when it
    /// loaded. Lets a qualification test distinguish "this is not a ROM" from
    /// "the host declined something the core needs" — Mupen64Plus-Next fails
    /// with "libretro frontend doesn't have OpenGL support" before it ever
    /// looks at the ROM when its renderer selection goes wrong.
    public static func probeBundledCoreLoadFailure(
        _ core: BundledLibretroCore,
        systemDirectoryURL: URL,
        romURL: URL,
        bundle: Bundle = .main
    ) throws -> String? {
        guard core.isAvailable(in: bundle) else {
            throw LibretroSessionError.missingBundledCore(core)
        }
        let executableURL = bundle.bundleURL
            .appending(path: "Frameworks", directoryHint: .isDirectory)
            .appending(path: "\(core.frameworkName).framework", directoryHint: .isDirectory)
            .appending(path: core.frameworkName, directoryHint: .notDirectory)
        var error = Array<CChar>(repeating: 0, count: 1_024)
        var loadedContent = false
        // Probe with the same pinned options as a real launch: the N64 core's
        // default renderer needs a GL context, so probing with defaults would
        // test a configuration the app never runs.
        let probed = withCoreOptions(core.launchCoreOptions) { options in
            executableURL.withUnsafeFileSystemRepresentation { corePath in
                systemDirectoryURL.withUnsafeFileSystemRepresentation { systemPath in
                    romURL.withUnsafeFileSystemRepresentation { romPath in
                        channel3_libretro_probe_load_with_options(
                            corePath, systemPath, romPath, options.baseAddress, options.count,
                            &loadedContent, &error, error.count
                        )
                    }
                }
            }
        }
        guard probed else {
            throw LibretroSessionError.startup(errorMessage(error))
        }
        if loadedContent { return nil }
        let reason = errorMessage(error)
        return reason.isEmpty ? "the bundled core rejected this ROM" : reason
    }

    /// The core path is derived from the signed application bundle; callers
    /// cannot select a module from a ROM, Documents, or network location.
    ///
    /// `coreOptions` are pinned on top of the core's `launchCoreOptions`
    /// before the ROM loads, so a caller can override a single option (a test
    /// selecting a renderer) without restating the core's defaults. Between
    /// the two sit the values the player chose in the gameplay menu on an
    /// earlier launch (`coreOptionStore`, minus the app-pinned keys), and
    /// `setOption` writes back to the same store.
    public convenience init(
        core: BundledLibretroCore,
        romURL: URL,
        systemDirectoryURL: URL,
        coreOptions: [String: String] = [:],
        coreOptionStore: CoreOptionStore? = CoreOptionStore(),
        bundle: Bundle = .main
    ) throws {
        guard core.isAvailable(in: bundle) else {
            throw LibretroSessionError.missingBundledCore(core)
        }
        let executableURL = bundle.bundleURL
            .appending(path: "Frameworks", directoryHint: .isDirectory)
            .appending(path: "\(core.frameworkName).framework", directoryHint: .isDirectory)
            .appending(path: core.frameworkName, directoryHint: .notDirectory)
        let stored = coreOptionStore?.launchValues(for: core) ?? [:]
        try self.init(
            bundledCoreURL: executableURL,
            romURL: romURL,
            systemDirectoryURL: systemDirectoryURL,
            coreOptions: core.launchCoreOptions
                .merging(stored) { _, chosen in chosen }
                .merging(coreOptions) { _, override in override },
            inputProfile: core.inputProfile,
            coreOptionStore: coreOptionStore,
            coreIdentifier: core.rawValue,
            pinnedOptionKeys: Set(core.launchCoreOptions.keys)
        )
    }

    /// Opens a libretro module directly from a filesystem path. `init(core:…)`
    /// derives that path from the signed app bundle; this seam also lets tests
    /// drive a purpose-built fixture core that the app never ships.
    init(
        bundledCoreURL coreURL: URL,
        romURL: URL,
        systemDirectoryURL: URL,
        coreOptions: [String: String] = [:],
        inputProfile: LibretroInputProfile = .retroPad,
        makeAudioOutput: @escaping @MainActor (Double) throws -> LibretroAudioOutput = { try LibretroAudioPlayer(sampleRate: $0) },
        coreOptionStore: CoreOptionStore? = nil,
        coreIdentifier: String? = nil,
        pinnedOptionKeys: Set<String> = []
    ) throws {
        self.inputProfile = inputProfile
        self.makeAudioOutput = makeAudioOutput
        self.coreOptionStore = coreOptionStore
        self.coreIdentifier = coreIdentifier
        self.pinnedOptionKeys = pinnedOptionKeys
        var error = Array<CChar>(repeating: 0, count: 1_024)
        // Options are pinned at creation: cores read them anywhere from
        // retro_init to the first retro_run, and the host must already have
        // the answer whenever they ask.
        let created = Self.withCoreOptions(coreOptions) { options in
            coreURL.withUnsafeFileSystemRepresentation { corePath in
                systemDirectoryURL.withUnsafeFileSystemRepresentation { systemPath in
                    channel3_libretro_create_with_options(
                        corePath, systemPath, options.baseAddress, options.count, &error, error.count
                    )
                }
            }
        }
        guard let created else {
            throw LibretroSessionError.startup(Self.errorMessage(error))
        }
        session = created

        let loaded = romURL.withUnsafeFileSystemRepresentation { romPath in
            channel3_libretro_load_rom(created, romPath, &error, error.count)
        }
        guard loaded else {
            channel3_libretro_destroy(created)
            session = nil
            throw LibretroSessionError.loadROM(Self.errorMessage(error))
        }

        refreshDisplayAspectRatio(created)
        refreshTiming(created)
        refreshCoreOptions(created)
        openAudioOutput(sampleRate: audioSampleRate)
    }

    /// Re-reads the declared options and their current answers from the
    /// host. The host's strings are copied out here; they are only promised
    /// to live until the core next declares its options.
    private func refreshCoreOptions(_ session: OpaquePointer) {
        var options: [CoreOption] = []
        let count = channel3_libretro_core_option_count(session)
        var info = Channel3LibretroCoreOptionInfo()
        for index in 0..<count where channel3_libretro_core_option_at(session, index, &info) {
            guard let key = info.key, let defaultValue = info.default_value else { continue }
            options.append(CoreOption(
                key: String(cString: key),
                description: info.description.map { String(cString: $0) } ?? "",
                choices: CoreOption.parseChoices(info.choices.map { String(cString: $0) } ?? ""),
                defaultValue: String(cString: defaultValue),
                value: info.current_value.map { String(cString: $0) } ?? String(cString: defaultValue),
                isPinnedByApp: pinnedOptionKeys.contains(String(cString: key))
            ))
        }
        coreOptions = options
    }

    /// Changes a declared option on the running core and remembers the
    /// choice for the core's next launch. The host reports the change through
    /// `GET_VARIABLE_UPDATE`, so a core that caches its options re-reads
    /// them on its next frame; options a core reads only during `retro_init`
    /// take effect on the next launch. Refuses keys the core did not declare,
    /// values it did not offer, and keys the app pins.
    @discardableResult
    public func setOption(key: String, value: String) -> Bool {
        guard let session, let option = coreOptions.first(where: { $0.key == key }) else { return false }
        guard !option.isPinnedByApp, option.choices.contains(value) else { return false }
        guard channel3_libretro_set_option(session, key, value) else { return false }
        if let coreOptionStore, let coreIdentifier {
            coreOptionStore.set(value == option.defaultValue ? nil : value, forKey: key, core: coreIdentifier)
        }
        refreshCoreOptions(session)
        return true
    }

    /// Puts every changeable option back to the core's default and forgets
    /// the stored choices.
    public func resetOptionsToDefaults() {
        guard let session else { return }
        for option in coreOptions where !option.isPinnedByApp && !option.isDefault {
            _ = channel3_libretro_set_option(session, option.key, option.defaultValue)
        }
        if let coreOptionStore, let coreIdentifier {
            coreOptionStore.removeAll(forCore: coreIdentifier)
        }
        refreshCoreOptions(session)
    }

    private func openAudioOutput(sampleRate: Double) {
        if let audioOutput {
            retiredAudioUnderruns += audioOutput.underrunCount
            retiredAudioStarvedFrames += audioOutput.starvedFrames
        }
        do {
            audioOutput = try makeAudioOutput(sampleRate)
            audioOutputError = nil
        } catch {
            audioOutput = nil
            audioOutputError = error.localizedDescription
        }
        applyAudioStartThreshold()
    }

    private func refreshTiming(_ session: OpaquePointer) {
        framesPerSecond = channel3_libretro_frames_per_second(session)
        audioSampleRate = channel3_libretro_audio_sample_rate(session)
        applyAudioStartThreshold()
    }

    /// The start threshold is so many video frames of audio, so it follows
    /// the core's timing — including a mid-game change of frame rate.
    private func applyAudioStartThreshold() {
        guard let audioOutput else { return }
        let threshold = audioGovernor.startFrames(sampleRate: audioOutput.sampleRate, framesPerSecond: framesPerSecond)
        if audioOutput.startThresholdFrames != threshold { audioOutput.startThresholdFrames = threshold }
    }

    /// Stops playback and discards queued audio. Call when gameplay pauses so
    /// nothing stale plays on resume and the engine is idle in the background.
    public func suspendAudio() {
        audioOutput?.suspend()
    }

    /// Restarts playback from an empty queue; sound returns once fresh audio
    /// has refilled it to the start threshold.
    public func resumeAudio() {
        audioOutput?.resume()
    }

    /// Marshals `[key: value]` into C option records whose strings stay
    /// alive for the duration of `body`; the host copies them.
    private static func withCoreOptions<Result>(
        _ options: [String: String],
        _ body: (UnsafeBufferPointer<Channel3LibretroCoreOption>) -> Result
    ) -> Result {
        let pairs = options.sorted { $0.key < $1.key }
        var cStrings: [UnsafeMutablePointer<CChar>] = []
        defer { cStrings.forEach { free($0) } }
        var records: [Channel3LibretroCoreOption] = []
        for (key, value) in pairs {
            let keyCopy = strdup(key)!
            let valueCopy = strdup(value)!
            cStrings.append(keyCopy)
            cStrings.append(valueCopy)
            records.append(Channel3LibretroCoreOption(key: keyCopy, value: valueCopy))
        }
        return records.withUnsafeBufferPointer(body)
    }

    deinit {
        if let session { channel3_libretro_destroy(session) }
    }

    public func reset() {
        if let session { channel3_libretro_reset(session) }
    }

    public func saveState() throws -> Data {
        guard let session else { throw LibretroSaveStateError.saveFailed }
        let size = channel3_libretro_serialize_size(session)
        guard size > 0 else { throw LibretroSaveStateError.unsupported }
        var state = Data(count: size)
        let saved = state.withUnsafeMutableBytes { bytes in
            guard let address = bytes.baseAddress else { return false }
            return channel3_libretro_serialize(session, address, size)
        }
        guard saved else { throw LibretroSaveStateError.saveFailed }
        return state
    }

    public func loadState(_ state: Data) throws {
        guard let session, !state.isEmpty else { throw LibretroSaveStateError.loadFailed }
        let loaded = state.withUnsafeBytes { bytes in
            guard let address = bytes.baseAddress else { return false }
            return channel3_libretro_unserialize(session, address, state.count)
        }
        guard loaded else { throw LibretroSaveStateError.loadFailed }
    }

    /// Cartridge battery-backed SRAM (`RETRO_MEMORY_SAVE_RAM`) — the game's
    /// persistent in-cartridge save, distinct from a full save-state snapshot.
    /// Returns `nil` when the core has no battery-backed memory (size 0). The
    /// bytes cross the EmulatorKit boundary as data; the app layer owns all
    /// RomM `/api/saves` I/O per the coordination rules.
    public func batterySave() -> Data? {
        guard let session else { return nil }
        let size = channel3_libretro_save_ram_size(session)
        guard size > 0 else { return nil }
        var data = Data(count: size)
        let copied = data.withUnsafeMutableBytes { bytes in
            guard let address = bytes.baseAddress else { return false }
            return channel3_libretro_copy_save_ram(session, address, size)
        }
        return copied ? data : nil
    }

    /// Restores previously captured battery SRAM into the running core. Returns
    /// `false` when there is no session, the core has no battery, or `data`'s
    /// length does not match the core's SRAM size — a mismatch means the save
    /// does not belong to this game/core, and is rejected rather than truncated.
    @discardableResult
    public func loadBatterySave(_ data: Data) -> Bool {
        guard let session, !data.isEmpty else { return false }
        return data.withUnsafeBytes { bytes in
            guard let address = bytes.baseAddress else { return false }
            return channel3_libretro_load_save_ram(session, address, data.count)
        }
    }

    public func step(_ input: GameInput = GameInput()) {
        step([input])
    }

    /// Advances one frame with one input snapshot per libretro player port.
    /// Only the first four snapshots are used, matching the conventional
    /// controller capacity on Apple platforms and in the C host bridge.
    public func step(_ inputs: [GameInput]) {
        guard let session else { return }
        let coreInputs = inputs.prefix(4).map { playerInput in
            let input = inputProfile.retroPadInput(for: playerInput, stickMode: stickMode)
            return Channel3LibretroInput(
                up: input.up, down: input.down, left: input.left, right: input.right,
                primary: input.primary, secondary: input.secondary,
                tertiary: input.tertiary, quaternary: input.quaternary,
                left_shoulder: input.leftShoulder, right_shoulder: input.rightShoulder,
                start: input.start, select: input.select,
                left_stick_x: GameInput.libretroAxis(input.leftStickX),
                left_stick_y: GameInput.libretroAxis(input.leftStickY, invert: true),
                right_stick_x: GameInput.libretroAxis(input.rightStickX),
                right_stick_y: GameInput.libretroAxis(input.rightStickY, invert: true),
                left_trigger: input.leftTrigger, right_trigger: input.rightTrigger
            )
        }
        let didRun = coreInputs.withUnsafeBufferPointer { buffer in
            channel3_libretro_run_inputs(session, buffer.baseAddress, buffer.count)
        }
        // The host reports "ran" as "has a frame"; audio is drained
        // regardless, so a core that produced sound without a picture this
        // step (or never draws, like the test fixture) is not left queueing.
        refreshTiming(session)
        enqueueAudio(session)
        guard didRun else { return }
        publishFrame(session)
    }

    private func publishFrame(_ session: OpaquePointer) {
        let width = Int(channel3_libretro_frame_width(session))
        let height = Int(channel3_libretro_frame_height(session))
        let pitch = Int(channel3_libretro_frame_pitch(session))
        guard let pixels = channel3_libretro_frame(session), width > 0, height > 0, pitch >= width * 4 else { return }
        let data = Data(bytes: pixels, count: pitch * height)
        frame = Self.makeFrameImage(pixels: data, width: width, height: height, pitch: pitch)
        framesRendered = channel3_libretro_frame_count(session)
        refreshDisplayAspectRatio(session)
    }

    private func refreshDisplayAspectRatio(_ session: OpaquePointer) {
        let reported = channel3_libretro_display_aspect_ratio(session)
        let ratio: CGFloat? = reported > 0 ? CGFloat(reported) : nil
        // Assigning a @Published property notifies even when unchanged, and
        // this runs once per frame.
        if ratio != displayAspectRatio { displayAspectRatio = ratio }
    }

    /// Builds the on-screen `CGImage` from the host's canonical 0x00RRGGBB
    /// frame buffer. Exposed for pixel-level rendering tests: the byte order
    /// and alpha handling here must stay in lockstep with the C converter, or
    /// colors come out swapped even when the raw conversion is correct.
    nonisolated static func makeFrameImage(pixels: Data, width: Int, height: Int, pitch: Int) -> CGImage? {
        guard width > 0, height > 0, pitch >= width * 4, pixels.count >= pitch * height,
              let provider = CGDataProvider(data: pixels as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: pitch,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    private func enqueueAudio(_ session: OpaquePointer) {
        let frames = Int(channel3_libretro_pending_audio_frames(session))
        guard frames > 0 else { return }
        var samples = [Int16](repeating: 0, count: frames * 2)
        let copiedFrames = samples.withUnsafeMutableBufferPointer {
            channel3_libretro_copy_audio(session, $0.baseAddress, frames)
        }
        guard copiedFrames > 0 else { return }
        // A core that switches timing mid-game (SET_SYSTEM_AV_INFO) can change
        // its sample rate; the output must be reopened at the new one or
        // everything plays at the wrong pitch and speed.
        if let audioOutput, audioSampleRate > 0, audioOutput.sampleRate != audioSampleRate {
            audioOutput.suspend()
            openAudioOutput(sampleRate: audioSampleRate)
        }
        guard let audioOutput else { return }
        let incoming = Int(copiedFrames)
        let plan = audioGovernor.plan(
            queuedFrames: audioOutput.queuedFrames,
            incomingFrames: incoming,
            sampleRate: audioOutput.sampleRate,
            framesPerSecond: framesPerSecond
        )
        if plan.dropFrames > 0 {
            audioFramesDropped += UInt64(plan.dropFrames)
        }
        guard plan.keepFrames > 0 else { return }
        let kept = plan.dropFrames > 0 ? Array(samples[(plan.dropFrames * 2)..<(incoming * 2)]) : samples
        let accepted = audioOutput.schedule(interleavedStereoSamples: kept, frames: plan.keepFrames)
        audioFramesScheduled += UInt64(accepted)
        // The governor's ceiling is far inside the output's capacity, so this
        // is not expected; if it happens it must still be counted.
        if accepted < plan.keepFrames { audioFramesDropped += UInt64(plan.keepFrames - accepted) }
    }

    private static func errorMessage(_ bytes: [CChar]) -> String {
        String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
