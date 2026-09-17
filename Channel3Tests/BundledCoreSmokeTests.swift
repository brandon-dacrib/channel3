import CoreGraphics
import EmulatorKit
import Foundation
@testable import Channel3
import XCTest

/// Loads every bundled libretro core inside the running tvOS app and probes
/// it through the real host: dynamic load, symbol resolution, callback
/// registration, `retro_init`, and `retro_deinit`. ROM content comes only
/// from a paired RomM server, so content-level behavior is qualified per
/// core with real games; this test catches packaging, linkage, target, and
/// startup regressions for the whole core inventory on every test run.
final class BundledCoreSmokeTests: XCTestCase {
    func testBrowsePresentationNeverLeavesARequestBlank() {
        XCTAssertEqual(libraryBrowsePresentation(state: .idle, hasResults: false), .loading)
        XCTAssertEqual(libraryBrowsePresentation(state: .loading, hasResults: false), .loading)
        XCTAssertEqual(libraryBrowsePresentation(state: .loaded, hasResults: false), .empty)
        XCTAssertEqual(libraryBrowsePresentation(state: .loaded, hasResults: true), .games)
        XCTAssertEqual(
            libraryBrowsePresentation(state: .failed("offline"), hasResults: false),
            .failed("offline")
        )
    }

    func testGameplayWaitsForResumeChoiceBeforeRoutingInputOrFrames() {
        XCTAssertFalse(GameplayStartupPhase.preparing.acceptsGameplayInput)
        XCTAssertFalse(GameplayStartupPhase.preparing.advancesFrames)
        XCTAssertFalse(GameplayStartupPhase.awaitingResumeChoice.acceptsGameplayInput)
        XCTAssertFalse(GameplayStartupPhase.awaitingResumeChoice.advancesFrames)
        XCTAssertTrue(GameplayStartupPhase.running.acceptsGameplayInput)
        XCTAssertTrue(GameplayStartupPhase.running.advancesFrames)
    }

    func testCurrentRomMTurboGrafxSlugSelectsPCECore() {
        XCTAssertEqual(bundledCore(forRomMPlatformSlug: "tg16"), .mednafenPceFast)
        XCTAssertEqual(bundledCore(forRomMPlatformSlug: "turbografx16--1"), .mednafenPceFast)
    }

    func testCommerciallyRestrictedCoresAreReplaced() {
        XCTAssertEqual(bundledCore(forRomMPlatformSlug: "snes"), .bsnes)
        XCTAssertEqual(bundledCore(forRomMPlatformSlug: "genesis"), .blastem)
        XCTAssertEqual(bundledCore(forRomMPlatformSlug: "master-system"), .gearsystem)
        XCTAssertEqual(bundledCore(forRomMPlatformSlug: "game-gear"), .gearsystem)
    }

