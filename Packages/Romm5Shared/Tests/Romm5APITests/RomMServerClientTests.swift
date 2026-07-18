import Foundation
import Romm5API
import Romm5Domain
import XCTest

final class RomMServerClientTests: XCTestCase {
    func testGameplayPairingRequestsSaveWriteAccess() {
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("assets.read"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("assets.write"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("roms.user.write"))
    }

    func testUpdatesLastPlayedForLaunchedGame() async throws {
        let transport = StubTransport(statusCode: 200, body: "{}")
        let client = RomMServerClient(transport: transport)

        try await client.updateLastPlayed(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "secret",
            romID: 42
        )

        let request = await transport.lastRequest
        XCTAssertEqual(
            request?.url?.absoluteString,
            "https://romm.example.com/api/roms/42/props?update_last_played=true"
        )
        XCTAssertEqual(request?.httpMethod, "PUT")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer secret")
        XCTAssertEqual(request?.httpBody, Data("{}".utf8))
    }

    func testGetsMostRecentlyPlayedGameForOnePlatform() async throws {
        let transport = StubTransport(
            statusCode: 200,
            body: #"{"items":[],"total":0,"limit":1,"offset":0}"#
        )
        let client = RomMServerClient(transport: transport)

        _ = try await client.games(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "secret",
            query: RomMGameQuery(
                platformIDs: [7],
                lastPlayed: true,
                orderBy: "last_played",
                orderDirection: "desc",
                limit: 1
            )
        )

        let request = await transport.lastRequest
        let items = URLComponents(url: try XCTUnwrap(request?.url), resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(items?.first(where: { $0.name == "platform_ids" })?.value, "7")
        XCTAssertEqual(items?.first(where: { $0.name == "last_played" })?.value, "true")
        XCTAssertEqual(items?.first(where: { $0.name == "order_by" })?.value, "last_played")
        XCTAssertEqual(items?.first(where: { $0.name == "order_dir" })?.value, "desc")
        XCTAssertEqual(items?.first(where: { $0.name == "limit" })?.value, "1")
    }

    func testStartsRomM5DeviceAuthorization() async throws {
        let transport = StubTransport(statusCode: 201, body: """
        {
          "device_code":"secret-device-code",
          "user_code":"ABCD1234",
          "verification_path":"/pair/device",
          "verification_path_complete":"/pair/device?user_code=ABCD1234",
          "expires_in":600,
          "interval":5
        }
        """)
        let client = RomMServerClient(transport: transport)
        let origin = try ServerOrigin("https://example.com/romm")

        let authorization = try await client.beginDeviceAuthorization(
            origin: origin,
            clientDeviceIdentifier: "install-id",
            name: "romm5 on Apple TV",
            client: "romm5",
            platform: "tvOS",
            clientVersion: "1.0",
            requestedScopes: ["roms.read", "platforms.read"]
        )

        XCTAssertEqual(authorization.userCode, "ABCD1234")
        XCTAssertEqual(authorization.interval, 5)
        XCTAssertEqual(
            authorization.verificationURLComplete.absoluteString,
            "https://example.com/romm/pair/device?user_code=ABCD1234"
        )
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://example.com/romm/api/auth/device/init")
        XCTAssertEqual(request?.httpMethod, "POST")
        let body = try XCTUnwrap(request?.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["client_device_identifier"] as? String, "install-id")
        XCTAssertEqual(json["requested_scopes"] as? [String], ["roms.read", "platforms.read"])
    }

    func testDecodesApprovedDeviceAuthorizationPoll() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {
          "access_token":"rmm_secret",
          "device_id":"device-uuid",
          "scopes":["roms.read"],
          "expires_at":null
        }
        """)
        let client = RomMServerClient(transport: transport)

        let result = try await client.pollDeviceAuthorization(
            origin: ServerOrigin("https://romm.example.com"),
            deviceCode: "secret-device-code"
        )

        XCTAssertEqual(
            result,
            .approved(
                RomMAuthenticatedSession(
                    accessToken: "rmm_secret",
                    deviceID: "device-uuid",
                    scopes: ["roms.read"],
                    expiresAt: nil
                )
            )
        )
    }

    func testMapsPendingAndSlowDownPollErrors() async throws {
        let pending = RomMServerClient(
            transport: StubTransport(statusCode: 400, body: #"{"detail":"authorization_pending"}"#)
        )
        let slowDown = RomMServerClient(
            transport: StubTransport(statusCode: 400, body: #"{"detail":"slow_down"}"#)
        )
        let origin = try ServerOrigin("https://romm.example.com")

        let pendingResult = try await pending.pollDeviceAuthorization(origin: origin, deviceCode: "code")
        let slowDownResult = try await slowDown.pollDeviceAuthorization(origin: origin, deviceCode: "code")

        XCTAssertEqual(pendingResult, .pending)
        XCTAssertEqual(slowDownResult, .slowDown)
    }

    func testFetchesAndDecodesLibraryGamesWithBearerToken() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {
          "items":[{
            "id":42,
            "name":"Super Example",
            "fs_name_no_tags":"Super Example.sfc",
            "platform_display_name":"Super Nintendo",
            "platform_slug":"snes",
            "summary":"A fixture.",
            "path_cover_large":"/assets/cover.png",
            "created_at":"2026-07-16T00:00:00Z",
            "files":[{"id":43,"file_name":"Super Example.sfc","is_top_level":true}],
            "rom_user":{"favorite":true,"last_played":"2026-07-15T00:00:00Z"}
          }],
          "total":1,
          "limit":40,
          "offset":0
        }
        """)
        let client = RomMServerClient(transport: transport)
        let origin = try ServerOrigin("https://romm.example.com")

        let page = try await client.games(
            origin: origin,
            accessToken: "rmm_token",
            query: RomMGameQuery(searchTerm: "example")
        )

        XCTAssertEqual(page.items.first?.displayName, "Super Example")
        XCTAssertEqual(page.items.first?.favorite, true)
        let request = await transport.lastRequest
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertTrue(request?.url?.absoluteString.contains("search_term=example") == true)
        XCTAssertTrue(request?.url?.absoluteString.contains("with_files=true") == true)
    }

