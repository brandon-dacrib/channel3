import Foundation
import XCTest
@testable import Channel3API

/// The scraped-media fields RomM adds when `scan.media` is widened beyond the
/// defaults. Shapes come from a RomM 5.2.0 `/api/roms/{id}` response for a
/// Genesis title with ScreenScraper media: cover paths arrive origin-rooted,
/// provider `*_path` values relative to the resources tree.
final class RomMGameMediaTests: XCTestCase {
    func testDecodesScreenScraperMediaRootedAtTheResourcesTree() throws {
        let game = try decode("""
        {
          "id":65,
          "name":"Golden Axe",
          "fs_name_no_tags":"Golden Axe.md",
          "platform_slug":"genesis",
          "path_cover_large":"/assets/romm/resources/roms/3/65/cover/big.png?ts=2026-09-16",
          "path_video":"roms/3/65/video/video.mp4",
          "merged_screenshots":["/assets/romm/resources/roms/3/65/screenshots/0.jpg"],
          "ss_metadata":{
            "bezel_path":"roms/3/65/bezel/bezel.png",
            "box2d_path":"roms/3/65/box2d/box2d.png",
            "box3d_path":"roms/3/65/box3d/box3d.png",
            "title_screen_path":"roms/3/65/title_screen/title_screen.png",
            "video_path":"roms/3/65/video/video.mp4",
            "fanart_path":null,
            "ss_score":"17"
          }
        }
        """)

        XCTAssertEqual(game.media.videoPath, "/assets/romm/resources/roms/3/65/video/video.mp4")
        XCTAssertEqual(game.media.bezelPath, "/assets/romm/resources/roms/3/65/bezel/bezel.png")
        XCTAssertEqual(game.media.titleScreenPath, "/assets/romm/resources/roms/3/65/title_screen/title_screen.png")
        XCTAssertEqual(game.media.box3DPath, "/assets/romm/resources/roms/3/65/box3d/box3d.png")
        XCTAssertEqual(game.media.screenshotPaths, ["/assets/romm/resources/roms/3/65/screenshots/0.jpg"])
        XCTAssertEqual(game.media.screenPaths, [
            "/assets/romm/resources/roms/3/65/title_screen/title_screen.png",
            "/assets/romm/resources/roms/3/65/screenshots/0.jpg",
        ])
        XCTAssertEqual(game.media.stillPath, game.media.titleScreenPath)
        // The cover path keeps working exactly as before.
        XCTAssertEqual(game.coverPath, "/assets/romm/resources/roms/3/65/cover/big.png?ts=2026-09-16")
    }

    func testMissingOrNullMediaDecodesAsNone() throws {
        let absent = try decode("""
        {"id":1,"fs_name_no_tags":"Old Scan.nes","platform_slug":"nes"}
        """)
        let null = try decode("""
        {"id":2,"fs_name_no_tags":"Null Blob.nes","platform_slug":"nes",
         "path_video":null,"merged_screenshots":[],"ss_metadata":null,"gamelist_metadata":null}
        """)
        let blank = try decode("""
        {"id":3,"fs_name_no_tags":"Blank Paths.nes","platform_slug":"nes",
         "path_video":"","ss_metadata":{"bezel_path":"","title_screen_path":null}}
        """)

        for game in [absent, null, blank] {
            XCTAssertEqual(game.media, .none, "ROM \(game.id)")
            XCTAssertNil(game.media.stillPath)
            XCTAssertTrue(game.media.screenPaths.isEmpty)
        }
    }

    func testGamelistMediaFillsInWhenScreenScraperHasNone() throws {
        let game = try decode("""
        {"id":4,"fs_name_no_tags":"Imported.sfc","platform_slug":"snes",
         "ss_metadata":{"bezel_path":"roms/1/4/bezel/bezel.png"},
         "gamelist_metadata":{
           "box3d_path":"roms/1/4/box3d/box3d.png",
           "title_screen_path":"roms/1/4/title_screen/title_screen.png",
           "video_path":"roms/1/4/video/video.mp4"
         }}
        """)

        XCTAssertEqual(game.media.bezelPath, "/assets/romm/resources/roms/1/4/bezel/bezel.png")
        XCTAssertEqual(game.media.box3DPath, "/assets/romm/resources/roms/1/4/box3d/box3d.png")
        XCTAssertEqual(game.media.titleScreenPath, "/assets/romm/resources/roms/1/4/title_screen/title_screen.png")
        XCTAssertEqual(game.media.videoPath, "/assets/romm/resources/roms/1/4/video/video.mp4")
    }

    func testProviderBlobOfUnexpectedShapeDoesNotSinkTheROM() throws {
        let game = try decode("""
        {"id":5,"fs_name_no_tags":"Odd.gb","platform_slug":"gb",
         "ss_metadata":{"bezel_path":42},
         "merged_screenshots":"not-a-list"}
        """)

        XCTAssertEqual(game.displayName, "Odd.gb")
        XCTAssertEqual(game.media, .none)
    }

    func testResourcePathLeavesAbsoluteAndRootedValuesAlone() {
        XCTAssertEqual(RomMGameMedia.resourcePath("roms/3/65/bezel/bezel.png"), "/assets/romm/resources/roms/3/65/bezel/bezel.png")
        XCTAssertEqual(RomMGameMedia.resourcePath("/assets/romm/resources/x.png"), "/assets/romm/resources/x.png")
        XCTAssertEqual(RomMGameMedia.resourcePath("https://cdn.example.com/x.png"), "https://cdn.example.com/x.png")
        XCTAssertNil(RomMGameMedia.resourcePath("   "))
        XCTAssertNil(RomMGameMedia.resourcePath(nil))
    }

    private func decode(_ json: String) throws -> RomMGame {
        try JSONDecoder().decode(RomMGame.self, from: Data(json.utf8))
    }
}