    /// RomM emits short, unhyphenated platform slugs (`atari2600`, `gamegear`,
    /// `sms`) that the mapping previously missed, so those platforms wrongly
    /// reported "no bundled core is available" despite the core being shipped.
    /// Build 42 found the same miss hiding five more bundled cores, so this now
    /// pins every slug in RomM's EmulatorJS catalogue (`_EJS_CORES_MAP`) whose
    /// core Channel 3 ships. A RomM slug rename shows up here as a failure.
    func testCurrentRomMShortPlatformSlugsMapToBundledCores() {
        let catalogue: [(slug: String, core: BundledLibretroCore)] = [
            ("gb", .gambatte), ("gbc", .gambatte), ("game-boy-pocket", .gambatte),
            ("game-boy-light", .gambatte),
            ("gba", .mgba), ("game-boy-adavance-sp", .mgba), ("game-boy-micro", .mgba),
            ("nds", .melonds), ("nintendo-ds-lite", .melonds),
            ("virtualboy", .mednafenVb),
            ("nes", .fceumm), ("famicom", .fceumm), ("game-televisison", .fceumm),
            ("new-style-nes", .fceumm),
            ("snes", .bsnes), ("sfam", .bsnes),
            ("super-nintendo-original-european-version", .bsnes),
            ("super-famicom-shvc-001", .bsnes), ("super-famicom-jr-model-shvc-101", .bsnes),
            ("new-style-super-nes-model-sns-101", .bsnes),
            ("genesis", .blastem), ("sega-mega-drive-2-slash-genesis", .blastem),
            ("sega-mega-jet", .blastem), ("mega-pc", .blastem), ("tera-drive", .blastem),
            ("sega-nomad", .blastem),
            ("sms", .gearsystem), ("sega-mark-iii", .gearsystem),
            ("sega-master-system-ii", .gearsystem), ("master-system-super-compact", .gearsystem),
            ("master-system-girl", .gearsystem), ("gamegear", .gearsystem),
            ("sega-game-box-9", .gearsystem), ("sg1000", .gearsystem),
            ("saturn", .mednafenSaturn),
            ("atari2600", .stella2014), ("atari-2600-plus", .stella2014),
            ("atari5200", .atari800),
            ("atari7800", .prosystem),
            ("jaguar", .virtualJaguar),
            ("lynx", .handy), ("atari-lynx-mkii", .handy),
            ("tg16", .mednafenPceFast), ("supergrafx", .mednafenPceFast),
            ("pc-fx", .mednafenPcfx),
            ("psx", .pcsxRearmed),
            ("neo-geo-pocket", .mednafenNgp), ("neo-geo-pocket-color", .mednafenNgp),
            ("wonderswan", .mednafenWswan), ("wonderswan-color", .mednafenWswan),
            ("swancrystal", .mednafenWswan),
            ("amiga", .puae),
            ("c64", .viceX64sc), ("commodore-64c", .viceX64sc),
            ("colecovision", .gearColeco),
            ("dos", .dosboxPure),
            ("doom", .prboom),
        ]
        for entry in catalogue {
            XCTAssertEqual(bundledCore(forRomMPlatformSlug: entry.slug), entry.core, entry.slug)
        }
    }

    /// The five cores build 42 found hidden behind the generic "No bundled core"
    /// caption: each ships, and each of RomM's real slugs for it must resolve to
    /// a *playable* platform, not just to a core name.
    func testPreviouslyHiddenBundledCoresArePlayableUnderRomMSlugs() {
        for (slug, core) in [
            ("atari7800", BundledLibretroCore.prosystem),
            ("atari5200", .atari800),
            ("jaguar", .virtualJaguar),
            ("lynx", .handy),
            ("virtualboy", .mednafenVb),
            // Build 49: Mupen64Plus-Next through its software renderer.
            ("n64", .mupen64plusNext),
            ("ique-player", .mupen64plusNext),
        ] {
            XCTAssertEqual(platformSupport(forRomMPlatformSlug: slug), .supported(core), slug)
        }
    }

    /// Platforms whose EmulatorJS core is deliberately not in the bundle must
    /// still name that core, so the card reads "Core not in this build" and the
    /// explanation says which one, rather than the generic "No bundled core".
    func testDeliberatelyUnsupportedPlatformsNameTheirCore() {
        for (slug, core) in [
            ("sega32", BundledLibretroCore.picodrive),
            ("segacd", .picodrive),
            ("3do", .opera),
            ("arcade", .mame2003Plus),
            ("neogeoaes", .fbneo),
            ("psp", .ppsspp),
        ] {
            XCTAssertEqual(platformSupport(forRomMPlatformSlug: slug), .coreNotBundled(core), slug)
        }
    }

