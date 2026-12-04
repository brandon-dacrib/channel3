import Foundation
import Channel3API
import Channel3Domain
import XCTest

/// Guards the "any RomM 5.x" promise against the response shapes RomM 5.3 and
/// 5.4 introduced. Every fixture is synthetic and minimal: it carries the keys
/// the newer server added around the ones this app reads, never captured
/// server data.
final class RomMServerCompatibilityTests: XCTestCase {
    private let origin = try! ServerOrigin("https://romm.example.com")

    // MARK: Save sync negotiation

    /// RomM 5.4 added a fifth action, `delete`, to `/sync/negotiate`. Decoding
    /// it strictly failed the whole negotiation, which stopped save sync for
    /// every game on the device as long as one deleted slot was still offered.
    func testNegotiationDecodesTheDeleteActionRomM54Added() async throws {
        let client = RomMServerClient(transport: FixtureTransport(body: """
        {"session_id":12,"operations":[
          {"action":"delete","rom_id":5,"save_id":null,"file_name":"gambatte-romm-5.srm",
           "slot":"autosave","emulator":"gambatte","reason":"Save was deleted on the server",
           "server_updated_at":null,"server_content_hash":null},
          {"action":"upload","rom_id":6,"save_id":null,"file_name":"gambatte-romm-6.srm",
           "slot":"autosave","emulator":"gambatte","reason":"Save exists on client but not on server"}
        ],"total_upload":1,"total_download":0,"total_conflict":0,"total_no_op":0,"total_delete":1}
        """))

        let negotiation = try await client.negotiate(
            origin: origin, accessToken: "token", deviceID: "apple-tv", saves: []
        )

        XCTAssertEqual(negotiation.sessionID, 12)
        XCTAssertEqual(negotiation.operations.map(\.action), [.delete, .upload])
        XCTAssertNil(negotiation.operations[0].saveID)
        XCTAssertEqual(negotiation.operations[0].romID, 5)
    }

    /// The next action RomM invents must cost only that one operation, not the
    /// plan it arrives in.
    func testNegotiationKeepsKnownOperationsBesideAnActionThisBuildDoesNotKnow() async throws {
        let client = RomMServerClient(transport: FixtureTransport(body: """
        {"session_id":13,"operations":[
          {"action":"merge_from_the_future","rom_id":5,"file_name":"a.srm","slot":"autosave","reason":"new"},
          {"action":"no_op","rom_id":6,"save_id":3,"file_name":"b.srm","slot":"autosave","reason":"same"},
          {"action":"download","rom_id":7,"save_id":4,"file_name":"c.srm","slot":"autosave","reason":"newer",
           "server_updated_at":"2026-10-22T10:00:00.123456Z","server_content_hash":"abc"}
        ]}
        """))

        let negotiation = try await client.negotiate(
            origin: origin, accessToken: "token", deviceID: "apple-tv", saves: []
        )

        XCTAssertEqual(negotiation.operations.map(\.action), [.unsupported, .noOp, .download])
        XCTAssertNotNil(negotiation.operations[2].serverUpdatedAt)
    }

    // MARK: Library

