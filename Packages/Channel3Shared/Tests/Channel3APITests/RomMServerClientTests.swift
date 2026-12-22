import Foundation
import Channel3API
import Channel3Domain
import XCTest

final class RomMServerClientTests: XCTestCase {
    func testGameplayPairingRequestsSaveWriteAccess() {
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("assets.read"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("assets.write"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("roms.user.write"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("collections.write"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("devices.read"))
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("devices.write"))
        // Console firmware uploaded to RomM; without it the BIOS content
        // endpoint answers 403 and Saturn/PC-FX/ColecoVision cannot boot.
        XCTAssertTrue(RomMGameplayClientScopes.requested.contains("firmware.read"))
    }

    func testUploadsACompletePlaySessionForThePairedDevice() async throws {
        let transport = StubTransport(statusCode: 201, body: #"{"results":[],"created_count":1,"skipped_count":0}"#)
        let client = RomMServerClient(transport: transport)
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        try await client.uploadPlaySessions(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "secret",
            deviceID: "apple-tv",
            sessions: [.init(romID: 42, startTime: start, endTime: start.addingTimeInterval(90), durationMS: 75_000)]
        )

        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/play-sessions")
        XCTAssertEqual(request?.httpMethod, "POST")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request?.httpBody)) as? [String: Any])
        XCTAssertEqual(json["device_id"] as? String, "apple-tv")
        let sessions = try XCTUnwrap(json["sessions"] as? [[String: Any]])
        XCTAssertEqual(sessions.first?["rom_id"] as? Int, 42)
        XCTAssertEqual(sessions.first?["save_slot"] as? String, "autosave")
        XCTAssertEqual(sessions.first?["duration_ms"] as? Int, 75_000)
    }