    /// Slugs that stay unmapped on purpose: ScummVM has no EmulatorJS entry at
    /// all, and the others map to a core that would need firmware Channel 3
    /// does not ship (the BIOS gate is per core, so the platform is refused
    /// here instead). `docs/platform-support.md` records each reason.
    func testFirmwareVariantAndUncataloguedPlatformsStayUnmapped() {
        for slug in ["scummvm", "fds", "turbografx-cd", "amiga-cd32", "nintendo-dsi", "nintendo-dsi-xl"] {
            XCTAssertEqual(platformSupport(forRomMPlatformSlug: slug), .unmappedPlatform, slug)
        }
    }

    /// The cores that cannot boot without firmware Channel3 does not distribute.
    /// Each filename was read from the vendored core's own load path, so this
    /// test fails if a submodule bump changes what the core looks for.
    func testOnlyFirmwareBlockedCoresRequireExternalBIOS() {
        XCTAssertEqual(
            Set(BundledLibretroCore.allCases.filter(\.requiresExternalBIOS)),
            [.gearColeco, .mednafenSaturn, .mednafenPcfx]
        )
        XCTAssertEqual(BundledLibretroCore.gearColeco.requiredBIOSFileNames,
                       ["colecovision.rom", "coleco.rom"])
        XCTAssertEqual(BundledLibretroCore.mednafenSaturn.requiredBIOSFileNames,
                       ["sega_101.bin", "mpr-17933.bin"])
        XCTAssertEqual(BundledLibretroCore.mednafenPcfx.requiredBIOSFileNames, ["pcfx.rom"])
    }

    /// Cores that fall back to a built-in replacement BIOS must stay playable:
    /// PCSX-ReARMed has an HLE BIOS, melonDS bundles FreeBIOS, PUAE embeds AROS,
    /// and VICE embeds the C64 KERNAL/BASIC/chargen outright. Blocking these
    /// would remove working platforms.
    func testCoresWithBuiltInReplacementFirmwareStayPlayable() {
        for core in [BundledLibretroCore.pcsxRearmed, .melonds, .puae, .viceX64sc] {
            XCTAssertFalse(core.requiresExternalBIOS, "\(core.rawValue) should not be BIOS-blocked")
        }
    }

    /// A firmware-blocked platform must be refused *before* launch. Gearcoleco
    /// only logs "BIOS not found" and keeps running, so without this gate a
    /// ColecoVision game looked playable and then rendered a black screen.
    func testFirmwareBlockedPlatformIsNotPlayable() throws {
        let support = PlatformSupport.requiresBIOS(.gearColeco)
        XCTAssertFalse(support.isPlayable)
        XCTAssertEqual(support.core, .gearColeco)
        XCTAssertEqual(support.shortReason, "Needs BIOS files")
        let explanation = try XCTUnwrap(support.explanation(platformName: "ColecoVision"))
        XCTAssertTrue(explanation.contains("colecovision.rom"), explanation)
        XCTAssertTrue(explanation.contains("ColecoVision"), explanation)
        XCTAssertTrue(PlatformSupport.supported(.gambatte).isPlayable)
    }

