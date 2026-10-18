import Darwin
@testable import EmulatorKit
import Foundation
import TestLibretroCore
import Testing

/// Proves the host answers core options, using the fixture core (see
/// `TestLibretroCore.c`) as the counterparty.
///
/// The host previously declined `RETRO_ENVIRONMENT_GET_VARIABLE` outright and
/// never implemented `SET_VARIABLES`, so **no bundled core ever received a core
/// option or even its own declared default**. That is not a cosmetic gap: a
/// core's option struct is typically zero-initialised, and cores push those
/// zeroes into their emulator state on startup. For VICE it zeroed the VIC-II
/// brightness/contrast/saturation resources (factory default 1000), collapsing
/// the palette and rendering every Commodore 64 frame pure black.
///
/// The fixture declares two options in `retro_set_environment`, reads them back
/// during `retro_init`, and records the answers in battery SRAM so this test can
/// assert on what the core actually saw.
@MainActor
struct CoreOptionTests {
    /// Where the fixture writes its probe results, matching
    /// `TEST_CORE_OPTION_RESULT_BASE` in the core.
    private static let resultBase = 16

    private static func fixtureCoreURL() throws -> URL {
        let marker = unsafeBitCast(
            channel3_test_core_marker as (@convention(c) () -> Void),
            to: UnsafeRawPointer.self
        )
        var info = Dl_info()
        try #require(dladdr(marker, &info) != 0)
        return URL(filePath: String(cString: info.dli_fname))
    }

    private static func makeROM() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "channel3-options-\(UUID().uuidString).bin")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: url)
        return url
    }

    @Test func coresReceiveTheDeclaredDefaultForEachOption() throws {
        let session = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: Self.makeROM(),
            systemDirectoryURL: FileManager.default.temporaryDirectory
        )
        let sram = try #require(session.batterySave())
        try #require(sram.count > Self.resultBase + 2)

        // "Colour; bright|dark" — the first choice after the semicolon is the
        // default, and it is what the core must be handed.
        #expect(sram[Self.resultBase] == 1, "core did not receive the declared default 'bright'")

        // Some cores declare a bare value with no "Description; " prefix.
        #expect(sram[Self.resultBase + 1] == 1, "core did not receive the bare-form default 'plain'")

        // An undeclared key must be declined rather than answered with an empty
        // string: a successful call reads to a core as "the user chose this".
        #expect(sram[Self.resultBase + 2] == 1, "host answered an option it was never given")
    }

    /// An override pinned by the app (Mupen64Plus-Next's renderer choice)
    /// must win over the declared default, and must already be in place when
    /// the core first asks. The fixture asks during `retro_init`, which is
    /// the earliest point any core can; this failed when overrides were
    /// applied after creation, which is why they are now part of it.
    @Test func hostOverridesWinOverDeclaredDefaults() throws {
        let session = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: Self.makeROM(),
            systemDirectoryURL: FileManager.default.temporaryDirectory,
            coreOptions: ["channel3_test_colour": "dark"]
        )
        let sram = try #require(session.batterySave())
        #expect(sram[Self.resultBase] == 0, "core still received the declared default instead of the override")
        #expect(sram[Self.resultBase + 1] == 1, "an unrelated option lost its default")
    }

    /// A core explains a refused load only through the log interface. Build 49
    /// showed "the bundled core rejected this ROM" for Nintendo 64 when the
    /// real reason, logged and never seen, was a renderer that needed a GL
    /// context. The host now carries the core's last error into the message.
    @Test func rejectedLoadCarriesTheCoresLoggedReason() throws {
        let rom = FileManager.default.temporaryDirectory
            .appending(path: "channel3-refused-\(UUID().uuidString).bin")
        try Data([0xFF, 0x00]).write(to: rom)
        do {
            _ = try LibretroSession(
                bundledCoreURL: Self.fixtureCoreURL(),
                romURL: rom,
                systemDirectoryURL: FileManager.default.temporaryDirectory
            )
            Issue.record("the fixture should refuse a ROM starting with 0xFF")
        } catch let LibretroSessionError.loadROM(message) {
            #expect(message.contains("fixture: refused ROM with magic 0xFF"), "got: \(message)")
            #expect(!message.contains("\n"))
        }
    }
}

/// The gameplay menu's view of core options: what the host enumerates, what
/// `setOption` changes, and what survives to the next launch.
@MainActor
struct CoreOptionMenuTests {
    private static func fixtureCoreURL() throws -> URL {
        let marker = unsafeBitCast(
            channel3_test_core_marker as (@convention(c) () -> Void),
            to: UnsafeRawPointer.self
        )
        var info = Dl_info()
        try #require(dladdr(marker, &info) != 0)
        return URL(filePath: String(cString: info.dli_fname))
    }