    func testUsesRomMPlatformDisplayNameAndLogo() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        [{
          "id":7,
          "slug":"snes",
          "fs_slug":"super-nintendo",
          "name":"Super Nintendo Entertainment System",
          "display_name":"Super Nintendo",
          "custom_name":"SNES",
          "rom_count":12,
          "url_logo":"/assets/platforms/snes/logo.png"
        }]
        """)
        let client = RomMServerClient(transport: transport)

        let platforms = try await client.platforms(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token"
        )

        XCTAssertEqual(platforms.first?.displayName, "Super Nintendo")
        XCTAssertEqual(platforms.first?.fsSlug, "super-nintendo")
        XCTAssertEqual(platforms.first?.logoPath, "/assets/platforms/snes/logo.png")
    }

    func testDownloadsAnAbsolutePlatformLogoFromTheAPIValue() async throws {
        let transport = StubTransport(statusCode: 200, body: "icon-data")
        let client = RomMServerClient(transport: transport)

        let data = try await client.artwork(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            path: "https://cdn.example.com/platforms/genesis.ico"
        )

        XCTAssertEqual(data, Data("icon-data".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://cdn.example.com/platforms/genesis.ico")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testDownloadsRomFileUsingAnEscapedSinglePathComponent() async throws {
        let transport = StubTransport(statusCode: 200, body: "rom-data")
        let client = RomMServerClient(transport: transport)
        let game = try JSONDecoder().decode(RomMGame.self, from: Data("""
        {
          "id":42,
          "fs_name_no_tags":"Super / Example.sfc",
            "platform_display_name":"Super Nintendo",
            "platform_slug":"snes",
            "created_at":"2026-07-16T00:00:00Z",
            "files":[
              {"id":41,"file_name":"Read Me.txt","is_top_level":false},
              {"id":84,"file_name":"Super / Example.sfc","is_top_level":true}
            ]
        }
        """.utf8))

        let data = try await client.romFile(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            game: game
        )

        XCTAssertEqual(data, Data("rom-data".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/roms/84/files/content/Super%20%2F%20Example.sfc")
    }

    func testValidatesRomM5Heartbeat() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"SYSTEM":{"VERSION":"5.0.0","SHOW_SETUP_WIZARD":false},"EXTRA":{"future":true}}
        """)
        let client = RomMServerClient(transport: transport)
        let origin = try ServerOrigin("https://romm.example.com")

        let heartbeat = try await client.validate(origin: origin)

        XCTAssertEqual(heartbeat.version, "5.0.0")
        XCTAssertFalse(heartbeat.setupRequired)
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/heartbeat")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), nil)
    }

    func testRejectsPreFiveServer() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"SYSTEM":{"VERSION":"4.9.0","SHOW_SETUP_WIZARD":false}}
        """)
        let client = RomMServerClient(transport: transport)

        do {
            _ = try await client.validate(origin: ServerOrigin("https://romm.example.com"))
            XCTFail("Expected an unsupported-version error")
        } catch {
            XCTAssertEqual(error as? RomMServerError, .unsupportedVersion("4.9.0"))
        }
    }

    func testRejectsNonHeartbeatJSON() async throws {
        let client = RomMServerClient(transport: StubTransport(statusCode: 200, body: "{}"))

        do {
            _ = try await client.validate(origin: ServerOrigin("https://romm.example.com"))
            XCTFail("Expected a non-RomM error")
        } catch {
            XCTAssertEqual(error as? RomMServerError, .notRomM)
        }
    }

    func testDiscoveryFindsRommLocalOnTheDocumentedContainerPort() async throws {
        let expected = try ServerOrigin("http://romm.local:8080")
        let validator = StubValidator(validOrigin: expected)
        let candidates = RomMServerDiscovery.candidates(searchDomains: [])
        let discovery = RomMServerDiscovery(
            validator: validator,
            candidates: candidates
        )

        let heartbeat = await discovery.discover()

        XCTAssertEqual(heartbeat?.origin, expected)
        XCTAssertEqual(heartbeat?.version, "5.0.0")
        let attempted = await validator.attemptedOrigins
        XCTAssertEqual(Set(attempted), Set(candidates))
    }

    func testDiscoveryReturnsNilWhenCandidatesAreNotRomM() async {
        let discovery = RomMServerDiscovery(validator: StubValidator(validOrigin: nil))

        let heartbeat = await discovery.discover()

        XCTAssertNil(heartbeat)
    }

    func testDiscoveryExpandsRommUsingDHCPSearchDomains() throws {
        let candidates = RomMServerDiscovery.candidates(
            searchDomains: ["dacrib.net", "example.internal."]
        )

        XCTAssertEqual(candidates.first, try ServerOrigin("https://romm.dacrib.net"))
        XCTAssertTrue(candidates.contains(try ServerOrigin("https://romm.example.internal")))
        XCTAssertTrue(candidates.contains(try ServerOrigin("https://romm.local")))
        XCTAssertTrue(candidates.contains(try ServerOrigin("https://romm")))
    }

    func testListsSavesForARom() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        [
          {
            "id":7,"rom_id":42,"file_name":"Zelda.srm","file_size_bytes":8192,
            "download_path":"/api/saves/7/content","emulator":"gambatte",
            "content_hash":"abc123","created_at":"2026-07-16T00:00:00Z",
            "updated_at":"2026-07-17T00:00:00Z"
          }
        ]
        """)
        let client = RomMServerClient(transport: transport)

        let saves = try await client.listSaves(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            romID: 42
        )

        XCTAssertEqual(saves.count, 1)
        let save = try XCTUnwrap(saves.first)
        XCTAssertEqual(save.id, 7)
        XCTAssertEqual(save.romID, 42)
        XCTAssertEqual(save.fileName, "Zelda.srm")
        XCTAssertEqual(save.emulator, "gambatte")
        XCTAssertEqual(save.contentHash, "abc123")
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/saves?rom_id=42")
        XCTAssertEqual(request?.httpMethod, "GET")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testDecodesSavesMissingNewerServerFields() async throws {
        // Older RomM 5.x builds omit content_hash/download_path/emulator; the
        // save must still decode rather than failing the whole response.
        let transport = StubTransport(statusCode: 200, body: """
        [{"id":1,"rom_id":9,"file_name":"Old.sav","file_size_bytes":512,
          "created_at":"2026-07-16T00:00:00Z","updated_at":"2026-07-16T00:00:00Z"}]
        """)
        let client = RomMServerClient(transport: transport)

        let saves = try await client.listSaves(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            romID: 9
        )
        let save = try XCTUnwrap(saves.first)

        XCTAssertNil(save.contentHash)
        XCTAssertNil(save.downloadPath)
        XCTAssertNil(save.emulator)
        XCTAssertEqual(save.fileName, "Old.sav")
    }

    func testDownloadsSaveContentByID() async throws {
        let transport = StubTransport(statusCode: 200, body: "battery-bytes")
        let client = RomMServerClient(transport: transport)

        let data = try await client.downloadSave(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            saveID: 7
        )

        XCTAssertEqual(data, Data("battery-bytes".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/saves/7/content")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testUploadsSaveAsMultipartWithQueryParams() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"id":7,"rom_id":42,"file_name":"Zelda.srm","file_size_bytes":8192,
         "emulator":"gambatte","created_at":"2026-07-17T00:00:00Z",
         "updated_at":"2026-07-17T00:00:00Z"}
        """)
        let client = RomMServerClient(transport: transport)

        let save = try await client.uploadSave(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            romID: 42,
            emulator: "gambatte",
            fileName: "Zelda.srm",
            data: Data("battery-bytes".utf8),
            overwrite: true
        )

        XCTAssertEqual(save.id, 7)
        let request = await transport.lastRequest
        // rom_id / emulator / overwrite ride as query params, not form fields.
        let url = try XCTUnwrap(request?.url)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/api/saves")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(query["rom_id"], "42")
        XCTAssertEqual(query["emulator"], "gambatte")
        XCTAssertEqual(query["overwrite"], "true")
        XCTAssertEqual(request?.httpMethod, "POST")

        // The body is multipart/form-data carrying the file under `saveFile`.
        let contentType = try XCTUnwrap(request?.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
        let body = try XCTUnwrap(request?.httpBody)
        let text = String(decoding: body, as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"saveFile\"; filename=\"Zelda.srm\""))
        XCTAssertTrue(text.contains("battery-bytes"))
    }

    func testUploadOmitsEmulatorQueryWhenBlank() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"id":1,"rom_id":5,"file_name":"a.sav","file_size_bytes":1,
         "created_at":"2026-07-17T00:00:00Z","updated_at":"2026-07-17T00:00:00Z"}
        """)
        let client = RomMServerClient(transport: transport)

        _ = try await client.uploadSave(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            romID: 5,
            emulator: "  ",
            fileName: "a.sav",
            data: Data([0x00]),
            overwrite: false
        )

        let request = await transport.lastRequest
        let components = try XCTUnwrap(URLComponents(url: try XCTUnwrap(request?.url), resolvingAgainstBaseURL: false))
        let names = Set((components.queryItems ?? []).map(\.name))
        XCTAssertFalse(names.contains("emulator"))
        XCTAssertTrue(names.contains("rom_id"))
    }

    // MARK: - BatterySaveSync decision rules

    private func makeSave(id: Int, emulator: String?, updatedAt: String) -> RomMSave {
        RomMSave(
            id: id, romID: 1, fileName: "g.srm", fileSizeBytes: 1,
            downloadPath: nil, emulator: emulator, contentHash: nil,
            createdAt: updatedAt, updatedAt: updatedAt
        )
    }

    func testRemoteToPullPrefersMatchingEmulatorThenRecency() {
        let saves = [
            makeSave(id: 1, emulator: "mgba", updatedAt: "2026-07-17T05:00:00Z"),
            makeSave(id: 2, emulator: "gambatte", updatedAt: "2026-07-16T00:00:00Z"),
            makeSave(id: 3, emulator: "gambatte", updatedAt: "2026-07-17T00:00:00Z"),
        ]
        // Matching emulator wins even though a newer save exists for another core.
        XCTAssertEqual(BatterySaveSync.remoteToPull(from: saves, emulatorTag: "gambatte")?.id, 3)
        // No tag match falls back to the most recently updated overall.
        XCTAssertEqual(BatterySaveSync.remoteToPull(from: saves, emulatorTag: "bsnes")?.id, 1)
        XCTAssertNil(BatterySaveSync.remoteToPull(from: [RomMSave](), emulatorTag: "gambatte"))
    }

    func testBytesToStagePrefersUnsyncedLocalCopy() {
        let local = Data("local".utf8)
        let remote = Data("remote".utf8)
        XCTAssertEqual(BatterySaveSync.bytesToStage(localStaged: local, remote: remote), local)
        XCTAssertEqual(BatterySaveSync.bytesToStage(localStaged: nil, remote: remote), remote)
        XCTAssertNil(BatterySaveSync.bytesToStage(localStaged: nil, remote: nil))
    }

    func testNeedsUploadOnlyWhenChangedAndNonEmpty() {
        let staged = Data("a".utf8)
        XCTAssertTrue(BatterySaveSync.needsUpload(current: Data("b".utf8), stagedAtLaunch: staged))
        XCTAssertFalse(BatterySaveSync.needsUpload(current: staged, stagedAtLaunch: staged))
        XCTAssertFalse(BatterySaveSync.needsUpload(current: Data(), stagedAtLaunch: staged))
        XCTAssertFalse(BatterySaveSync.needsUpload(current: nil, stagedAtLaunch: staged))
        // A fresh save where nothing was staged at launch must upload.
        XCTAssertTrue(BatterySaveSync.needsUpload(current: Data("new".utf8), stagedAtLaunch: nil))
        // A retained local artifact means the previous upload failed. Retry it
        // even if the game did not change the staged bytes this session.
        XCTAssertTrue(BatterySaveSync.needsUpload(current: staged, stagedAtLaunch: staged, pendingAtLaunch: true))
    }

    // MARK: - Save-state (/api/states) sync

    func testListsStatesForARom() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        [
          {"id":9,"rom_id":2,"file_name":"Super Mario Bros. (World) [x].state",
           "file_size_bytes":13760,"download_path":"/api/states/9/content",
           "emulator":"fceumm","created_at":"2026-07-18T00:20:08Z",
           "updated_at":"2026-07-18T00:20:08Z"}
        ]
        """)
        let client = RomMServerClient(transport: transport)

        let states = try await client.listStates(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            romID: 2
        )

        XCTAssertEqual(states.count, 1)
        XCTAssertEqual(states.first?.id, 9)
        XCTAssertEqual(states.first?.emulator, "fceumm")
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/states?rom_id=2")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testDownloadsStateContentByID() async throws {
        let transport = StubTransport(statusCode: 200, body: "snapshot-bytes")
        let client = RomMServerClient(transport: transport)

        let data = try await client.downloadState(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            stateID: 9
        )

        XCTAssertEqual(data, Data("snapshot-bytes".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/states/9/content")
    }

    func testUploadsStateAsMultipartUnderStateFile() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"id":9,"rom_id":2,"file_name":"smb.state","file_size_bytes":13760,
         "emulator":"fceumm","created_at":"2026-07-18T00:20:08Z",
         "updated_at":"2026-07-18T00:20:08Z"}
        """)
        let client = RomMServerClient(transport: transport)

        let state = try await client.uploadState(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            romID: 2,
            emulator: "fceumm",
            fileName: "smb.state",
            data: Data("snapshot-bytes".utf8)
        )

        XCTAssertEqual(state.id, 9)
        let request = await transport.lastRequest
        let components = try XCTUnwrap(URLComponents(url: try XCTUnwrap(request?.url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/api/states")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(query["rom_id"], "2")
        XCTAssertEqual(query["emulator"], "fceumm")
        // States have no overwrite flag — they accumulate server-side.
        XCTAssertNil(query["overwrite"])
        XCTAssertEqual(request?.httpMethod, "POST")
        let body = try XCTUnwrap(request?.httpBody)
        let text = String(decoding: body, as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"stateFile\"; filename=\"smb.state\""))
        XCTAssertTrue(text.contains("snapshot-bytes"))
    }

    func testRemoteToPullSelectsLatestStateByTag() {
        let states = [
            RomMState(id: 1, romID: 2, fileName: "a", fileSizeBytes: 1, downloadPath: nil, emulator: "fceumm", createdAt: "2026-07-18T00:10:00Z", updatedAt: "2026-07-18T00:10:00Z"),
            RomMState(id: 2, romID: 2, fileName: "b", fileSizeBytes: 1, downloadPath: nil, emulator: "fceumm", createdAt: "2026-07-18T00:20:00Z", updatedAt: "2026-07-18T00:20:00Z"),
        ]
        XCTAssertEqual(BatterySaveSync.remoteToPull(from: states, emulatorTag: "fceumm")?.id, 2)
    }

    /// Regression for save -> exit -> immediate relaunch: the RomM upload is
    /// asynchronous, so the server may still report an older snapshot. The
    /// durable local save point must win until RomM has something newer.
    func testStateResumePrefersNewerLocalSaveWhileUploadIsPending() {
        let olderRemote = Date(timeIntervalSince1970: 100)
        let justSavedLocal = Date(timeIntervalSince1970: 200)

        XCTAssertEqual(
            SaveStateResumeSync.choice(localModifiedAt: justSavedLocal, remoteUpdatedAt: olderRemote),
            .local
        )
        XCTAssertEqual(
            SaveStateResumeSync.choice(localModifiedAt: olderRemote, remoteUpdatedAt: justSavedLocal),
            .remote
        )
        XCTAssertEqual(
            SaveStateResumeSync.choice(localModifiedAt: justSavedLocal, remoteUpdatedAt: nil),
            .local
        )
    }
}

private actor StubValidator: RomMServerValidating {
    private let validOrigin: ServerOrigin?
    private(set) var attemptedOrigins: [ServerOrigin] = []

    init(validOrigin: ServerOrigin?) {
        self.validOrigin = validOrigin
    }

    func validate(origin: ServerOrigin) async throws -> RomMHeartbeat {
        attemptedOrigins.append(origin)
        guard origin == validOrigin else { throw RomMServerError.notRomM }
        return RomMHeartbeat(origin: origin, version: "5.0.0", setupRequired: false)
    }
}

private actor StubTransport: HTTPTransport {
    private let statusCode: Int
    private let body: Data
    private(set) var lastRequest: URLRequest?

    init(statusCode: Int, body: String) {
        self.statusCode = statusCode
        self.body = Data(body.utf8)
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lastRequest = request
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        return (body, response)
    }
}
