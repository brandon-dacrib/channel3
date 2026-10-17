@testable import EmulatorKit
import Foundation
import Testing

/// Pins the per-platform / per-game controller profiles from issue #4: the
/// pure resolution order (game, then platform, then default), the layout
/// presets, the frame transforms (dead zone, port assignment, stick mode),
/// the JSON round trip, and the migration of the build ≤ 52 per-key map.
@MainActor
struct ControllerProfileTests {
    // MARK: Resolution

    private static func profile(start: ControllerBinding) -> ControllerProfile {
        var profile = ControllerProfile.default
        profile.startBinding = start
        return profile
    }

    @Test func gameOverrideBeatsPlatformOverrideBeatsDefault() {
        var set = ControllerProfileSet(defaultProfile: Self.profile(start: .menu))
        set.set(Self.profile(start: .home), for: .platform(slug: "snes"), name: "SNES")
        set.set(Self.profile(start: .buttonY), for: .game(romID: 42), name: "Chrono Trigger")

        #expect(set.resolve(platformSlug: "snes", romID: 42).startBinding == .buttonY, "the game's own override wins")
        #expect(set.resolve(platformSlug: "snes", romID: 7).startBinding == .home, "another SNES game gets the platform's")
        #expect(set.resolve(platformSlug: "nes", romID: 7).startBinding == .menu, "anything else gets the default")
        #expect(set.resolve(platformSlug: nil, romID: nil).startBinding == .menu)
        #expect(set.resolve(platformSlug: "nes", romID: 42).startBinding == .buttonY,
                "a game override applies regardless of which platform slug the launch reports")