    private static func makeROM() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "channel3-option-menu-\(UUID().uuidString).bin")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: url)
        return url
    }

    private static func privateDefaults() throws -> UserDefaults {
        let suite = "channel3.tests.core-options.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func declaredOptionsAreListedWithDescriptionChoicesAndDefault() throws {
        let session = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: Self.makeROM(),
            systemDirectoryURL: FileManager.default.temporaryDirectory
        )
        let colour = try #require(session.coreOptions.first { $0.key == "channel3_test_colour" })
        #expect(colour.description == "Colour")
        #expect(colour.title == "Colour")
        #expect(colour.choices == ["bright", "dark"])
        #expect(colour.defaultValue == "bright")
        #expect(colour.value == "bright")
        #expect(colour.isDefault)
        #expect(!colour.isPinnedByApp)

        // A bare declaration has no description: the key stands in.
        let bare = try #require(session.coreOptions.first { $0.key == "channel3_test_bare" })
        #expect(bare.description.isEmpty)
        #expect(bare.title == "channel3_test_bare")
        #expect(bare.choices.first == "plain")
    }

    @Test func pinnedOverridesShowAsTheCurrentValueAndStayLocked() throws {
        let session = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: Self.makeROM(),
            systemDirectoryURL: FileManager.default.temporaryDirectory,
            coreOptions: ["channel3_test_colour": "dark"],
            pinnedOptionKeys: ["channel3_test_colour"]
        )
        let colour = try #require(session.coreOptions.first { $0.key == "channel3_test_colour" })
        #expect(colour.value == "dark")
        #expect(colour.isPinnedByApp)
        #expect(!session.setOption(key: "channel3_test_colour", value: "bright"))
        #expect(session.coreOptions.first { $0.key == "channel3_test_colour" }?.value == "dark")
    }

    @Test func settingAnOptionChangesTheAnswerPersistsItAndReappliesOnTheNextLaunch() throws {
        let defaults = try Self.privateDefaults()
        let store = CoreOptionStore(defaults: defaults)
        let rom = try Self.makeROM()

        do {
            let session = try LibretroSession(
                bundledCoreURL: Self.fixtureCoreURL(),
                romURL: rom,
                systemDirectoryURL: FileManager.default.temporaryDirectory,
                coreOptionStore: store,
                coreIdentifier: "fixture"
            )
            #expect(session.setOption(key: "channel3_test_colour", value: "dark"))
            #expect(session.coreOptions.first { $0.key == "channel3_test_colour" }?.value == "dark")
            #expect(store.values(forCore: "fixture") == ["channel3_test_colour": "dark"])

            // Values the core never offered, and keys it never declared, are refused.
            #expect(!session.setOption(key: "channel3_test_colour", value: "sepia"))
            #expect(!session.setOption(key: "channel3_test_undeclared", value: "dark"))

            // Back to the default: the stored choice is forgotten, not stored.
            #expect(session.setOption(key: "channel3_test_colour", value: "bright"))
            #expect(store.values(forCore: "fixture").isEmpty)
            #expect(session.setOption(key: "channel3_test_colour", value: "dark"))
        }

        // The next launch pins the stored value before the core first reads
        // it, the way `init(core:)` does through `launchValues`.
        let relaunched = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: rom,
            systemDirectoryURL: FileManager.default.temporaryDirectory,
            coreOptions: store.values(forCore: "fixture"),
            coreOptionStore: store,
            coreIdentifier: "fixture"
        )
        let sram = try #require(relaunched.batterySave())
        #expect(sram[16] == 0, "the core read the default instead of the stored choice during retro_init")
        #expect(relaunched.coreOptions.first { $0.key == "channel3_test_colour" }?.value == "dark")

        relaunched.resetOptionsToDefaults()
        #expect(relaunched.coreOptions.allSatisfy { $0.isDefault })
        #expect(store.values(forCore: "fixture").isEmpty)
    }

    @Test func storedChoicesNeverDisplaceAnAppPinnedLaunchOption() throws {
        let store = CoreOptionStore(defaults: try Self.privateDefaults())
        store.set("gliden64", forKey: "mupen64plus-rdp-plugin", core: BundledLibretroCore.mupen64plusNext.rawValue)
        store.set("4", forKey: "mupen64plus-43screensize", core: BundledLibretroCore.mupen64plusNext.rawValue)
        let launch = store.launchValues(for: .mupen64plusNext)
        #expect(launch["mupen64plus-rdp-plugin"] == nil)
        #expect(launch["mupen64plus-43screensize"] == "4")
    }

    @Test func choiceSteppingWrapsInBothDirections() {
        var option = CoreOption(key: "k", description: "", choices: ["a", "b", "c"], defaultValue: "a", value: "a")
        #expect(option.choice(offset: 1) == "b")
        #expect(option.choice(offset: -1) == "c")
        option.value = "c"
        #expect(option.choice(offset: 1) == "a")
        option.value = "stale"
        #expect(option.choice(offset: 1) == "b")
        #expect(CoreOption(key: "k", description: "", choices: [], defaultValue: "", value: "").choice(offset: 1) == nil)
        #expect(CoreOption.parseChoices("x|y||z") == ["x", "y", "z"])
        #expect(CoreOption.parseChoices("").isEmpty)
    }
}