    /// A 5.4-shaped page: `rom_id_index` in the envelope, the physical-game and
    /// identity keys on each ROM, `pinned_media` in `rom_user`, extra keys on
    /// each file, a provider-relative `path_video`, and a physical (file-less)
    /// game beside a normal one.
    func testDecodesARomM54LibraryPage() async throws {
        let client = RomMServerClient(transport: FixtureTransport(body: """
        {
          "items":[
            {"id":1,"name":"Fixture Quest","fs_name":"Fixture Quest.gb","fs_name_no_tags":"Fixture Quest",
             "fs_name_no_ext":"Fixture Quest","platform_id":4,"platform_slug":"gb","platform_fs_slug":"gb",
             "platform_display_name":"Game Boy","summary":null,
             "path_cover_small":"/assets/romm/resources/roms/4/1/cover/small.png?ts=2026-09-17 01:37:26",
             "path_cover_large":"/assets/romm/resources/roms/4/1/cover/big.png?ts=2026-09-17 01:37:26",
             "path_video":"roms/4/1/video/video.mp4","merged_screenshots":[],
             "ss_metadata":{"bezel_path":null,"box3d_path":null,"title_screen_path":"roms/4/1/title_screen/title_screen.png","video_path":null},
             "gamelist_metadata":{},"steam_metadata":{},"demozoo_id":null,"title_id":null,
             "save_target":null,"save_target_layout":null,"is_physical":false,"has_file_on_disk":true,"upc":null,
             "is_easyrpg_game":false,"created_at":"2026-09-17T01:37:26+00:00",
             "files":[{"id":9,"rom_id":1,"file_name":"Fixture Quest.gb","is_top_level":true,"category":null,
                       "last_modified":null,"doc_meta":null,"track_meta":null,"archive_members":null,
                       "file_size_bytes":32768}],
             "rom_user":{"id":-1,"user_id":-1,"rom_id":-1,"last_played":null,"is_main_sibling":false,
                         "backlogged":false,"now_playing":true,"hidden":false,"rating":0,"difficulty":0,
                         "completion":0,"status":null,"pinned_media":null}},
            {"id":2,"name":"Boxed Fixture","fs_name":"","fs_name_no_tags":"Boxed Fixture",
             "platform_slug":"gb","platform_display_name":"Game Boy",
             "path_cover_small":null,"path_cover_large":null,"path_video":null,
             "is_physical":true,"has_file_on_disk":false,"upc":"000000000000",
             "created_at":"2026-10-01T00:00:00+00:00","files":[],"rom_user":null}
          ],
          "total":2,"limit":40,"offset":0,
          "char_index":{},"rom_id_index":[1,2],
          "filter_values":{"genres":[],"publishers":[],"developers":[],"platforms":[]}
        }
        """))

        let page = try await client.games(origin: origin, accessToken: "token", query: RomMGameQuery())

        XCTAssertEqual(page.total, 2)
        XCTAssertEqual(page.items.count, 2)
        let game = page.items[0]
        XCTAssertEqual(game.launchFile?.id, 9)
        XCTAssertEqual(game.userProperties.nowPlaying, true)
        XCTAssertNil(game.userProperties.status)
        XCTAssertEqual(game.media.videoPath, "/assets/romm/resources/roms/4/1/video/video.mp4")
        XCTAssertEqual(game.media.titleScreenPath, "/assets/romm/resources/roms/4/1/title_screen/title_screen.png")
        // The cover query RomM sends has a raw space in it; the URL the artwork
        // loader requests must still be the server's own path.
        XCTAssertEqual(
            origin.webURL(path: try XCTUnwrap(game.coverPath)).absoluteString,
            "https://romm.example.com/assets/romm/resources/roms/4/1/cover/big.png?ts=2026-09-17%2001:37:26"
        )
        // A physical game has no file: it lists, and simply cannot be launched.
        XCTAssertEqual(page.items[1].displayName, "Boxed Fixture")
        XCTAssertNil(page.items[1].launchFile)
    }

    /// `rom_user.status` is a server-side enum. A value a later RomM adds must
    /// read as "no status" for that game instead of failing the page.
    func testAGameStatusThisBuildCannotNameDoesNotFailThePage() async throws {
        let client = RomMServerClient(transport: FixtureTransport(body: """
        {"items":[
          {"id":1,"name":"Known","files":[],"rom_user":{"status":"finished","rating":3}},
          {"id":2,"name":"Newer","files":[],"rom_user":{"status":"shelved_in_a_later_release","backlogged":true}}
        ],"total":2,"limit":40,"offset":0}
        """))

        let page = try await client.games(origin: origin, accessToken: "token", query: RomMGameQuery())

        XCTAssertEqual(page.items.map(\.id), [1, 2])
        XCTAssertEqual(page.items[0].userProperties.status, .finished)
        XCTAssertEqual(page.items[0].userProperties.rating, 3)
        XCTAssertNil(page.items[1].userProperties.status)
        XCTAssertEqual(page.items[1].userProperties.backlogged, true)
    }