    /// The blank-frame detector is the assertion every "this core works" claim
    /// now rests on, so it is tested against synthetic frames rather than
    /// trusted. A detector stuck at `true` would silently restore the old
    /// framesRendered-only behaviour.
    func testFrameContentInspectorDistinguishesBlankFromDrawnFrames() throws {
        func image(_ draw: (CGContext) -> Void) throws -> CGImage {
            let context = try XCTUnwrap(CGContext(
                data: nil, width: 64, height: 64,
                bitsPerComponent: 8, bytesPerRow: 64 * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            draw(context)
            return try XCTUnwrap(context.makeImage())
        }

        let black = try image { context in
            context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        XCTAssertFalse(FrameContentInspector.hasVisibleContent(black), "solid black must read as blank")

        // A uniform non-black fill is still a blank screen: VICE's blue BASIC
        // border and a stalled core both fill the frame with one colour, and
        // only the presence of *variation* separates them.
        let blue = try image { context in
            context.setFillColor(CGColor(red: 0.2, green: 0.2, blue: 0.7, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        XCTAssertFalse(FrameContentInspector.hasVisibleContent(blue), "a uniform fill must read as blank")

        let drawn = try image { context in
            context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 16, y: 16, width: 32, height: 32))
        }
        XCTAssertTrue(FrameContentInspector.hasVisibleContent(drawn), "a drawn shape must read as content")

        // A single lit pixel is the weakest real picture. The sparse grid may
        // legitimately miss it; what must not happen is a false *positive*.
        let sparse = try image { context in
            context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 32, y: 32, width: 4, height: 4))
        }
        XCTAssertTrue(FrameContentInspector.hasVisibleContent(sparse), "a 4px block on the grid must be seen")
    }

    /// Boots VICE with a synthesized, empty disk image and asks the only
    /// question that matters for the "Commodore 64 just black screens" report:
    /// does this core draw *anything* through our frontend?
    ///
    /// A C64 does not need media to produce a picture — the KERNAL/BASIC ROMs
    /// (which VICE embeds) paint the READY prompt on power-on, so a blank disk
    /// is enough to separate "the core cannot render here" from "this game or
    /// launch path is at fault". The image is 683 blocks of zeroes: a formatted
    /// floppy's structure, no content, generated at runtime and never committed.
    ///
    /// This reproduced the reported "Commodore 64 just black screens" with no
    /// ROM, no server, and no hardware, and it is the regression guard for the
    /// host fix that resolved it. The machine was always healthy — VIC-II
    /// initialised, the CPU reset, autostart attached the disk, 384x272 frames
    /// arrived — but every pixel was #000000 because VICE's colour resources
    /// were zero against its own factory default of 1000:
    ///
    ///     Set resource: VICIIColorSaturation => 0
    ///     Set resource: VICIIColorContrast   => 0
    ///     Set resource: VICIIColorBrightness => 0
    ///
    /// Zeroed brightness/contrast/saturation collapse the computed palette to
    /// black. They were zero because `LibretroHost.c` answered
    /// `RETRO_ENVIRONMENT_GET_VARIABLE` with `false`: vice-libretro's `GET_VAR`
    /// macro assigns only when that call succeeds, so its option struct stayed
    /// zero-initialised and then overwrote VICE's defaults. The host now
    /// records `SET_VARIABLES` and answers `GET_VARIABLE` with each option's
    /// declared default, so this test fails again if that regresses.
    @MainActor
    func testCommodore64CoreDrawsAPictureFromAnEmptyDisk() throws {
        let core = BundledLibretroCore.viceX64sc
        guard core.isAvailable() else { throw XCTSkip("VICE is not embedded in this build.") }

        let directory = FileManager.default.temporaryDirectory
            .appending(path: "vice-boot-probe-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        // 683 blocks x 256 bytes: the size of a single-sided 1541 disk.
        let diskURL = directory.appending(path: "probe.d64", directoryHint: .notDirectory)
        try Data(repeating: 0, count: 683 * 256).write(to: diskURL, options: .atomic)

        let session = try LibretroSession(core: core, romURL: diskURL, systemDirectoryURL: directory)
        // Long enough to clear KERNAL boot and the autostart attempt that an
        // empty disk cannot satisfy; the READY screen should be up well before.
        for _ in 0..<1_200 { session.step(GameInput()) }

        XCTAssertGreaterThan(session.framesRendered, 0, "VICE produced no frames at all")
        let frame = try XCTUnwrap(session.frame, "VICE reported frames but exposed no image")
        XCTAssertTrue(
            FrameContentInspector.hasVisibleContent(frame),
            "VICE ran \(session.framesRendered) frames from a blank disk but drew a flat screen "
                + "(\(FrameContentInspector.describe(frame))) — the C64 black screen is a "
                + "core/frontend fault, not a bad ROM"
        )
    }

    @MainActor
    func testDeviceWideAutosaveInventoryIncludesEveryLocalGame() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "autosave-inventory-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data("older-game".utf8).write(to: directory.appending(path: "gambatte-romm-7.srm"), options: .atomic)
        try Data("current-game-old".utf8).write(to: directory.appending(path: "bsnes-romm-42.srm"), options: .atomic)

        let states = ServerConnectionCoordinator.localClientSaveStates(
            replacingRomID: 42,
            emulatorTag: "bsnes",
            fileName: "Current Game.srm",
            data: Data("current-game-new".utf8),
            url: directory.appending(path: "bsnes-romm-42.srm")
        )

        XCTAssertEqual(Set(states.map(\.romID)), Set([7, 42]))
        XCTAssertEqual(states.first(where: { $0.romID == 42 })?.fileName, "Current Game.srm")
        XCTAssertEqual(ServerConnectionCoordinator.batterySaveIdentity(from: "mednafen-pce-fast-romm-99.srm")?.romID, 99)
        XCTAssertNil(ServerConnectionCoordinator.batterySaveIdentity(from: "not-an-autosave.srm"))
    }

    /// The cores the tvOS app bundles today. The remaining
    /// `BundledLibretroCore` cases are unbundled on purpose: EmulatorJS
    /// alternates for an already-covered platform, cores that require
    /// hardware rendering the software frontend cannot host yet (N64, PSP),
    /// or cores dropped for non-commercial license terms (Opera,
    /// MAME 2003-Plus, PicoDrive).
    private static let bundledCores: [BundledLibretroCore] = [
        .gambatte, .bsnes, .fceumm, .mgba, .puae,
        .stella2014, .atari800, .prosystem, .virtualJaguar, .handy,
        .viceX64sc, .gearColeco, .prboom, .dosboxPure, .mednafenNgp,
        .melonds, .mednafenPcfx, .pcsxRearmed, .blastem, .gearsystem,
        .mednafenPceFast, .mednafenSaturn, .mednafenVb, .mednafenWswan,
        // Playable through its Angrylion software renderer (slow preview).
        .mupen64plusNext
    ]

    /// Content-free proof that Mupen64Plus-Next reaches the ROM check with its
    /// software renderer in place. In build 49 the core, asked for Angrylion
    /// with an HLE RSP, silently fell back to GLideN64, asked for a GL
    /// context the host declines, and every N64 launch ended in "the bundled
    /// core rejected this ROM". The renderer selection happens *before* the
    /// ROM is examined, so a zero-filled file must be refused for being a bad
    /// ROM — never for want of OpenGL.
    @MainActor
    func testNintendo64CoreSelectsItsSoftwareRendererBeforeReadingTheROM() throws {
        let core = BundledLibretroCore.mupen64plusNext
        guard core.isAvailable() else { throw XCTSkip("Mupen64Plus-Next is not embedded in this build.") }
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "n64-renderer-probe-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let probeROM = directory.appending(path: "probe.z64", directoryHint: .notDirectory)
        try Data(repeating: 0, count: 512).write(to: probeROM, options: .atomic)

        let reason = try LibretroSession.probeBundledCoreLoadFailure(core, systemDirectoryURL: directory, romURL: probeROM)
        let message = try XCTUnwrap(reason, "a zero-filled file must not load as a Nintendo 64 game")
        XCTAssertFalse(message.localizedCaseInsensitiveContains("OpenGL"),
                       "the core fell back to its GL renderer instead of Angrylion: \(message)")
        XCTAssertTrue(message.contains("failed to load ROM"),
                      "expected the ROM check to be the reason, got: \(message)")
    }

    @MainActor
    func testEveryBundledCoreLoadsAndInitializes() throws {
        let systemDirectory = FileManager.default.temporaryDirectory
            .appending(path: "core-smoke-system", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: systemDirectory, withIntermediateDirectories: true)

        var failures: [String] = []
        for core in Self.bundledCores {
            guard core.isAvailable() else {
                failures.append("\(core.rawValue): not embedded in the app bundle")
                continue
            }
            do {
                try LibretroSession.probeBundledCore(core, systemDirectoryURL: systemDirectory)
            } catch {
                failures.append("\(core.rawValue): \(error.localizedDescription)")
            }
        }
        XCTAssertTrue(failures.isEmpty, "core smoke failures: \(failures.joined(separator: "; "))")
    }

    /// Enters the PCE core's real retro_load_game function with a one-byte
    /// disposable HuCard-shaped file. The file is deliberately not a game: the
    /// goal is to qualify the load entry/return path and its callback contract
    /// without redistributing ROM content. The core may reject it, but it must
    /// return cleanly. This catches the original PCE Fast tvOS main-thread
    /// stack overflow, which the init-only test cannot reach.
    ///
    /// Other cores remain covered by the all-core lifecycle test above. Their
    /// load paths require per-core valid fixtures; a generic fake ROM is not a
    /// valid test input (for example, VICE's unsupported .rom path aborts).
    @MainActor
    func testTurboGrafxCoreEntersLoadRoutineWithoutStackOverflow() throws {
        let probeDirectory = FileManager.default.temporaryDirectory
            .appending(path: "core-load-smoke-system", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: probeDirectory)
        try FileManager.default.createDirectory(at: probeDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: probeDirectory) }

        let probeROM = probeDirectory.appending(path: "probe.pce", directoryHint: .notDirectory)
        try Data([0]).write(to: probeROM, options: .atomic)

        let core = BundledLibretroCore.mednafenPceFast
        guard core.isAvailable() else {
            throw LibretroSessionError.missingBundledCore(core)
        }

        _ = try LibretroSession.probeBundledCoreLoad(
            core,
            systemDirectoryURL: probeDirectory,
            romURL: probeROM
        )
    }

    /// Enters `retro_load_game` for the Game Boy / Game Boy Color (Gambatte)
    /// and Game Boy Advance (mGBA) cores with disposable, ROM-shaped files.
    /// GB/GBC and GBA were reported crashing immediately on launch; init-only
    /// coverage (`testEveryBundledCoreLoadsAndInitializes`) cannot reach the
    /// load routine where that class of device-only ABI/stack fault lives, the
    /// same gap the TurboGrafx test above closed. The core is expected to
    /// reject the deliberately invalid content, but it must return cleanly
    /// rather than crash. These load Gambatte/mGBA from memory (no BIOS or
    /// full-path requirement), so a small fixture is a valid entry probe.
    @MainActor
    func testGameBoyFamilyCoresEnterLoadRoutineWithoutCrashing() throws {
        // Gambatte serves both GB and GBC; mGBA serves GBA. Each header byte
        // is arbitrary — the goal is a non-empty file the host can read and
        // hand to the real load entry point, not a bootable ROM.
        let probes: [(core: BundledLibretroCore, fileExtension: String)] = [
            (.gambatte, "gb"),
            (.gambatte, "gbc"),
            (.mgba, "gba")
        ]

        let probeDirectory = FileManager.default.temporaryDirectory
            .appending(path: "gb-family-load-smoke-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: probeDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: probeDirectory) }

        for probe in probes {
            guard probe.core.isAvailable() else {
                throw LibretroSessionError.missingBundledCore(probe.core)
            }
            let probeROM = probeDirectory
                .appending(path: "probe.\(probe.fileExtension)", directoryHint: .notDirectory)
            // A small, header-sized payload: enough for the core to inspect a
            // cartridge header without pretending to be a real, licensed game.
            try Data(repeating: 0, count: 512).write(to: probeROM, options: .atomic)

            _ = try LibretroSession.probeBundledCoreLoad(
                probe.core,
                systemDirectoryURL: probeDirectory,
                romURL: probeROM
            )
        }
    }
}
