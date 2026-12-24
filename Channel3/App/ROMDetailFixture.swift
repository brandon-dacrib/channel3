#if DEBUG
import Channel3API
import UIKit

/// Opens the ROM detail screen for the UI tests with no server paired.
///
/// `CHANNEL3_UI_TEST_DETAIL_FIXTURE=slug:cover:title` names the platform slug
/// (which picks the core, and so the "Plays with" line), the shape of the
/// cover (`wide`, `tall`, `square` or `none`) and the title (`short` or
/// `long`). The art is drawn here, not downloaded, so the layout can be
/// measured against the shapes that break it — a landscape box, a 4:3 title
/// screen with its own black borders — without a library to find them in.
/// Nothing here ships: the file compiles only into Debug builds, and the game
/// record never reaches a server because none is paired.
enum ROMDetailFixture {
    static let environmentKey = "CHANNEL3_UI_TEST_DETAIL_FIXTURE"
    /// `downloading`, `preparing` or `failed`: the phase the screen opens in.
    static let phaseKey = "CHANNEL3_UI_TEST_DETAIL_PHASE"
    /// How many save states the game has, to open the slot picker.
    static let statesKey = "CHANNEL3_UI_TEST_DETAIL_STATES"
    private static let root = "/ui-test-fixture/"

    private static let platformNames = [
        "n64": "Nintendo 64",
        "gb": "Game Boy",
        "snes": "Super Nintendo Entertainment System",
        "nes": "Nintendo Entertainment System",
        "atari2600": "Atari 2600",
    ]

    static func game(_ spec: String) -> RomMGame? {
        let parts = spec.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard let slug = parts.first, !slug.isEmpty else { return nil }
        let cover = parts.count > 1 ? parts[1] : "wide"
        let title = parts.count > 2 && parts[2] == "long"
            ? "Fixture Quest II: The Unreasonably Long Road Back to the Start"
            : "Fixture Quest"
        let coverField = cover == "none" ? "null" : "\"\(root)cover-\(cover).png\""
        let json = """
        {"id": 424243, "name": "\(title)", "fs_name_no_tags": "fixture.bin",
         "platform_display_name": "\(platformNames[slug] ?? "Fixture Platform")", "platform_slug": "\(slug)",
         "created_at": "",
         "summary": "A made-up game that exists to fill this screen. Its description runs long on purpose, the way a scraped one does: several sentences about a quest, a villain, a world to cross and the handful of moves it takes to cross it, so that the About block has to cut it off somewhere. Anything after this point should not be visible, and if it is, the block is taller than the screen allows.",
         "path_cover_large": \(coverField),
         "merged_screenshots": ["\(root)screen-1.png", "\(root)screen-2.png"],
         "ss_metadata": {"title_screen_path": "\(root)title.png"},
         "files": [{"id": 1, "file_name": "fixture.bin", "is_top_level": true}]}
        """
        return try? JSONDecoder().decode(RomMGame.self, from: Data(json.utf8))
    }

    static func states(count: Int, romID: Int) -> [RomMState] {
        (0..<max(0, count)).compactMap { index in
            let json = """
            {"id": \(9000 + index), "rom_id": \(romID), "file_name": "fixture-\(index).state",
             "file_size_bytes": 1024, "emulator": "fixture",
             "created_at": "2026-12-0\(index + 1)T10:00:00Z", "updated_at": "2026-12-0\(index + 1)T10:00:00Z"}
            """
            return try? JSONDecoder().decode(RomMState.self, from: Data(json.utf8))
        }
    }

    /// The image a fixture path stands for, or nil for any other path.
    static func artwork(path: String) -> UIImage? {
        guard path.hasPrefix(root) else { return nil }
        let name = String(path.dropFirst(root.count)).replacingOccurrences(of: ".png", with: "")
        switch name {
        case "cover-wide": return cover(size: CGSize(width: 1000, height: 730), label: "WIDE COVER")
        case "cover-tall": return cover(size: CGSize(width: 600, height: 800), label: "TALL COVER")
        case "cover-square": return cover(size: CGSize(width: 800, height: 800), label: "SQUARE COVER")
        case "title": return screen(label: "TITLE SCREEN", hue: 0.12, borders: true)
        case "screen-1": return screen(label: "SCREEN 1", hue: 0.33, borders: false)
        case "screen-2": return screen(label: "SCREEN 2", hue: 0.58, borders: false)
        default: return nil
        }
    }

    /// A box front whose lettering runs edge to edge, so a crop shows as
    /// missing letters and a frame around the whole image shows as a border.
    private static func cover(size: CGSize, label: String) -> UIImage {
        render(size) { context in
            UIColor(hue: 0.02, saturation: 0.75, brightness: 0.85, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.white.setStroke()
            let border = UIBezierPath(rect: CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 14))
            border.lineWidth = 28
            border.stroke()
            draw(label, in: CGRect(x: 40, y: size.height * 0.08, width: size.width - 80, height: size.height * 0.3))
        }
    }

    /// A 4:3 frame. With `borders`, it carries black bars at the sides the
    /// way a console's overscan does in a scraped title screen.
    private static func screen(label: String, hue: CGFloat, borders: Bool) -> UIImage {
        let size = CGSize(width: 640, height: 480)
        return render(size) { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(hue: hue, saturation: 0.6, brightness: 0.9, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size).insetBy(dx: borders ? 36 : 0, dy: 0))
            draw(label, in: CGRect(x: 60, y: 170, width: 520, height: 140))
        }
    }

    private static func render(_ size: CGSize, _ drawing: (UIGraphicsImageRendererContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image(actions: drawing)
    }

    /// Draws `text` as large as fits `rect` on one line.
    private static func draw(_ text: String, in rect: CGRect) {
        var pointSize = rect.height
        var attributes: [NSAttributedString.Key: Any] = [:]
        var measured = CGSize.zero
        repeat {
            attributes = [
                .font: UIFont.systemFont(ofSize: pointSize, weight: .black),
                .foregroundColor: UIColor.white,
            ]
            measured = (text as NSString).size(withAttributes: attributes)
            pointSize -= 4
        } while (measured.width > rect.width || measured.height > rect.height) && pointSize > 12
        (text as NSString).draw(
            at: CGPoint(x: rect.midX - measured.width / 2, y: rect.midY - measured.height / 2),
            withAttributes: attributes
        )
    }
}
#endif