    // MARK: Heartbeat and saves

    /// 5.3/5.4 grew the heartbeat (`GIT_BRANCH`, `NOTIFICATIONS`,
    /// `DEVICE_INSTALL`, `CONVERTO`); the version gate must stay "major is 5"
    /// and the 5.2 capabilities must stay on for every later minor.
    func testAcceptsARomM54HeartbeatAndKeepsItsCapabilities() async throws {
        let client = RomMServerClient(transport: FixtureTransport(body: """
        {"SYSTEM":{"VERSION":"5.4.1","GIT_BRANCH":null,"SHOW_SETUP_WIZARD":false},
         "FILESYSTEM":{"FS_PLATFORMS":["gb"],"TITLE_ID_EXTRACTION_ENABLED":true},
         "NOTIFICATIONS":{"EMAIL_ENABLED":false},
         "DEVICE_INSTALL":{"ENABLED":true,"EXCLUDED_PLATFORM_SLUGS":["win"]},
         "CONVERTO":{"ENABLED":false}}
        """))

        let heartbeat = try await client.validate(origin: origin)

        XCTAssertEqual(heartbeat.serverVersion, RomMServerVersion(major: 5, minor: 4, patch: 1))
        XCTAssertFalse(heartbeat.setupRequired)
        for capability in RomMServerCapability.allCases {
            XCTAssertTrue(heartbeat.supports(capability), "\(capability) must stay available on 5.4.1")
        }
    }

    func testAcceptsLaterRomM5Minors() async throws {
        for version in ["5.3.0", "5.3.1", "5.4.0", "5.10.2", "5.99.0-beta.1"] {
            let client = RomMServerClient(transport: FixtureTransport(
                body: #"{"SYSTEM":{"VERSION":"\#(version)","SHOW_SETUP_WIZARD":false}}"#
            ))
            let heartbeat = try await client.validate(origin: origin)
            XCTAssertTrue(heartbeat.supports(.randomGame), version)
        }
    }

    /// 5.4 save records carry `labels`, `is_favorite`, `device_syncs`, and a
    /// `download_path` with a second query item.
    func testDecodesARomM54SaveRecord() async throws {
        let client = RomMServerClient(transport: FixtureTransport(body: """
        [{"id":1,"rom_id":5,"user_id":1,"file_name":"gambatte-romm-5 [2026-09-17_02-20-49].srm",
          "file_name_no_tags":"gambatte-romm-5","file_extension":"srm","file_size_bytes":2048,
          "download_path":"/api/saves/1/content?timestamp=2026-09-17 02:20:49&name=gambatte-romm-5%20%5B2026-09-17_02-20-49%5D.srm",
          "missing_from_fs":false,"created_at":"2026-09-17T02:20:49+00:00","updated_at":"2026-09-17T02:20:49+00:00",
          "emulator":"gambatte","slot":"autosave","content_hash":"2c063b192787ac9e7528c0e2096fc034",
          "is_public":false,"is_favorite":false,"labels":[],"screenshot":null,
          "origin_device_id":null,"device_syncs":[]}]
        """))

        let saves = try await client.listSaves(origin: origin, accessToken: "token", romID: 5)

        XCTAssertEqual(saves.first?.slot, "autosave")
        XCTAssertEqual(saves.first?.emulator, "gambatte")
        XCTAssertEqual(saves.first?.contentHash, "2c063b192787ac9e7528c0e2096fc034")
    }
}

private struct FixtureTransport: HTTPTransport {
    var statusCode = 200
    let body: String

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let response = HTTPURLResponse(
            url: try XCTUnwrap(request.url), statusCode: statusCode, httpVersion: nil, headerFields: nil
        )
        return (Data(body.utf8), try XCTUnwrap(response))
    }
}
