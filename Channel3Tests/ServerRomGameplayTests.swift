import CoreGraphics
import EmulatorKit
import Foundation
@testable import Channel3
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

    /// How many frames to advance before judging the picture.
    ///
    /// 180 frames (3s) was too short and produced a false "blank" for bsnes
    /// running ActRaiser, which was verified as fine by playing it: plenty of
    /// SNES and disc titles hold a black screen through BIOS/logo/init for
    /// several seconds before the first drawn frame. Judging a core during that
    /// window accuses it of a fault it does not have, so the floor is now 10s,
    /// with far longer for machines that boot to a prompt and *then* autostart
    /// from media (a C64 spends seconds in KERNAL boot and drive load).
    ///
    /// These are ceilings, not costs: `runUntilPicture` stops as soon as
    /// something is drawn, so a healthy core still finishes in a few frames.
    private static func framesPerGame(for core: BundledLibretroCore) -> Int {
        switch core {
        // Home computers: power-on ROM boot, then autostart from disk/tape.
        case .viceX64sc, .puae, .atari800, .dosboxPure: 1_800
        // Disc-based systems: BIOS/licence screens before anything is drawn.
        case .pcsxRearmed, .melonds: 1_200
        default: 600
        }
    }

    /// Steps the core up to `limit` frames, stopping early once it draws.
    /// Returning the moment there is a picture keeps a full-inventory run quick
    /// while still giving a slow booter its whole budget.
    @MainActor
    private func runUntilPicture(_ session: LibretroSession, limit: Int) -> Bool {
        for _ in 0..<limit {
            session.step(GameInput())
            if let frame = session.frame, FrameContentInspector.hasVisibleContent(frame) {
                return true
            }
        }
        return false
    }

    /// Whether the frame carries an actual picture. See `FrameContentInspector`
    /// — it is a named, separately tested type because every "this platform
    /// works" claim rests on it.
    private func frameHasVisibleContent(_ image: CGImage) -> Bool {
        FrameContentInspector.hasVisibleContent(image)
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
              let baseURL = URL(string: originString) else {
            throw XCTSkip("Set ROMM_ORIGIN (plus ROMM_TOKEN, or ROMM_USERNAME/ROMM_PASSWORD) to run the server-ROM device test.")
        }

        // The test host installs under its own bundle identifier so it sits
        // alongside the real app rather than replacing it, which also means it
        // cannot read the paired app's Keychain — a device already signed in to
        // RomM does not authenticate this test. Prefer a bearer token: it is
        // revocable and scoped, and the device-test script bakes whatever it is
        // given into the test bundle, where an account password does not belong.
        let client = RomMTestHTTPClient(baseURL: baseURL)
        let token: String
        if let suppliedToken = credential("ROMM_TOKEN") {
            token = suppliedToken
        } else if let username = credential("ROMM_USERNAME"),
                  let password = credential("ROMM_PASSWORD") {
            token = try await client.accessToken(username: username, password: password)
        } else {
            throw XCTSkip("Set ROMM_TOKEN, or ROMM_USERNAME and ROMM_PASSWORD, to run the server-ROM device test.")
        }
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
            .appending(path: "rs", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: systemDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: systemDirectory) }

        var failures: [String] = []
        var ran: [String] = []
        for (core, rom) in byCore.sorted(by: { $0.value.platformSlug < $1.value.platformSlug }) {
            // A dropped connection on one download must not abort the whole
            // inventory: losing 20 cores' coverage to one flaky transfer makes
            // the run useless and reads as a core failure when it is a network
            // failure. Record it against this core and carry on.
            let data: Data
            do {
                data = try await client.downloadROM(rom, accessToken: token)
            } catch {
                failures.append("\(core.rawValue): download failed (\(error.localizedDescription))")
                continue
            }
            let downloadURL = systemDirectory.appending(path: rom.fileName, directoryHint: .notDirectory)
            try data.write(to: downloadURL, options: .atomic)
            let stagingDirectory = systemDirectory
                .appending(path: "x\(core.rawValue.prefix(6))", directoryHint: .isDirectory)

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

            let label = "\(core.rawValue) [\(rom.platformSlug)/\(rom.fileName)]"
            do {
                // Any crash inside the core here aborts the whole run and points
                // straight at `core` — exactly the launch fault we are hunting.
                let session = try LibretroSession(core: core, romURL: romURL, systemDirectoryURL: systemDirectory)
                let drew = runUntilPicture(session, limit: Self.framesPerGame(for: core))
                if session.framesRendered == 0 {
                    failures.append("\(label): loaded but rendered no frames")
                } else if drew {
                    ran.append("\(core.rawValue) (\(session.framesRendered) frames)")
                } else {
                    // The failure this suite previously could not see: the core
                    // runs, but the screen is blank after a full boot window.
                    // Report what the frame actually held — "every sample
                    // #000000" and "every sample #6C5EB5" are different faults.
                    let detail = session.frame.map(FrameContentInspector.describe) ?? "no frame"
                    failures.append(
                        "\(label): ran \(session.framesRendered) frames but the picture stayed blank (\(detail))"
                    )
                }
            } catch {
                // A rejected load is not a crash, but it *is* a platform that
                // cannot be played: the user picks a game and gets an error.
                // Recording it as merely "exercised" is how PlayStation read as
                // fine here while failing in the app.
                failures.append("\(label): the core rejected this ROM (\(error.localizedDescription))")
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

    /// Issue #2: PlayStation audio lagged video by seconds because the frontend
    /// stepped the core at a flat 60 Hz and queued every sample it produced.
    /// Runs a server PlayStation title in real time — paced by `FramePacer`
    /// from the core's declared rate, exactly as the gameplay view does — for
    /// `TVOS_AUDIO_SYNC_SECONDS` (default 60) and asserts that the audio queue
    /// stays under the governor's ceiling and that the pacing itself is right:
    /// the core must have run the expected number of frames, and the governor
    /// must have had almost nothing to discard. A climbing drop count would
    /// mean the queue is being held down by trimming rather than by pacing.
    /// Since build 58 it also asserts the other edge: the queue must not run
    /// dry unless this loop itself stalled (`AudioOutputDeviceTests` is the
    /// content-free version of that check).
    @MainActor
    func testPlayStationAudioQueueStaysBoundedInRealTime() async throws {
        guard let originString = credential("ROMM_ORIGIN"),
              let baseURL = URL(string: originString) else {
            throw XCTSkip("Set ROMM_ORIGIN (plus ROMM_TOKEN, or ROMM_USERNAME/ROMM_PASSWORD) to run the PlayStation audio test.")
        }
        let client = RomMTestHTTPClient(baseURL: baseURL)
        let token: String
        if let suppliedToken = credential("ROMM_TOKEN") {
            token = suppliedToken
        } else if let username = credential("ROMM_USERNAME"),
                  let password = credential("ROMM_PASSWORD") {
            token = try await client.accessToken(username: username, password: password)
        } else {
            throw XCTSkip("Set ROMM_TOKEN, or ROMM_USERNAME and ROMM_PASSWORD, to run the PlayStation audio test.")
        }
        let core = BundledLibretroCore.pcsxRearmed
        try XCTSkipUnless(core.isAvailable(), "PCSX-ReARMed is not bundled in this build.")
        let roms = try await client.listROMs(accessToken: token)
        guard let rom = roms.first(where: { bundledCore(forRomMPlatformSlug: $0.platformSlug) == core }) else {
            XCTFail("The RomM server has no PlayStation ROM; the issue #2 fix stays unverified against real content.")
            return
        }

        let systemDirectory = FileManager.default.temporaryDirectory
            .appending(path: "ps", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: systemDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: systemDirectory) }
        let data = try await client.downloadROM(rom, accessToken: token)
        let downloadURL = systemDirectory.appending(path: rom.fileName, directoryHint: .notDirectory)
        try data.write(to: downloadURL, options: .atomic)
        let romURL = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: downloadURL,
            core: core,
            stagingDirectory: systemDirectory.appending(path: "x", directoryHint: .isDirectory)
        )

        let session = try LibretroSession(core: core, romURL: romURL, systemDirectoryURL: systemDirectory)
        XCTAssertNil(session.audioOutputError, "audio output must open for the queue to be measured")
        XCTAssertGreaterThan(session.framesPerSecond, 0, "the core must declare its frame rate")
        XCTAssertGreaterThan(session.audioSampleRate, 0)

        let duration = TimeInterval(credential("TVOS_AUDIO_SYNC_SECONDS").flatMap(Double.init) ?? 60)
        var pacer = FramePacer()
        let start = ProcessInfo.processInfo.systemUptime
        var tick = 0
        var peakDepth = 0
        var depthEachSecond: [Int] = []
        var lastSample = start
        var lastTick = start
        var stalls = 0
        while true {
            let now = ProcessInfo.processInfo.systemUptime
            if now - start >= duration { break }
            // A gap this long can drain the queue's three-frame margin
            // however well the queue behaves; PCSX-ReARMed's slower frames
            // make such gaps on this hardware.
            if now - lastTick > 0.040 { stalls += 1 }
            lastTick = now
            let frames = pacer.framesToRun(at: now, framesPerSecond: session.framesPerSecond)
            for _ in 0..<frames { session.step(GameInput()) }
            peakDepth = max(peakDepth, session.audioQueueDepthFrames)
            if now - lastSample >= 1 {
                depthEachSecond.append(session.audioQueueDepthFrames)
                lastSample = now
            }
            // Tick at 60 Hz on the same timeline as the gameplay view's clock;
            // a late tick is caught up by the pacer, not by this loop.
            tick += 1
            let nextTick = start + Double(tick) / 60
            let wait = nextTick - ProcessInfo.processInfo.systemUptime
            if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
        }

        let ceiling = session.audioQueueCeilingFrames
        let played = Int(session.audioFramesScheduled) - session.audioQueueDepthFrames
        let expectedFrames = duration * session.framesPerSecond
        print("[ServerRomGameplayTests] PlayStation audio: \(rom.fileName) fps=\(session.framesPerSecond) "
            + "rate=\(session.audioSampleRate) frames=\(session.framesRendered) scheduled=\(session.audioFramesScheduled) "
            + "played=\(played) dropped=\(session.audioFramesDropped) peakDepth=\(peakDepth) ceiling=\(ceiling) "
            + "underruns=\(session.audioUnderrunCount) starved=\(session.audioStarvedFrames) stalls=\(stalls) "
            + "depthEachSecond=\(depthEachSecond)")
        XCTAssertLessThanOrEqual(peakDepth, ceiling, "the audio queue grew past the governor's ceiling")
        // The ceiling is six video frames: 100 ms at 60 Hz, 120 ms for a PAL disc.
        XCTAssertLessThanOrEqual(
            session.audioQueueDepthSeconds, Double(ceiling) / session.audioSampleRate,
            "audio is still \(session.audioQueueDepthSeconds) s behind the picture after \(duration) s"
        )
        XCTAssertLessThanOrEqual(
            Int(session.audioUnderrunCount), stalls,
            "the audio queue ran dry \(session.audioUnderrunCount) times but this loop only stalled \(stalls) times"
        )
        XCTAssertGreaterThan(played, 0, "the player reported nothing played back, so the depth is not being measured")
        XCTAssertEqual(
            Double(session.framesRendered), expectedFrames, accuracy: expectedFrames * 0.05,
            "the core did not run in real time at its declared rate"
        )
        // Pacing, not trimming, must be what keeps the queue level: a 60 Hz
        // ticker on a 59.94 Hz core discards about 0.1 % without pacing.
        let produced = Double(session.audioFramesScheduled + session.audioFramesDropped)
        XCTAssertLessThan(
            Double(session.audioFramesDropped), produced * 0.01,
            "the governor discarded \(session.audioFramesDropped) of \(Int(produced)) frames; pacing is off"
        )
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