    func testNegotiatesAutosaveUsingHashAndDeviceIdentity() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"session_id":9,"operations":[{"action":"download","rom_id":42,"save_id":7,
        "file_name":"Zelda.srm","slot":"autosave","emulator":"gambatte","reason":"server newer",
        "server_updated_at":"2026-07-17T20:00:00Z","server_content_hash":"def"}],
        "total_upload":0,"total_download":1,"total_conflict":0,"total_no_op":0}
        """)
        let client = RomMServerClient(transport: transport)
        let bytes = Data("battery".utf8)

        let result = try await client.negotiate(
            origin: ServerOrigin("https://romm.example.com"), accessToken: "secret",
            deviceID: "apple-tv",
            saves: [.init(romID: 42, fileName: "Zelda.srm", slot: "autosave", emulator: "gambatte", data: bytes, updatedAt: Date(timeIntervalSince1970: 1_700_000_000))]
        )

        XCTAssertEqual(result.sessionID, 9)
        XCTAssertEqual(result.operations.first?.action, .download)
        let request = await transport.lastRequest
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request?.httpBody)) as? [String: Any])
        XCTAssertEqual(json["device_id"] as? String, "apple-tv")
        let save = try XCTUnwrap((json["saves"] as? [[String: Any]])?.first)
        XCTAssertEqual(save["slot"] as? String, "autosave")
        XCTAssertEqual(save["file_size_bytes"] as? Int, bytes.count)
        XCTAssertEqual(save["content_hash"] as? String, "f3d1701e1d575e1294786989517866986bc97343e07af63e201f46ba0be5806a")
    }

    func testUpdatesUserStatusWithoutSendingUnrelatedFields() async throws {
        let transport = StubTransport(statusCode: 200, body: "{}")
        let client = RomMServerClient(transport: transport)

        try await client.updateUserProperties(
            origin: ServerOrigin("https://romm.example.com"), accessToken: "secret",
            romID: 42, properties: .init(status: .completed100)
        )

        let request = await transport.lastRequest
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request?.httpBody)) as? [String: Any])
        XCTAssertEqual(json["status"] as? String, "completed_100")
        XCTAssertNil(json["now_playing"])
        XCTAssertNil(json["completion"])
    }

    func testFavoriteMutationUsesAtomicCollectionEndpoint() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"id":3,"name":"Favorites","description":"","rom_count":1,"rom_ids":[42],"is_favorite":true}
        """)
        let client = RomMServerClient(transport: transport)

        let collection = try await client.addROM(
            origin: ServerOrigin("https://romm.example.com"), accessToken: "secret",
            romID: 42, toCollectionID: 3
        )

        XCTAssertTrue(collection.isFavorite)
        XCTAssertEqual(collection.romIDs, [42])
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/collections/3/roms")
        XCTAssertEqual(request?.httpMethod, "POST")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request?.httpBody)) as? [String: Any])
        XCTAssertEqual(json["rom_ids"] as? [Int], [42])
    }

    func testCreatesTheCanonicalFavoriteCollection() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"id":3,"name":"Favorites","description":"","rom_count":0,"rom_ids":[],"is_favorite":true}
        """)
        let client = RomMServerClient(transport: transport)

        let collection = try await client.createFavoritesCollection(
            origin: ServerOrigin("https://romm.example.com"), accessToken: "secret"
        )

        XCTAssertTrue(collection.isFavorite)
        let request = await transport.lastRequest
        XCTAssertEqual(
            request?.url?.absoluteString,
            "https://romm.example.com/api/collections?is_favorite=true"
        )
        XCTAssertEqual(request?.httpMethod, "POST")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(request?.httpBody, Data("name=Favorites".utf8))
    }

    func testCompletesSyncWithOnlyActionableOperationCounts() async throws {
        let transport = StubTransport(statusCode: 200, body: "{}")
        let client = RomMServerClient(transport: transport)

        try await client.completeSync(
            origin: ServerOrigin("https://romm.example.com"), accessToken: "secret",
            sessionID: 9, completed: 2, failed: 1
        )

        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/sync/sessions/9/complete")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request?.httpBody)) as? [String: Int])
        XCTAssertEqual(json["operations_completed"], 2)
        XCTAssertEqual(json["operations_failed"], 1)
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

    func testUpdateStatePutsTheSnapshotInPlace() async throws {
        let transport = StubTransport(
            statusCode: 200,
            body: #"{"id":9,"rom_id":42,"file_name":"game [Auto].state","file_size_bytes":3,"updated_at":"2026-09-17T10:00:00Z","screenshot":{"download_path":"/api/raw/x.jpg"}}"#
        )
        let client = RomMServerClient(transport: transport)

        let state = try await client.updateState(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "secret",
            stateID: 9,
            data: Data([1, 2, 3]),
            fileName: "game [Auto].state",
            screenshot: Data([9])
        )

        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/states/9")
        XCTAssertEqual(request?.httpMethod, "PUT")
        XCTAssertTrue(request?.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let body = String(decoding: request?.httpBody ?? Data(), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"stateFile\""))
        XCTAssertTrue(body.contains("name=\"screenshotFile\""))
        XCTAssertEqual(state.id, 9)
        XCTAssertEqual(state.screenshotPath, "/api/raw/x.jpg")
    }

    func testSaveStateSlotsNameAndOrderStates() {
        XCTAssertEqual(SaveStateSlots.autoFileName(romFileName: "Wolfling.d64"), "Wolfling [Auto].state")

        let auto = RomMState(id: 1, romID: 1, fileName: "Wolfling [Auto].state", fileSizeBytes: 1, downloadPath: nil, emulator: "vice", createdAt: "", updatedAt: "2026-09-17T10:00:00Z")
        let manual = RomMState(id: 2, romID: 1, fileName: "Wolfling [2026-09-17 11-00-00].state", fileSizeBytes: 1, downloadPath: nil, emulator: "vice", createdAt: "", updatedAt: "2026-09-17T11:00:00Z")
        let other = RomMState(id: 3, romID: 1, fileName: "Wolfling [2026-09-17 12-00-00].state", fileSizeBytes: 1, downloadPath: nil, emulator: "ejs-vice", createdAt: "", updatedAt: "2026-09-17T12:00:00Z")

        XCTAssertTrue(SaveStateSlots.isAuto(auto))
        XCTAssertFalse(SaveStateSlots.isAuto(manual))
        // This emulator first, newest first; the other core's newer state last.
        XCTAssertEqual(SaveStateSlots.ordered([other, auto, manual], emulatorTag: "vice").map(\.id), [2, 1, 3])
        XCTAssertEqual(SaveStateSlots.autoSlot(in: [other, manual, auto], emulatorTag: "vice")?.id, 1)
        XCTAssertNil(SaveStateSlots.autoSlot(in: [manual], emulatorTag: "vice"))
    }

    func testHasStatesFilterIsSentOnlyWhenAsked() async throws {
        let transport = StubTransport(
            statusCode: 200,
            body: #"{"items":[],"total":0,"limit":60,"offset":0}"#
        )
        let client = RomMServerClient(transport: transport)

        _ = try await client.games(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "secret",
            query: RomMGameQuery(platformIDs: [7], limit: 60)
        )
        var request = await transport.lastRequest
        var items = URLComponents(url: try XCTUnwrap(request?.url), resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertNil(items?.first(where: { $0.name == "has_states" }))

        _ = try await client.games(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "secret",
            query: RomMGameQuery(platformIDs: [7], hasStates: true, orderBy: "id", orderDirection: "desc", limit: 60, offset: 120)
        )
        request = await transport.lastRequest
        items = URLComponents(url: try XCTUnwrap(request?.url), resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(items?.first(where: { $0.name == "has_states" })?.value, "true")
        XCTAssertEqual(items?.first(where: { $0.name == "offset" })?.value, "120")
        XCTAssertEqual(items?.first(where: { $0.name == "order_by" })?.value, "id")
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
            name: "Channel 3 on Apple TV",
            client: "Channel 3",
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

    /// RomM's platform payload carries the firmware uploaded for it, which is
    /// how a BIOS-dependent core learns it can boot without a second request.
    func testDecodesUploadedFirmwareFromThePlatformPayload() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        [{
          "id":9,
          "slug":"saturn",
          "name":"Sega Saturn",
          "rom_count":2,
          "firmware":[
            {"id":31,"platform_id":9,"file_name":"sega_101.bin","file_size_bytes":524288,"missing_from_fs":false},
            {"id":32,"platform_id":9,"file_name":"MPR-17933.BIN","file_size_bytes":524288,"missing_from_fs":true},
            {"id":33,"platform_id":9,"file_name":"notes.txt","file_size_bytes":12,"missing_from_fs":false}
          ]
        },{
          "id":10,
          "slug":"gb",
          "name":"Game Boy",
          "rom_count":5
        }]
        """)
        let client = RomMServerClient(transport: transport)

        let platforms = try await client.platforms(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token"
        )

        XCTAssertEqual(platforms[0].firmware.count, 3)
        // Case-insensitive on the name; a row RomM reports as missing from
        // disk cannot be downloaded so it does not count.
        XCTAssertEqual(
            platforms[0].firmware(matching: ["sega_101.bin", "mpr-17933.bin"]).map(\.id),
            [31]
        )
        XCTAssertEqual(platforms[1].firmware, [])
    }

    func testDownloadsFirmwareFromRomMsContentEndpoint() async throws {
        let transport = StubTransport(statusCode: 200, body: "bios-data")
        let client = RomMServerClient(transport: transport)
        let destination = FileManager.default.temporaryDirectory
            .appending(path: "firmware-download-\(UUID().uuidString)", directoryHint: .notDirectory)
        defer { try? FileManager.default.removeItem(at: destination) }

        try await client.downloadFirmware(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            firmware: RomMFirmware(id: 31, platformID: 9, fileName: "sega 101/x.bin"),
            to: destination
        )

        XCTAssertEqual(try Data(contentsOf: destination), Data("bios-data".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertEqual(
            request?.url?.absoluteString,
            "https://romm.example.com/api/firmware/31/content/sega%20101%2Fx.bin"
        )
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
        // The token is the paired server's credential. An image on another
        // host — RomM's `url_logo` points at a metadata provider's — is fetched
        // without it.
        XCTAssertNil(request?.value(forHTTPHeaderField: "Authorization"))
    }

    func testSendsTheTokenWithAnAbsoluteArtworkURLOnlyOnThePairedOrigin() async throws {
        let origin = try ServerOrigin("https://romm.example.com")

        let sameOrigin = StubTransport(statusCode: 200, body: "cover")
        _ = try await RomMServerClient(transport: sameOrigin).artwork(
            origin: origin,
            accessToken: "rmm_token",
            path: "https://romm.example.com/assets/romm/resources/roms/1/cover/big.png"
        )
        let sameOriginRequest = await sameOrigin.lastRequest
        XCTAssertEqual(sameOriginRequest?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")

        // Same host is not same origin: a different scheme or port, or a
        // host that merely starts with the paired one, gets no credential.
        for path in [
            "http://romm.example.com/assets/cover.png",
            "https://romm.example.com:8443/assets/cover.png",
            "https://romm.example.com.evil.test/assets/cover.png",
            "https://romm.example.com@evil.test/assets/cover.png",
        ] {
            let transport = StubTransport(statusCode: 200, body: "cover")
            _ = try await RomMServerClient(transport: transport).artwork(
                origin: origin, accessToken: "rmm_token", path: path
            )
            let request = await transport.lastRequest
            XCTAssertNil(request?.value(forHTTPHeaderField: "Authorization"), path)
        }
    }

    func testRefusesArtworkURLsThatAreNotHTTP() async throws {
        let origin = try ServerOrigin("https://romm.example.com")

        for path in ["file:///private/var/mobile/secret", "data:image/png;base64,AAAA", "ftp://romm.example.com/a.png"] {
            let transport = StubTransport(statusCode: 200, body: "x")
            do {
                _ = try await RomMServerClient(transport: transport).artwork(
                    origin: origin, accessToken: "rmm_token", path: path
                )
                XCTFail("\(path) should have been refused")
            } catch {
                XCTAssertEqual(error as? RomMAPIError, .invalidPayload, path)
            }
            let request = await transport.lastRequest
            XCTAssertNil(request, "no request may be made for \(path)")
        }
    }

    func testDownloadsArtworkWhoseServerPathNeedsEscaping() async throws {
        let transport = StubTransport(statusCode: 200, body: "cover")
        _ = try await RomMServerClient(transport: transport).artwork(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            path: "/assets/romm/resources/media/Pokémon Red (USA).png"
        )

        let request = await transport.lastRequest
        XCTAssertEqual(
            request?.url?.absoluteString,
            "https://romm.example.com/assets/romm/resources/media/Pok%C3%A9mon%20Red%20(USA).png"
        )
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testBatterySaveStagingNameIsAlwaysOnePathComponent() {
        XCTAssertEqual(
            BatterySaveSync.stagingFileName(emulatorTag: "gambatte", romID: 7),
            "gambatte-romm-7.srm"
        )
        // A tag relayed from another device is not this app's to trust.
        for tag in ["../../Library/Preferences/x", "/etc/passwd", "a\\b", "..", "a\u{0}b", "C:evil", "a\nb"] {
            let name = BatterySaveSync.stagingFileName(emulatorTag: tag, romID: 7)
            XCTAssertFalse(name.contains("/"), name)
            XCTAssertFalse(name.contains("\\"), name)
            XCTAssertFalse(name.unicodeScalars.contains { $0.value < 0x20 }, name)
            XCTAssertEqual((name as NSString).lastPathComponent, name)
            XCTAssertTrue(name.hasSuffix("-romm-7.srm"), name)
            // The pending-save scan skips hidden files.
            XCTAssertFalse(name.hasPrefix("."), name)
        }
        XCTAssertEqual(BatterySaveSync.stagingFileName(emulatorTag: ".hidden", romID: 7), "-hidden-romm-7.srm")
        XCTAssertEqual(BatterySaveSync.stagingFileName(emulatorTag: "", romID: 7), "unknown-romm-7.srm")
        XCTAssertLessThanOrEqual(
            BatterySaveSync.stagingFileName(emulatorTag: String(repeating: "x", count: 4_000), romID: 7).utf8.count,
            255
        )
    }

    func testDownloadsRomFileUsingAnEscapedSinglePathComponent() async throws {
        let transport = StubTransport(statusCode: 200, body: "rom-data")
        let client = RomMServerClient(transport: transport)
        let file = try JSONDecoder().decode(RomMGameFile.self, from: Data("""
        {"id":84,"file_name":"Super / Example.sfc","is_top_level":true}
        """.utf8))
        let destination = FileManager.default.temporaryDirectory
            .appending(path: "rom-download-\(UUID().uuidString)", directoryHint: .notDirectory)
        defer { try? FileManager.default.removeItem(at: destination) }

        let reported = ProgressRecorder()
        try await client.downloadROMFile(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            file: file,
            to: destination,
            progress: { reported.record($0) }
        )

        // The ROM lands on disk rather than coming back in memory.
        XCTAssertEqual(try Data(contentsOf: destination), Data("rom-data".utf8))
        XCTAssertEqual(reported.values.last, RomMDownloadProgress(bytesReceived: 8, totalBytes: 8, attempt: 1))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/roms/84/files/content/Super%20%2F%20Example.sfc")
    }

    func testFailedRomDownloadSurfacesTheServerErrorAndWritesNothing() async throws {
        let transport = StubTransport(statusCode: 404, body: #"{"detail":"ROM not found"}"#)
        let client = RomMServerClient(transport: transport)
        let file = try JSONDecoder().decode(RomMGameFile.self, from: Data("""
        {"id":84,"file_name":"Example.sfc","is_top_level":true}
        """.utf8))
        let destination = FileManager.default.temporaryDirectory
            .appending(path: "rom-download-\(UUID().uuidString)", directoryHint: .notDirectory)
        defer { try? FileManager.default.removeItem(at: destination) }

        do {
            try await client.downloadROMFile(
                origin: ServerOrigin("https://romm.example.com"),
                accessToken: "rmm_token",
                file: file,
                to: destination,
                progress: { _ in }
            )
            XCTFail("Expected the 404 to throw")
        } catch let error as RomMAPIError {
            XCTAssertEqual(error, .httpStatus(404, "ROM not found"))
        }

        // A JSON error body must never be left behind looking like a ROM.
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
    }

    // MARK: - Resumable downloads

    private func romFile() throws -> RomMGameFile {
        try JSONDecoder().decode(RomMGameFile.self, from: Data("""
        {"id":84,"file_name":"Example.sfc","is_top_level":true}
        """.utf8))
    }

    private func temporaryDestination() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "rom-download-\(UUID().uuidString)", directoryHint: .notDirectory)
    }

    private func retryingClient(
        _ transport: ScriptedDownloadTransport,
        attemptsWithoutProgress: Int = 3,
        backoff: [TimeInterval] = [1, 2],
        sleeps: SleepRecorder
    ) -> RomMServerClient {
        RomMServerClient(
            transport: transport,
            downloadRetryPolicy: RomMDownloadRetryPolicy(
                idleTimeout: 20,
                attemptsWithoutProgress: attemptsWithoutProgress,
                backoff: backoff,
                maximumAttempts: 10
            ),
            sleep: { sleeps.record($0) }
        )
    }

    func testResumesAnInterruptedRomDownloadWithARangeRequest() async throws {
        let transport = ScriptedDownloadTransport(steps: [
            .interrupt(afterWriting: "rom-", error: URLError(.timedOut)),
            .respond(status: 206, body: "data", headers: ["Content-Range": "bytes 4-7/8"])
        ])
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, sleeps: sleeps)
        let destination = temporaryDestination()
        defer { try? FileManager.default.removeItem(at: destination) }
        let reported = ProgressRecorder()

        try await client.downloadROMFile(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            file: try romFile(),
            to: destination,
            progress: { reported.record($0) }
        )

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "rom-data")
        let requests = await transport.requests
        XCTAssertEqual(requests.count, 2)
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "Range"))
        XCTAssertEqual(requests[1].value(forHTTPHeaderField: "Range"), "bytes=4-")
        XCTAssertEqual(requests[1].value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertEqual(requests[1].timeoutInterval, 20, "the policy's idle timeout, not the JSON request budget")
        // The interrupted attempt made progress, so only the first backoff step applied.
        XCTAssertEqual(sleeps.values, [1])
        XCTAssertTrue(
            reported.values.contains(RomMDownloadProgress(bytesReceived: 4, totalBytes: nil, attempt: 2)),
            "the retry announces itself before its first byte: \(reported.values)"
        )
        XCTAssertEqual(reported.values.last, RomMDownloadProgress(bytesReceived: 8, totalBytes: 8, attempt: 2))
    }

    func testGivesUpAfterTheAttemptsWithoutProgressBudget() async throws {
        let transport = ScriptedDownloadTransport(steps: Array(
            repeating: .interrupt(afterWriting: "", error: URLError(.timedOut)),
            count: 6
        ))
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, attemptsWithoutProgress: 3, backoff: [1, 2], sleeps: sleeps)
        let destination = temporaryDestination()

        do {
            try await client.downloadROMFile(
                origin: ServerOrigin("https://romm.example.com"),
                accessToken: "rmm_token",
                file: try romFile(),
                to: destination,
                progress: { _ in }
            )
            XCTFail("Expected the download to give up")
        } catch let error as RomMAPIError {
            guard case .network = error else { return XCTFail("unexpected \(error)") }
        }

        let requests = await transport.requests
        XCTAssertEqual(requests.count, 3, "three attempts, none of which delivered a byte")
        XCTAssertEqual(sleeps.values, [1, 2], "exponential backoff between them, none after the last")
    }

    func testAnAttemptThatDeliversBytesResetsTheFailureBudget() async throws {
        let transport = ScriptedDownloadTransport(steps: [
            .interrupt(afterWriting: "ab", error: URLError(.networkConnectionLost)),
            .interrupt(afterWriting: "", error: URLError(.timedOut)),
            .interrupt(afterWriting: "cd", error: URLError(.networkConnectionLost)),
            .interrupt(afterWriting: "", error: URLError(.timedOut)),
            .respond(status: 206, body: "ef", headers: ["Content-Range": "bytes 4-5/6"])
        ])
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, attemptsWithoutProgress: 2, backoff: [1, 2], sleeps: sleeps)
        let destination = temporaryDestination()
        defer { try? FileManager.default.removeItem(at: destination) }

        try await client.downloadROMFile(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            file: try romFile(),
            to: destination,
            progress: { _ in }
        )

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "abcdef")
        let ranges = await transport.requests.map { $0.value(forHTTPHeaderField: "Range") }
        XCTAssertEqual(ranges, [nil, "bytes=2-", "bytes=2-", "bytes=4-", "bytes=4-"])
        XCTAssertEqual(sleeps.values, [1, 1, 1, 1], "each quiet attempt is the first failure again after progress")
    }

    func testAStaleRangeStartsTheDownloadOverFromNothing() async throws {
        let transport = ScriptedDownloadTransport(steps: [
            .interrupt(afterWriting: "abc", error: URLError(.networkConnectionLost)),
            .respond(status: 416, body: #"{"detail":"Range Not Satisfiable"}"#, headers: [:]),
            .respond(status: 200, body: "fresh", headers: [:])
        ])
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, sleeps: sleeps)
        let destination = temporaryDestination()
        defer { try? FileManager.default.removeItem(at: destination) }

        try await client.downloadROMFile(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            file: try romFile(),
            to: destination,
            progress: { _ in }
        )

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "fresh")
        let ranges = await transport.requests.map { $0.value(forHTTPHeaderField: "Range") }
        XCTAssertEqual(ranges, [nil, "bytes=3-", nil])
    }

    func testAnHTTPErrorIsNotRetried() async throws {
        let transport = ScriptedDownloadTransport(steps: [
            .respond(status: 404, body: #"{"detail":"ROM not found"}"#, headers: [:]),
            .respond(status: 200, body: "never requested", headers: [:])
        ])
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, sleeps: sleeps)
        let destination = temporaryDestination()

        do {
            try await client.downloadROMFile(
                origin: ServerOrigin("https://romm.example.com"),
                accessToken: "rmm_token",
                file: try romFile(),
                to: destination,
                progress: { _ in }
            )
            XCTFail("Expected the 404 to throw")
        } catch let error as RomMAPIError {
            XCTAssertEqual(error, .httpStatus(404, "ROM not found"))
        }

        let requests = await transport.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertTrue(sleeps.values.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
    }

    func testCancellationIsNotRetried() async throws {
        let transport = ScriptedDownloadTransport(steps: [
            .cancel(afterWriting: "ro"),
            .respond(status: 206, body: "m-data", headers: [:])
        ])
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, sleeps: sleeps)
        let destination = temporaryDestination()
        defer { try? FileManager.default.removeItem(at: destination) }

        do {
            try await client.downloadROMFile(
                origin: ServerOrigin("https://romm.example.com"),
                accessToken: "rmm_token",
                file: try romFile(),
                to: destination,
                progress: { _ in }
            )
            XCTFail("Expected cancellation to propagate")
        } catch is CancellationError {
            // expected
        }

        let requests = await transport.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertTrue(sleeps.values.isEmpty)
    }

    func testFirmwareDownloadsResumeTheSameWay() async throws {
        let transport = ScriptedDownloadTransport(steps: [
            .interrupt(afterWriting: "bi", error: URLError(.timedOut)),
            .respond(status: 206, body: "os", headers: ["Content-Range": "bytes 2-3/4"])
        ])
        let sleeps = SleepRecorder()
        let client = retryingClient(transport, sleeps: sleeps)
        let firmware = RomMFirmware(id: 7, platformID: 1, fileName: "scph5501.bin", fileSizeBytes: 4)
        let destination = temporaryDestination()
        defer { try? FileManager.default.removeItem(at: destination) }

        try await client.downloadFirmware(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            firmware: firmware,
            to: destination
        )

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "bios")
        let requests = await transport.requests
        XCTAssertEqual(requests.map { $0.value(forHTTPHeaderField: "Range") }, [nil, "bytes=2-"])
        XCTAssertEqual(requests[0].url?.absoluteString, "https://romm.example.com/api/firmware/7/content/scph5501.bin")
    }

    func testBufferingTransportAppendsOn206AndReplacesOtherwise() async throws {
        let destination = temporaryDestination()
        defer { try? FileManager.default.removeItem(at: destination) }
        try Data("rom-".utf8).write(to: destination)
        let request = URLRequest(url: URL(string: "https://romm.example.com/api/roms/1/files/content/x")!)

        let partial = StubTransport(statusCode: 206, body: "data")
        let reported = ByteReportRecorder()
        let (_, partialError) = try await partial.download(request, to: destination) { bytes, total in
            reported.record(bytes, total)
        }
        XCTAssertNil(partialError)
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "rom-data")
        XCTAssertEqual(reported.values.last?.bytes, 8)
        XCTAssertEqual(reported.values.last?.total, 8)

        let full = StubTransport(statusCode: 200, body: "fresh")
        _ = try await full.download(request, to: destination) { _, _ in }
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "fresh")
    }

    func testDownloadProgressFractionAndCompletion() {
        XCTAssertNil(RomMDownloadProgress(bytesReceived: 10, totalBytes: nil).fraction)
        XCTAssertEqual(RomMDownloadProgress(bytesReceived: 25, totalBytes: 100).fraction, 0.25)
        XCTAssertEqual(RomMDownloadProgress(bytesReceived: 120, totalBytes: 100).fraction, 1)
        XCTAssertFalse(RomMDownloadProgress(bytesReceived: 100, totalBytes: nil).isComplete)
        XCTAssertTrue(RomMDownloadProgress(bytesReceived: 100, totalBytes: 100).isComplete)
        XCTAssertTrue(RomMDownloadProgress(bytesReceived: 1, totalBytes: 1, attempt: 3).isResumed)
    }

    func testRetryPolicyBackoffRepeatsItsLastStep() {
        let policy = RomMDownloadRetryPolicy(idleTimeout: 20, attemptsWithoutProgress: 6, backoff: [1, 2, 4, 8], maximumAttempts: 20)
        XCTAssertEqual((0...6).map(policy.delay(afterConsecutiveFailures:)), [1, 1, 2, 4, 8, 8, 8])
        XCTAssertEqual(RomMDownloadRetryPolicy.none.delay(afterConsecutiveFailures: 3), 0)
        // Roughly two and a half minutes of retrying before "Try Again" — longer
        // than the relay dropouts measured against the review server.
        let standard = RomMDownloadRetryPolicy.standard
        let worstCase = Double(standard.attemptsWithoutProgress) * standard.idleTimeout
            + (1..<standard.attemptsWithoutProgress).map(standard.delay(afterConsecutiveFailures:)).reduce(0, +)
        XCTAssertGreaterThanOrEqual(worstCase, 120)
        XCTAssertLessThanOrEqual(worstCase, 180)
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

    func testTypedAddressWithoutASchemeConnectsOverPlainHTTP() async throws {
        let expected = try ServerOrigin("http://192.168.1.50:8090")
        let validator = StubValidator(validOrigin: expected)

        let heartbeat = try await validator.validate(
            candidates: ServerOrigin.candidates(for: "192.168.1.50:8090")
        )

        XCTAssertEqual(heartbeat.origin, expected)
    }

    func testTypedAddressPrefersHTTPSWhenBothSchemesAnswer() async throws {
        let validator = StubValidator(validOrigin: nil, acceptsEverything: true)

        let heartbeat = try await validator.validate(
            candidates: ServerOrigin.candidates(for: "romm.example.com")
        )

        XCTAssertEqual(heartbeat.origin, try ServerOrigin("https://romm.example.com"))
    }

    func testTLSFailureExplainsHowToEnterAPlainHTTPServer() async {
        let transport = FailingTransport(error: URLError(.secureConnectionFailed))
        let client = RomMServerClient(transport: transport)

        do {
            _ = try await client.validate(origin: ServerOrigin("https://192.168.1.50:8090"))
            XCTFail("Expected a connection failure")
        } catch {
            XCTAssertEqual(
                error.localizedDescription,
                "192.168.1.50:8090 refused a secure connection. If RomM there is not set up for HTTPS, enter the address as http://192.168.1.50:8090."
            )
        }
    }

    func testProbingBothSchemesReportsOneFailureInsteadOfSuggestingATriedScheme() async {
        let transport = FailingTransport(error: URLError(.secureConnectionFailed))
        let client = RomMServerClient(transport: transport)

        do {
            _ = try await client.validate(candidates: ServerOrigin.candidates(for: "192.168.1.50:8090"))
            XCTFail("Expected a connection failure")
        } catch {
            XCTAssertEqual(
                error.localizedDescription,
                "192.168.1.50:8090 refused a secure connection, and plain HTTP did not answer either. Check the port, and whether RomM is behind a reverse proxy."
            )
        }
    }

    func testUnreachableAddressesSayWhatToCheck() {
        func message(_ code: URLError.Code, secure: Bool = false) throws -> String {
            let origin = try ServerOrigin("\(secure ? "https" : "http")://romm.lan:8090")
            return ServerConnectionFailure(origin: origin, error: URLError(code)).message
        }

        XCTAssertEqual(
            try message(.cannotFindHost),
            "Could not find romm.lan:8090 on this network. Check the spelling, or enter the server's IP address."
        )
        XCTAssertEqual(
            try message(.cannotConnectToHost),
            "Nothing answered at romm.lan:8090. Check that RomM is running and that the port is right."
        )
        XCTAssertEqual(
            try message(.timedOut),
            "romm.lan:8090 did not respond. Check that this Apple TV is on the same network as RomM."
        )
        XCTAssertEqual(
            try message(.appTransportSecurityRequiresSecureConnection),
            "Apple TV blocked a plain HTTP connection to romm.lan:8090. Use https://romm.lan:8090, or reach the server by its local network address."
        )
    }

    func testAServerThatAnsweredOutranksAConnectionThatNeverOpened() {
        let refused = RomMServerError.connection(
            .init(address: "romm.example.com", isSecure: false, reason: .refused)
        )
        let judged = RomMServerError.unsupportedVersion("4.9.0")

        let representative = RomMServerProbe.representativeError(
            from: [refused, judged],
            triedBothSchemes: true
        )

        XCTAssertEqual(representative as? RomMServerError, judged)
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
            searchDomains: ["example.net", "example.internal."]
        )

        XCTAssertEqual(candidates.first, try ServerOrigin("https://romm.example.net"))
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
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/saves/7/content?optimistic=false")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testUploadsSlottedDeviceSaveWithScreenshot() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"id":7,"rom_id":42,"file_name":"Zelda.srm","file_size_bytes":8192,
         "emulator":"gambatte","slot":"autosave","created_at":"2026-07-17T00:00:00Z",
         "updated_at":"2026-07-17T00:00:00Z"}
        """)
        let client = RomMServerClient(transport: transport)

        let save = try await client.uploadSave(
            origin: ServerOrigin("https://romm.example.com"), accessToken: "secret",
            romID: 42, emulator: "gambatte", fileName: "Zelda.srm",
            data: Data("battery".utf8), overwrite: false, slot: "autosave",
            deviceID: "apple-tv", sessionID: 9, screenshot: Data("jpeg".utf8)
        )

        XCTAssertEqual(save.slot, "autosave")
        let request = await transport.lastRequest
        let components = try XCTUnwrap(URLComponents(url: XCTUnwrap(request?.url), resolvingAgainstBaseURL: false))
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(query["slot"], "autosave")
        XCTAssertEqual(query["device_id"], "apple-tv")
        XCTAssertEqual(query["session_id"], "9")
        XCTAssertEqual(query["autocleanup"], "true")
        let text = String(decoding: try XCTUnwrap(request?.httpBody), as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"screenshotFile\"; filename=\"Zelda.jpg\""))
        XCTAssertTrue(text.contains("Content-Type: image/jpeg"))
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
            data: Data("snapshot-bytes".utf8),
            screenshot: Data("jpeg".utf8)
        )

        XCTAssertEqual(state.id, 9)
        let request = await transport.lastRequest
        let components = try XCTUnwrap(URLComponents(url: try XCTUnwrap(request?.url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/api/states")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(query["rom_id"], "2")
        XCTAssertEqual(query["emulator"], "fceumm")
        // States have no overwrite flag — they accumulate server-side.
        XCTAssertFalse(query.keys.contains("overwrite"))
        XCTAssertEqual(request?.httpMethod, "POST")
        let body = try XCTUnwrap(request?.httpBody)
        let text = String(decoding: body, as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"stateFile\"; filename=\"smb.state\""))
        XCTAssertTrue(text.contains("snapshot-bytes"))
        XCTAssertTrue(text.contains("name=\"screenshotFile\"; filename=\"smb.jpg\""))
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
    private let acceptsEverything: Bool
    private(set) var attemptedOrigins: [ServerOrigin] = []

    init(validOrigin: ServerOrigin?, acceptsEverything: Bool = false) {
        self.validOrigin = validOrigin
        self.acceptsEverything = acceptsEverything
    }

    func validate(origin: ServerOrigin) async throws -> RomMHeartbeat {
        attemptedOrigins.append(origin)
        guard acceptsEverything || origin == validOrigin else { throw RomMServerError.notRomM }
        return RomMHeartbeat(origin: origin, version: "5.0.0", setupRequired: false)
    }
}

/// Fails every request the way a network does, so the failure the user is
/// shown can be asserted end to end.
private struct FailingTransport: HTTPTransport {
    let error: Error

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        throw error
    }
}

/// Collects progress callbacks, which arrive on whatever queue the transport
/// reports from.
private final class ProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [RomMDownloadProgress] = []

    func record(_ report: RomMDownloadProgress) {
        lock.lock()
        defer { lock.unlock() }
        storage.append(report)
    }

    var values: [RomMDownloadProgress] {
        lock.lock()
        defer { lock.unlock() }
        return storage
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

/// Records the retry pauses the client asked for instead of sleeping.
private final class SleepRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [TimeInterval] = []

    func record(_ seconds: TimeInterval) {
        lock.withLock { storage.append(seconds) }
    }

    var values: [TimeInterval] { lock.withLock { storage } }
}

/// Records `(bytes, total)` pairs from a transport's progress callback.
private final class ByteReportRecorder: @unchecked Sendable {
    struct Report: Equatable { let bytes: Int64; let total: Int64? }
    private let lock = NSLock()
    private var storage: [Report] = []

    func record(_ bytes: Int64, _ total: Int64?) {
        lock.withLock { storage.append(Report(bytes: bytes, total: total)) }
    }

    var values: [Report] { lock.withLock { storage } }
}

/// A transport that plays a script of transfer outcomes, one per request,
/// honouring the `HTTPTransport.download` contract: a 206 appends, another
/// 2xx replaces, an interrupted transfer leaves its bytes behind, and a
/// non-2xx body comes back in memory.
private actor ScriptedDownloadTransport: HTTPTransport {
    enum Step {
        case respond(status: Int, body: String, headers: [String: String])
        case interrupt(afterWriting: String, error: URLError)
        case cancel(afterWriting: String)
    }

    private var steps: [Step]
    private(set) var requests: [URLRequest] = []

    init(steps: [Step]) {
        self.steps = steps
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        XCTFail("downloads never buffer through data(for:)")
        throw URLError(.unknown)
    }

    func download(
        _ request: URLRequest,
        to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws -> (HTTPURLResponse, Data?) {
        requests.append(request)
        guard !steps.isEmpty else {
            XCTFail("unscripted request \(request)")
            throw URLError(.unknown)
        }
        let step = steps.removeFirst()
        switch step {
        case let .interrupt(partial, error):
            try Self.append(partial, to: destination)
            throw error
        case let .cancel(partial):
            try Self.append(partial, to: destination)
            throw CancellationError()
        case let .respond(status, body, headers):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            guard (200...299).contains(status) else { return (response, Data(body.utf8)) }
            if status == 206 {
                try Self.append(body, to: destination)
            } else {
                try Data(body.utf8).write(to: destination)
            }
            let size = Self.size(of: destination)
            progress(size, size)
            return (response, nil)
        }
    }

    private static func append(_ text: String, to destination: URL) throws {
        guard !text.isEmpty else { return }
        if !FileManager.default.fileExists(atPath: destination.path) {
            _ = FileManager.default.createFile(atPath: destination.path, contents: nil)
        }
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }
        _ = try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
    }

    private static func size(of destination: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: destination.path)[.size]) as? NSNumber)?.int64Value ?? 0
    }
}
