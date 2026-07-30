import CoreGraphics
import EmulatorKit
import Foundation
@testable import Romm5TV
import XCTest

/// On-device integration test: pulls real ROMs from the paired RomM server at
/// runtime (never bundled or committed), launches each on its mapped bundled
/// core, and steps frames on the Apple TV. This reaches the code a content-free
/// probe cannot — `retro_load_game` with a real cartridge, `retro_run`, and
/// `retro_get_system_av_info` — which is where a "crashes immediately on launch"
/// fault lives. A core that faults there takes down the test process, so the
/// run fails loudly and names the offending platform.
///
/// It is skipped unless the RomM credentials are provided in the environment,
/// so it never runs (or fails) on the simulator or in CI without a server:
///
///   ROMM_ORIGIN=https://your-romm ROMM_USERNAME=you ROMM_PASSWORD=… \
///     bash Scripts/test-tvos-device-cores.sh
///
/// The device-test script forwards those variables into the test runner and
/// selects this class. Credentials come only from the environment; nothing is
/// written to the repository.
final class ServerRomGameplayTests: XCTestCase {
    /// The cores this run is expected to cover. Anything bundled and not
    /// firmware-blocked must produce a real picture; a core that quietly has no
    /// ROM on the server is a coverage hole, not a pass. `requiresExternalBIOS`
    /// is the single source of truth for the skips (`BundledLibretroCore`), so
    /// the test and the app's launch gate can never disagree.
    private static func coresUnderTest() -> [BundledLibretroCore] {
        BundledLibretroCore.allCases.filter { $0.isAvailable() && !$0.requiresExternalBIOS }
    }

    /// How many frames to advance before judging the picture. A cartridge
    /// console draws within a handful of frames, but a machine that boots to a
    /// prompt and *then* autostarts media needs far longer: a C64 loading a
    /// `.d64` spends seconds in KERNAL boot and drive load before the game
    /// appears. Judging those at 180 frames would report a blank screen for a
    /// core that was merely still booting.
    private static func framesPerGame(for core: BundledLibretroCore) -> Int {
        switch core {
        // Home computers: power-on ROM boot, then autostart from disk/tape.
        case .viceX64sc, .puae, .atari800, .dosboxPure: 1_200
        default: 180
        }
    }

    /// Whether the frame carries an actual picture rather than one flat colour.
    /// This is the assertion the old `framesRendered > 0` check was missing: a
    /// core with no BIOS, a failed autostart, or a stalled CPU still calls
    /// `video_refresh` every frame, so counting frames proves only that the
    /// core is spinning — not that anything was drawn.
    ///
    /// A sparse grid is deliberate. The question is "is there any variation at
    /// all", so a few hundred samples answers it as well as a full scan and
    /// keeps the on-device run quick.
    private func frameHasVisibleContent(_ image: CGImage) -> Bool {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return false }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        let steps = 16
        var first: (UInt8, UInt8, UInt8)?
        for row in 0..<steps {
            for column in 0..<steps {
                let x = column * width / steps
                let y = row * height / steps
                let offset = (y * width + x) * 4
                let sample = (pixels[offset], pixels[offset + 1], pixels[offset + 2])
                guard let reference = first else {
                    first = sample
                    continue
                }
                if sample != reference { return true }
            }
        }
        return false
    }

    /// Reads a credential from, in order: the process environment and
    /// `-key value` launch arguments (both work on the simulator), then the
    /// test bundle's Info.plist. On a real device the system strips launch
    /// environment/arguments from an app it launches, so the Info.plist value —
    /// written into the built test bundle by the device-test script — is the
    /// mechanism that actually survives to the device.
    private func credential(_ key: String) -> String? {
        let candidates: [String?] = [
            ProcessInfo.processInfo.environment[key],
            UserDefaults.standard.string(forKey: key),
            Bundle(for: Self.self).object(forInfoDictionaryKey: key) as? String
        ]
        for candidate in candidates {
            if let value = candidate?.trimmingCharacters(in: .whitespaces), !value.isEmpty {
                return value
            }
        }
        return nil
    }

    @MainActor
    func testServerRomsLaunchAndRunFramesOnDevice() async throws {
        guard let originString = credential("ROMM_ORIGIN"),
              let username = credential("ROMM_USERNAME"),
              let password = credential("ROMM_PASSWORD"),
              let baseURL = URL(string: originString) else {
            throw XCTSkip("Set ROMM_ORIGIN, ROMM_USERNAME, and ROMM_PASSWORD to run the server-ROM device test.")
        }

        let client = RomMTestHTTPClient(baseURL: baseURL)
        let token = try await client.accessToken(username: username, password: password)
        let roms = try await client.listROMs(accessToken: token)
        XCTAssertFalse(roms.isEmpty, "The RomM server returned no ROMs to test.")

        // One representative game per bundled core, so adding more ROMs for an
        // already-covered platform does not lengthen the run.
        let expected = Set(Self.coresUnderTest())
        var byCore: [BundledLibretroCore: RomMTestHTTPClient.ROM] = [:]
        for rom in roms {
            guard let core = bundledCore(forRomMPlatformSlug: rom.platformSlug),
                  expected.contains(core),
                  byCore[core] == nil else { continue }
            byCore[core] = rom
        }
        XCTAssertFalse(byCore.isEmpty, "No server ROMs mapped to an available bundled core.")

        let systemDirectory = FileManager.default.temporaryDirectory
            .appending(path: "server-rom-system-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: systemDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: systemDirectory) }

        var failures: [String] = []
        var ran: [String] = []
        for (core, rom) in byCore.sorted(by: { $0.value.platformSlug < $1.value.platformSlug }) {
            let data = try await client.downloadROM(rom, accessToken: token)
            let downloadURL = systemDirectory.appending(path: rom.fileName, directoryHint: .notDirectory)
            try data.write(to: downloadURL, options: .atomic)
            let stagingDirectory = systemDirectory
                .appending(path: "expanded-\(UUID().uuidString)", directoryHint: .isDirectory)

            // Library ROMs are frequently stored zipped, so take the app's real
            // preparation path: the core must see exactly what it sees in the app.
            let romURL: URL
            do {
                romURL = try ServerConnectionCoordinator.playableURL(
                    forDownloadAt: downloadURL,
                    core: core,
                    stagingDirectory: stagingDirectory
                )
            } catch {
                ran.append("\(core.rawValue): archive unusable (\(error.localizedDescription))")
                try? FileManager.default.removeItem(at: downloadURL)
                continue
            }

            do {
                // Any crash inside the core here aborts the whole run and points
                // straight at `core` — exactly the launch fault we are hunting.
                let session = try LibretroSession(core: core, romURL: romURL, systemDirectoryURL: systemDirectory)
                let frames = Self.framesPerGame(for: core)
                for _ in 0..<frames { session.step(GameInput()) }
                let label = "\(core.rawValue) [\(rom.platformSlug)/\(rom.fileName)]"
                if session.framesRendered == 0 {
                    failures.append("\(label): loaded but rendered no frames")
                } else if let image = session.frame, frameHasVisibleContent(image) {
                    ran.append("\(core.rawValue) (\(session.framesRendered) frames)")
                } else {
                    // The failure this suite previously could not see: the core
                    // runs, but the screen is blank after a full boot window.
                    failures.append(
                        "\(label): ran \(session.framesRendered) frames but the picture stayed blank"
                    )
                }
            } catch {
                // A clean rejection is not a crash; record it but do not fail.
                ran.append("\(core.rawValue): load rejected (\(error.localizedDescription))")
            }
            try? FileManager.default.removeItem(at: downloadURL)
            try? FileManager.default.removeItem(at: stagingDirectory)
        }

        // A core with no ROM on the server is not a pass. Reporting it as a
        // failure is the point: VICE stayed unverified across five builds
        // precisely because an uncovered core produced no output at all.
        let uncovered = expected.subtracting(byCore.keys).map(\.rawValue).sorted()
        if !uncovered.isEmpty {
            failures.append(
                "no server ROM for \(uncovered.joined(separator: ", ")) — "
                    + "these cores ship but remain unverified against real content"
            )
        }

        print("[ServerRomGameplayTests] exercised: \(ran.sorted().joined(separator: ", "))")
        print("[ServerRomGameplayTests] skipped (needs BIOS we do not ship): "
            + BundledLibretroCore.allCases
                .filter { $0.isAvailable() && $0.requiresExternalBIOS }
                .map(\.rawValue).sorted().joined(separator: ", "))
        XCTAssertTrue(failures.isEmpty, "server-ROM gameplay failures: \(failures.joined(separator: "; "))")
    }
}

