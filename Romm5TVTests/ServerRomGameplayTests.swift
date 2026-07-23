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
    /// Cores whose `retro_load_game` needs firmware we do not ship. Loading a
    /// ROM without it fails cleanly (a throw, not a crash), which is not the
    /// signal this test is looking for, so they are skipped rather than run.
    private static let requiresBIOS: Set<BundledLibretroCore> = [
        .pcsxRearmed, .melonds, .opera, .mednafenPcfx, .mednafenSaturn
    ]

    /// How many frames to advance per game. Startup crashes surface on the
    /// first frames or in AV-info, so a few seconds at 60 Hz is ample without
    /// making the on-device run long.
    private static let framesPerGame = 180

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
        var byCore: [BundledLibretroCore: RomMTestHTTPClient.ROM] = [:]
        for rom in roms {
            guard let core = bundledCore(forRomMPlatformSlug: rom.platformSlug),
                  core.isAvailable(),
                  !Self.requiresBIOS.contains(core),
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
                for _ in 0..<Self.framesPerGame { session.step(GameInput()) }
                if session.framesRendered == 0 {
                    failures.append("\(core.rawValue) [\(rom.platformSlug)/\(rom.fileName)]: loaded but rendered no frames")
                } else {
                    ran.append("\(core.rawValue) (\(session.framesRendered) frames)")
                }
            } catch {
                // A clean rejection is not a crash; record it but do not fail.
                ran.append("\(core.rawValue): load rejected (\(error.localizedDescription))")
            }
            try? FileManager.default.removeItem(at: downloadURL)
            try? FileManager.default.removeItem(at: stagingDirectory)
        }

        print("[ServerRomGameplayTests] exercised: \(ran.sorted().joined(separator: ", "))")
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