        #expect(set.resolution(platformSlug: "snes", romID: 42).scope == .game(romID: 42))
        #expect(set.resolution(platformSlug: "snes", romID: 7).scope == .platform(slug: "snes"))
        #expect(set.resolution(platformSlug: "nes", romID: 7).scope == .default)
    }

    @Test func platformSlugsAreNormalisedLikeRomMSpellsThem() {
        var set = ControllerProfileSet()
        set.set(Self.profile(start: .home), for: .platform(slug: "Game_Boy"), name: "Game Boy")
        #expect(set.resolve(platformSlug: "game-boy", romID: nil).startBinding == .home)
        #expect(set.hasOverride(for: .platform(slug: "GAME-BOY")))
        set.removeOverride(for: .platform(slug: "game_boy"))
        #expect(!set.hasOverride(for: .platform(slug: "game-boy")))
    }

    @Test func removingAnOverrideFallsBackToTheNextScope() {
        var set = ControllerProfileSet(defaultProfile: Self.profile(start: .menu))
        set.set(Self.profile(start: .home), for: .platform(slug: "snes"))
        set.set(Self.profile(start: .buttonY), for: .game(romID: 42))
        set.removeOverride(for: .game(romID: 42))
        #expect(set.resolve(platformSlug: "snes", romID: 42).startBinding == .home)
        set.removeOverride(for: .platform(slug: "snes"))
        #expect(set.resolve(platformSlug: "snes", romID: 42).startBinding == .menu)
        set.removeOverride(for: .default)
        #expect(set.defaultProfile.startBinding == .menu, "the default cannot be removed")
    }

    @Test func overridesKeepTheirListedNames() {
        var set = ControllerProfileSet()
        set.set(.default, for: .game(romID: 3), name: "Elite")
        set.set(Self.profile(start: .home), for: .game(romID: 3))
        #expect(set.override(for: .game(romID: 3))?.name == "Elite", "an edit without a name keeps the old one")
        set.set(.default, for: .platform(slug: "nes"))
        #expect(set.override(for: .platform(slug: "nes"))?.name == "nes", "without any name the slug stands in")
        #expect(set.gameOverrideScopes.map(\.override.name) == ["Elite"])
        #expect(set.platformOverrideScopes.map(\.scope) == [.platform(slug: "nes")])
    }

    // MARK: Presets and effective bindings

    @Test func xboxLayoutSwapsAWithBAndXWithYOnTopOfTheMap() {
        var profile = ControllerProfile.default
        profile.faceLayout = .xbox
        let map = profile.effectiveButtonMap
        #expect(map.binding(for: .primary) == .buttonB, "emulator A moves to the physical bottom button")
        #expect(map.binding(for: .secondary) == .buttonA)
        #expect(map.binding(for: .quaternary) == .buttonY, "emulator X moves to the physical top button")
        #expect(map.binding(for: .tertiary) == .buttonX)
        #expect(map.binding(for: .leftShoulder) == .leftShoulder, "shoulders are untouched by the face layout")

        profile.buttonMap.setBinding(.buttonX, for: .primary)
        #expect(profile.effectiveButtonMap.binding(for: .primary) == .buttonY, "the swap composes with a hand-made map")
        profile.faceLayout = .nintendo
        #expect(profile.effectiveButtonMap.binding(for: .primary) == .buttonX)
        #expect(ControllerProfile.default.effectiveButtonMap == .default, "the Nintendo layout is the identity")
    }

    @Test func shoulderTriggerSwapAppliesToEveryBindingIncludingStartAndSelect() {
        var profile = ControllerProfile.default
        profile.swapShouldersAndTriggers = true
        profile.startBinding = .rightTrigger
        let map = profile.effectiveButtonMap
        #expect(map.binding(for: .leftShoulder) == .leftTrigger)
        #expect(map.binding(for: .rightShoulder) == .rightTrigger)
        #expect(profile.effectiveStartBinding == .rightShoulder)
        #expect(profile.effectiveSelectBinding == .options, "non-shoulder bindings are untouched")

        profile.faceLayout = .xbox
        #expect(profile.effectiveBinding(.buttonA) == .buttonB, "both transforms apply together")
        #expect(profile.effectiveBinding(.leftTrigger) == .leftShoulder)
    }

    // MARK: Frame transforms

    @Test func deadzoneCentresSmallTravelAndRescalesTheRest() {
        var profile = ControllerProfile.default
        profile.deadzone = 0.5
        var input = GameInput()
        input.leftStickX = 0.3
        input.rightStickY = -1
        let output = profile.applyingDeadzone(to: input)
        #expect(output.leftStickX == 0, "inside the dead zone is centred")
        #expect(output.rightStickY == -1, "full travel still reaches the rim")

        input.leftStickX = 0.75
        let half = profile.applyingDeadzone(to: input)
        #expect(abs(half.leftStickX - 0.5) < 0.001, "halfway through the live band reads as half")

        #expect(ControllerProfile(deadzone: 2).deadzone == ControllerProfile.maximumDeadzone, "clamped on the way in")
        #expect(ControllerProfile(deadzone: -1).deadzone == 0)
        #expect(ControllerProfile(deadzone: .nan).deadzone == 0)
        #expect(ControllerProfile.default.applyingDeadzone(to: input).leftStickX == 0.75, "zero means untouched")
    }

    @Test func portAssignmentRoutesEachControllerToItsPlayer() {
        var profile = ControllerProfile.default
        var first = GameInput(); first.primary = true
        var second = GameInput(); second.secondary = true

        #expect(profile.portInputs(from: [first, second]).map(\.primary) == [true, false], "connection order by default")

        profile.assign(controller: 0, toPort: 1)
        #expect(profile.playerPorts == [1, 0, 2, 3], "the controller that held port 1 takes port 0")
        let swapped = profile.portInputs(from: [first, second])
        #expect(swapped[0].secondary && swapped[1].primary)

        let alone = profile.portInputs(from: [first])
        #expect(alone.count == 2 && !alone[0].primary && alone[1].primary,
                "one controller playing as Player 2 leaves port 0 silent")
        #expect(profile.portInputs(from: []).isEmpty)

        profile.assign(controller: 9, toPort: 0)
        profile.assign(controller: 0, toPort: 9)
        #expect(profile.playerPorts == [1, 0, 2, 3], "out-of-range assignments are ignored")
        #expect(ControllerProfile(playerPorts: [0, 0, 1, 2]).playerPorts == ControllerProfile.identityPorts,
                "a non-permutation resets to connection order")
    }

    @Test func stickModeOverridesTheCoresOwnChoice() {
        var stick = GameInput()
        stick.leftStickY = 1

        #expect(LibretroInputProfile.nintendo64.retroPadInput(for: stick, stickMode: .stickAlsoDPad).up,
                "forcing the stick onto the D-pad applies even to the Nintendo 64")
        #expect(!LibretroInputProfile.retroPad.retroPadInput(for: stick, stickMode: .dPadOnly).up,
                "D-pad only stops a digital core's synthesis")
        #expect(LibretroInputProfile.retroPad.retroPadInput(for: stick, stickMode: .automatic).up)
        #expect(!LibretroInputProfile.nintendo64.retroPadInput(for: stick, stickMode: .automatic).up)

        var pad = GameInput()
        pad.right = true
        pad.down = true
        let analog = LibretroInputProfile.retroPad.retroPadInput(for: pad, stickMode: .dPadAlsoStick)
        #expect(analog.leftStickX == 1 && analog.leftStickY == -1 && analog.right && analog.down)
        #expect(LibretroInputProfile.retroPad.retroPadInput(for: pad, stickMode: .automatic).leftStickX == 0)

        var both = pad
        both.leftStickX = -0.5
        #expect(LibretroInputProfile.retroPad.retroPadInput(for: both, stickMode: .dPadAlsoStick).leftStickX == -0.5,
                "a moving stick is never overwritten by the D-pad")
    }

    // MARK: Persistence

    @Test func profileSetRoundTripsThroughJSON() throws {
        var profile = ControllerProfile.default
        profile.buttonMap.setBinding(.rightTrigger, for: .tertiary)
        profile.startBinding = .home
        profile.selectBinding = .leftThumbstickButton
        profile.faceLayout = .xbox
        profile.swapShouldersAndTriggers = true
        profile.stickMode = .dPadOnly
        profile.deadzone = 0.25
        profile.assign(controller: 1, toPort: 3)

        var set = ControllerProfileSet(defaultProfile: profile)
        set.set(ControllerProfile(stickMode: .stickAlsoDPad), for: .platform(slug: "n64"), name: "Nintendo 64")
        set.set(ControllerProfile(deadzone: 0.1), for: .game(romID: 99), name: "GoldenEye 007")

        let data = try JSONEncoder().encode(set)
        let decoded = try JSONDecoder().decode(ControllerProfileSet.self, from: data)
        #expect(decoded == set)

        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let defaultJSON = try #require(json["defaultProfile"] as? [String: Any])
        let map = try #require(defaultJSON["buttonMap"] as? [String: String])
        #expect(map["tertiary"] == "rightTrigger", "the map is a readable object keyed by emulator button")
        #expect((json["gameOverrides"] as? [String: Any])?.keys.contains("99") == true)
    }

    @Test func decodingToleratesMissingAndUnknownFields() throws {
        let json = """
        {"defaultProfile": {"startBinding": "home", "buttonMap": {"primary": "buttonY", "bogus": "buttonA", "secondary": "nothing"},
                            "deadzone": 5, "playerPorts": [3, 3, 3, 3], "futureOption": true},
         "platformOverrides": {"snes": {"name": "SNES", "profile": {"faceLayout": "xbox"}}}}
        """
        let set = try JSONDecoder().decode(ControllerProfileSet.self, from: Data(json.utf8))
        #expect(set.defaultProfile.startBinding == .home)
        #expect(set.defaultProfile.selectBinding == .options, "missing keys keep their defaults")
        #expect(set.defaultProfile.buttonMap.binding(for: .primary) == .buttonY)
        #expect(set.defaultProfile.buttonMap.binding(for: .secondary) == .buttonB, "an unknown value falls back")
        #expect(set.defaultProfile.deadzone == ControllerProfile.maximumDeadzone)
        #expect(set.defaultProfile.playerPorts == ControllerProfile.identityPorts)
        #expect(set.resolve(platformSlug: "snes", romID: nil).faceLayout == .xbox)
        #expect(set.gameOverrides.isEmpty)
    }

    private static func freshDefaults() -> UserDefaults {
        let suite = "ControllerProfileTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func storePersistsEveryEditAndReloadsIt() {
        let defaults = Self.freshDefaults()
        let store = ControllerProfileStore(defaults: defaults)
        #expect(store.profiles == ControllerProfileSet(), "a fresh install has only the default profile")

        store.createOverride(for: .platform(slug: "snes"), name: "Super Nintendo")
        var edited = store.profile(for: .platform(slug: "snes"))
        edited.faceLayout = .xbox
        store.set(edited, for: .platform(slug: "snes"))
        store.createGameOverride(romID: 5, platformSlug: "snes", name: "Super Metroid")
        #expect(store.profile(for: .game(romID: 5)).faceLayout == .xbox,
                "a game override starts from the platform's override, not the bare default")
        store.createOverride(for: .platform(slug: "snes"), name: "again")
        #expect(store.profiles.override(for: .platform(slug: "snes"))?.name == "Super Nintendo", "creating twice is a no-op")

        let reloaded = ControllerProfileStore(defaults: defaults)
        #expect(reloaded.profiles == store.profiles)
        #expect(reloaded.resolve(platformSlug: "snes", romID: 5).faceLayout == .xbox)

        reloaded.removeAllOverrides()
        #expect(ControllerProfileStore(defaults: defaults).profiles.platformOverrides.isEmpty)
    }

    @Test func storeSeedsTheDefaultProfileFromTheBuild52PerKeyMapping() {
        let defaults = Self.freshDefaults()
        defaults.set("home", forKey: LegacyControllerDefaults.startBindingKey)
        defaults.set("rightTrigger", forKey: LegacyControllerDefaults.buttonMapKey(for: .primary))
        defaults.set("not-a-binding", forKey: LegacyControllerDefaults.buttonMapKey(for: .secondary))

        let store = ControllerProfileStore(defaults: defaults)
        let migrated = store.profile(for: .default)
        #expect(migrated.startBinding == .home)
        #expect(migrated.selectBinding == .options)
        #expect(migrated.buttonMap.binding(for: .primary) == .rightTrigger)
        #expect(migrated.buttonMap.binding(for: .secondary) == .buttonB)
        #expect(defaults.data(forKey: ControllerProfileStore.defaultsKey) == nil, "nothing is written until an edit")

        store.set(migrated, for: .default)
        #expect(defaults.data(forKey: ControllerProfileStore.defaultsKey) != nil)
        defaults.set("buttonY", forKey: LegacyControllerDefaults.startBindingKey)
        #expect(ControllerProfileStore(defaults: defaults).profile(for: .default).startBinding == .home,
                "once the JSON exists the legacy keys are ignored")
    }

    // MARK: The provider

    @Test func providerAppliesTheResolvedProfileAndEditsTheActiveScope() {
        let store = ControllerProfileStore(defaults: Self.freshDefaults())
        var xbox = ControllerProfile.default
        xbox.faceLayout = .xbox
        store.set(xbox, for: .game(romID: 1), name: "Game")

        let provider = ControllerInputProvider(profileStore: store)
        #expect(provider.activeScope == .default)
        #expect(provider.buttonMap == .default)

        let applied = provider.activate(platformSlug: "nes", romID: 1)
        #expect(applied == xbox)
        #expect(provider.activeScope == .game(romID: 1))
        #expect(provider.buttonMap.binding(for: .primary) == .buttonB, "the published map is the effective one")

        provider.activateDefaultProfile()
        #expect(provider.activeScope == .default)
        provider.setStartBinding(.home)
        #expect(store.profile(for: .default).startBinding == .home, "Settings edits land in the default profile")
        #expect(store.profile(for: .game(romID: 1)).startBinding == .menu, "and not in the override")
        #expect(provider.startBinding == .home)

        provider.resetButtonMap()
        #expect(store.profile(for: .default).buttonMap.isDefault)
    }
}
