import EmulatorKit
import Romm5TV
import XCTest

/// Loads every bundled libretro core inside the running tvOS app and probes
/// it through the real host: dynamic load, symbol resolution, callback
/// registration, `retro_init`, and `retro_deinit`. ROM content comes only
/// from a paired RomM server, so content-level behavior is qualified per
/// core with real games; this test catches packaging, linkage, target, and
/// startup regressions for the whole core inventory on every test run.
final class BundledCoreSmokeTests: XCTestCase {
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
        .mednafenPceFast, .mednafenSaturn, .mednafenVb, .mednafenWswan
    ]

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
}