/// Minimal RomM REST client for the test only — deliberately independent of the
/// app's `RomMServerClient` so the test target needs no extra product linkage,
/// and independent of production layering (tests may orchestrate networking and
/// emulation together; app code must not).
private struct RomMTestHTTPClient {
    let baseURL: URL

    struct ROM {
        let platformSlug: String
        let fileID: Int
        let fileName: String
    }

    private struct TokenResponse: Decodable { let accessToken: String
        enum CodingKeys: String, CodingKey { case accessToken = "access_token" }
    }

    private struct ROMPage: Decodable {
        let items: [ROMRecord]
        struct ROMRecord: Decodable {
            let platformSlug: String
            let files: [FileRecord]
            enum CodingKeys: String, CodingKey { case platformSlug = "platform_slug"; case files }
        }
        struct FileRecord: Decodable {
            let id: Int
            let fileName: String
            enum CodingKeys: String, CodingKey { case id; case fileName = "file_name" }
        }
    }

    func accessToken(username: String, password: String) async throws -> String {
        var request = URLRequest(url: baseURL.appending(path: "api/token"))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = [
            URLQueryItem(name: "grant_type", value: "password"),
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password),
            URLQueryItem(name: "scope", value: "roms.read platforms.read")
        ]
        request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        let data = try await Self.data(for: request)
        return try JSONDecoder().decode(TokenResponse.self, from: data).accessToken
    }

    func listROMs(accessToken: String) async throws -> [ROM] {
        var components = URLComponents(url: baseURL.appending(path: "api/roms"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "limit", value: "500"),
            URLQueryItem(name: "with_files", value: "true")
        ]
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await Self.data(for: request)
        let page = try JSONDecoder().decode(ROMPage.self, from: data)
        return page.items.compactMap { record in
            guard let file = record.files.first else { return nil }
            return ROM(platformSlug: record.platformSlug, fileID: file.id, fileName: file.fileName)
        }
    }

    func downloadROM(_ rom: ROM, accessToken: String) async throws -> Data {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        let encoded = rom.fileName.addingPercentEncoding(withAllowedCharacters: allowed) ?? rom.fileName
        let url = baseURL.appending(path: "api/roms/\(rom.fileID)/files/content/\(encoded)")
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        return try await Self.data(for: request)
    }

    private static func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "RomMTestHTTPClient", code: code,
                          userInfo: [NSLocalizedDescriptionKey: "HTTP \(code) for \(request.url?.path ?? "?")"])
        }
        return data
    }
}
