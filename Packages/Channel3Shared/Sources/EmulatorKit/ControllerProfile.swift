import Foundation

/// Which face-button layout the player expects: the emulator's own labels
/// (Nintendo: A on the right, B at the bottom, matching the on-screen names
/// of every bundled console) or the Xbox/PlayStation arrangement where the
/// bottom button confirms and the right one cancels. Xbox swaps A with B and
/// X with Y on top of whatever the button map says, so a hand-made map keeps
/// working when the layout changes.
public enum ControllerFaceLayout: String, CaseIterable, Identifiable, Sendable, Codable {
    case nintendo
    case xbox

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .nintendo: "Nintendo (A right, B bottom)"
        case .xbox: "Xbox (A bottom, B right)"
        }
    }
}

/// How the left stick and the D-pad relate on the way into the core. The
/// core decides by default (`LibretroInputProfile`: digital consoles steer
/// with either, the Nintendo 64 keeps them apart); the other cases are the
/// player's override for games that want it the other way.
public enum ControllerStickMode: String, CaseIterable, Identifiable, Sendable, Codable {
    /// The running core's profile decides (the behaviour before profiles).
    case automatic
    /// The left stick also presses the D-pad, whatever the core prefers.
    case stickAlsoDPad
    /// Only the D-pad steers; the stick stays analog.
    case dPadOnly
    /// The D-pad also drives the left stick to its full extent, for analog
    /// games played on a pad without a usable stick.
    case dPadAlsoStick

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .automatic: "Core decides"
        case .stickAlsoDPad: "Left stick also D-pad"
        case .dPadOnly: "D-pad only"
        case .dPadAlsoStick: "D-pad also moves stick"
        }
    }
}

/// Everything a player can set about how one controller reaches a game: the
/// button map, Start and Select, the face layout, shoulder/trigger swap, the
/// stick mode, a stick dead zone, and which libretro port each connected
/// controller plays on. A profile is a value; `ControllerProfileSet` keeps
/// the default and the per-platform / per-game overrides, and
/// `ControllerInputProvider.apply(_:)` makes one live.
public struct ControllerProfile: Equatable, Sendable, Codable {
    public var buttonMap: ControllerButtonMap
    public var startBinding: ControllerBinding
    public var selectBinding: ControllerBinding
    public var faceLayout: ControllerFaceLayout
    /// Swaps each shoulder with the trigger below it (L ↔ L2, R ↔ R2) for
    /// every binding in the profile, so a pad whose triggers are easier to
    /// reach plays shoulder-heavy games comfortably.
    public var swapShouldersAndTriggers: Bool
    public var stickMode: ControllerStickMode
    /// Radial dead zone (0…0.9) applied to both sticks on top of the pad's
    /// own. Travel inside it reads as centred; the rest is rescaled so full
    /// deflection still reaches ±1.
    public var deadzone: Float
    /// `playerPorts[i]` is the libretro port the i-th connected controller
    /// plays on. Always a permutation of 0…3; anything else resets to
    /// connection order.
    public var playerPorts: [Int]

    public static let portCount = 4
    public static let maximumDeadzone: Float = 0.9
    public static let identityPorts = Array(0..<portCount)

    public init(
        buttonMap: ControllerButtonMap = .default,
        startBinding: ControllerBinding = .menu,
        selectBinding: ControllerBinding = .options,
        faceLayout: ControllerFaceLayout = .nintendo,
        swapShouldersAndTriggers: Bool = false,
        stickMode: ControllerStickMode = .automatic,
        deadzone: Float = 0,
        playerPorts: [Int] = ControllerProfile.identityPorts
    ) {
        self.buttonMap = buttonMap
        self.startBinding = startBinding
        self.selectBinding = selectBinding
        self.faceLayout = faceLayout
        self.swapShouldersAndTriggers = swapShouldersAndTriggers
        self.stickMode = stickMode
        self.deadzone = Self.clampedDeadzone(deadzone)
        self.playerPorts = Self.validPorts(playerPorts)
    }

    public static let `default` = ControllerProfile()

    // MARK: Codable (tolerant: a missing key keeps its default)

    private enum CodingKeys: String, CodingKey {
        case buttonMap, startBinding, selectBinding, faceLayout
        case swapShouldersAndTriggers, stickMode, deadzone, playerPorts
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ControllerProfile.default
        self.init(
            buttonMap: try container.decodeIfPresent(ControllerButtonMap.self, forKey: .buttonMap) ?? defaults.buttonMap,
            startBinding: try container.decodeIfPresent(ControllerBinding.self, forKey: .startBinding) ?? defaults.startBinding,
            selectBinding: try container.decodeIfPresent(ControllerBinding.self, forKey: .selectBinding) ?? defaults.selectBinding,
            faceLayout: try container.decodeIfPresent(ControllerFaceLayout.self, forKey: .faceLayout) ?? defaults.faceLayout,
            swapShouldersAndTriggers: try container.decodeIfPresent(Bool.self, forKey: .swapShouldersAndTriggers) ?? defaults.swapShouldersAndTriggers,
            stickMode: try container.decodeIfPresent(ControllerStickMode.self, forKey: .stickMode) ?? defaults.stickMode,
            deadzone: try container.decodeIfPresent(Float.self, forKey: .deadzone) ?? defaults.deadzone,
            playerPorts: try container.decodeIfPresent([Int].self, forKey: .playerPorts) ?? defaults.playerPorts
        )
    }

    // MARK: Effective bindings

    /// The button map the provider reads physical controls through: the
    /// stored map with the face layout and the shoulder/trigger swap applied.
    public var effectiveButtonMap: ControllerButtonMap {
        var map = ControllerButtonMap()
        for button in GameButton.allCases {
            map.setBinding(effectiveBinding(buttonMap.binding(for: button)), for: button)
        }
        return map
    }

    public var effectiveStartBinding: ControllerBinding { effectiveBinding(startBinding) }
    public var effectiveSelectBinding: ControllerBinding { effectiveBinding(selectBinding) }

    /// Where a stored binding lands on the pad once the layout and the swap
    /// are taken into account.
    public func effectiveBinding(_ binding: ControllerBinding) -> ControllerBinding {
        var result = binding
        if faceLayout == .xbox {
            switch result {
            case .buttonA: result = .buttonB
            case .buttonB: result = .buttonA
            case .buttonX: result = .buttonY
            case .buttonY: result = .buttonX
            default: break
            }
        }
        if swapShouldersAndTriggers {
            switch result {
            case .leftShoulder: result = .leftTrigger
            case .leftTrigger: result = .leftShoulder
            case .rightShoulder: result = .rightTrigger
            case .rightTrigger: result = .rightShoulder
            default: break
            }
        }
        return result
    }

    // MARK: Per-frame transforms

    /// Applies the dead zone to both sticks of one snapshot.
    public func applyingDeadzone(to input: GameInput) -> GameInput {
        guard deadzone > 0 else { return input }
        var output = input
        (output.leftStickX, output.leftStickY) = Self.deadzoned(input.leftStickX, input.leftStickY, deadzone: deadzone)
        (output.rightStickX, output.rightStickY) = Self.deadzoned(input.rightStickX, input.rightStickY, deadzone: deadzone)
        return output
    }

    /// Radial dead zone with rescaling: magnitude at or below `deadzone`
    /// is centred, and the band above it is stretched so that full travel
    /// still reports 1.
    static func deadzoned(_ x: Float, _ y: Float, deadzone: Float) -> (Float, Float) {
        let magnitude = (x * x + y * y).squareRoot()
        guard magnitude > deadzone, deadzone < 1 else { return (0, 0) }
        let scaled = min(1, (magnitude - deadzone) / (1 - deadzone))
        return (x / magnitude * scaled, y / magnitude * scaled)
    }

    /// Reorders per-controller snapshots into per-port snapshots. Port `p`
    /// carries the input of the controller whose `playerPorts` entry is `p`,
    /// or nothing when no connected controller is assigned there. The
    /// result is as long as the highest port in use plus one, so a single
    /// controller playing as Player 2 yields `[empty, input]`.
    public func portInputs(from controllerInputs: [GameInput]) -> [GameInput] {
        var highestPort = -1
        for (index, _) in controllerInputs.prefix(Self.portCount).enumerated() {
            highestPort = max(highestPort, playerPorts[index])
        }
        guard highestPort >= 0 else { return [] }
        var ports = Array(repeating: GameInput(), count: highestPort + 1)
        for (index, input) in controllerInputs.prefix(Self.portCount).enumerated() {
            ports[playerPorts[index]] = input
        }
        return ports
    }

    /// Moves controller `index` to `port`, swapping with whichever controller
    /// held that port so the assignment stays a permutation.
    public mutating func assign(controller index: Int, toPort port: Int) {
        guard playerPorts.indices.contains(index), (0..<Self.portCount).contains(port) else { return }
        if let other = playerPorts.firstIndex(of: port) {
            playerPorts[other] = playerPorts[index]
        }
        playerPorts[index] = port
    }

    static func clampedDeadzone(_ value: Float) -> Float {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), maximumDeadzone)
    }

    static func validPorts(_ ports: [Int]) -> [Int] {
        ports.count == portCount && Set(ports) == Set(identityPorts) ? ports : identityPorts
    }
}

/// Where a profile applies. Overrides are whole profiles, created as a copy
/// of the default and edited from there, so resolving is a lookup rather
/// than a merge.
public enum ControllerProfileScope: Hashable, Sendable {
    case `default`
    case platform(slug: String)
    case game(romID: Int)
}

/// One override with the name it is listed under, because the platform or
/// game it belongs to may not be loaded when the list is shown.
public struct ControllerProfileOverride: Equatable, Sendable, Codable {
    public var name: String
    public var profile: ControllerProfile

    public init(name: String, profile: ControllerProfile) {
        self.name = name
        self.profile = profile
    }
}

/// The default profile plus every override, and the pure resolution over
/// them: a game override wins, then its platform's, then the default.
public struct ControllerProfileSet: Equatable, Sendable, Codable {
    public var defaultProfile: ControllerProfile
    /// Keyed by RomM platform slug, normalised with `platformKey(_:)`.
    public var platformOverrides: [String: ControllerProfileOverride]
    /// Keyed by RomM ROM id, as a string so the JSON stays an object.
    public var gameOverrides: [String: ControllerProfileOverride]

    public init(
        defaultProfile: ControllerProfile = .default,
        platformOverrides: [String: ControllerProfileOverride] = [:],
        gameOverrides: [String: ControllerProfileOverride] = [:]
    ) {
        self.defaultProfile = defaultProfile
        self.platformOverrides = platformOverrides
        self.gameOverrides = gameOverrides
    }

    private enum CodingKeys: String, CodingKey {
        case defaultProfile, platformOverrides, gameOverrides
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            defaultProfile: try container.decodeIfPresent(ControllerProfile.self, forKey: .defaultProfile) ?? .default,
            platformOverrides: try container.decodeIfPresent([String: ControllerProfileOverride].self, forKey: .platformOverrides) ?? [:],
            gameOverrides: try container.decodeIfPresent([String: ControllerProfileOverride].self, forKey: .gameOverrides) ?? [:]
        )
    }

    /// RomM spells the same platform `game-boy`, `game_boy`, or `Game-Boy`
    /// depending on where the slug came from; one key for all of them.
    public static func platformKey(_ slug: String) -> String {
        slug.lowercased().replacingOccurrences(of: "_", with: "-")
    }

    static func gameKey(_ romID: Int) -> String { String(romID) }

    /// The profile a launch of `romID` on `platformSlug` should use.
    public func resolve(platformSlug: String?, romID: Int?) -> ControllerProfile {
        resolution(platformSlug: platformSlug, romID: romID).profile
    }

    /// The profile and which scope supplied it, for the UI to say so.
    public func resolution(platformSlug: String?, romID: Int?) -> (profile: ControllerProfile, scope: ControllerProfileScope) {
        if let romID, let override = gameOverrides[Self.gameKey(romID)] {
            return (override.profile, .game(romID: romID))
        }
        if let platformSlug, let override = platformOverrides[Self.platformKey(platformSlug)] {
            return (override.profile, .platform(slug: Self.platformKey(platformSlug)))
        }
        return (defaultProfile, .default)
    }

    public func override(for scope: ControllerProfileScope) -> ControllerProfileOverride? {
        switch scope {
        case .default: nil
        case let .platform(slug): platformOverrides[Self.platformKey(slug)]
        case let .game(romID): gameOverrides[Self.gameKey(romID)]
        }
    }

    public func hasOverride(for scope: ControllerProfileScope) -> Bool {
        override(for: scope) != nil
    }

    /// The profile currently stored at `scope`: the override if one exists,
    /// else what a launch in that scope would resolve to.
    public func profile(for scope: ControllerProfileScope) -> ControllerProfile {
        switch scope {
        case .default: defaultProfile
        case let .platform(slug): resolve(platformSlug: slug, romID: nil)
        case let .game(romID): gameOverrides[Self.gameKey(romID)]?.profile ?? defaultProfile
        }
    }

    /// Stores `profile` at `scope`. For an override scope the name is kept
    /// from an existing entry when `name` is nil.
    public mutating func set(_ profile: ControllerProfile, for scope: ControllerProfileScope, name: String? = nil) {
        switch scope {
        case .default:
            defaultProfile = profile
        case let .platform(slug):
            let key = Self.platformKey(slug)
            let existing = platformOverrides[key]
            platformOverrides[key] = ControllerProfileOverride(name: name ?? existing?.name ?? slug, profile: profile)
        case let .game(romID):
            let key = Self.gameKey(romID)
            let existing = gameOverrides[key]
            gameOverrides[key] = ControllerProfileOverride(name: name ?? existing?.name ?? key, profile: profile)
        }
    }

    public mutating func removeOverride(for scope: ControllerProfileScope) {
        switch scope {
        case .default: break
        case let .platform(slug): platformOverrides[Self.platformKey(slug)] = nil
        case let .game(romID): gameOverrides[Self.gameKey(romID)] = nil
        }
    }

    /// Game overrides, newest name order is not tracked, so sorted by name.
    public var gameOverrideScopes: [(scope: ControllerProfileScope, override: ControllerProfileOverride)] {
        gameOverrides.compactMap { key, value in
            Int(key).map { (ControllerProfileScope.game(romID: $0), value) }
        }
        .sorted { $0.override.name.localizedCaseInsensitiveCompare($1.override.name) == .orderedAscending }
    }

    public var platformOverrideScopes: [(scope: ControllerProfileScope, override: ControllerProfileOverride)] {
        platformOverrides.map { (ControllerProfileScope.platform(slug: $0.key), $0.value) }
            .sorted { $0.override.name.localizedCaseInsensitiveCompare($1.override.name) == .orderedAscending }
    }
}

/// Persists a `ControllerProfileSet` as one JSON blob in `UserDefaults` —
/// the only store that is both durable and writable on a real Apple TV
/// without falling back to `Library/Caches`. On first run it seeds the
/// default profile from the per-key bindings builds ≤ 52 wrote, so an
/// existing mapping survives the upgrade.
@MainActor
public final class ControllerProfileStore: ObservableObject {
    public static let defaultsKey = "games.channel3.atv.controller.profiles"

    @Published public private(set) var profiles: ControllerProfileSet {
        didSet { save() }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        profiles = Self.load(from: defaults)
    }

    public func resolve(platformSlug: String?, romID: Int?) -> ControllerProfile {
        profiles.resolve(platformSlug: platformSlug, romID: romID)
    }

    public func profile(for scope: ControllerProfileScope) -> ControllerProfile {
        profiles.profile(for: scope)
    }

    public func set(_ profile: ControllerProfile, for scope: ControllerProfileScope, name: String? = nil) {
        profiles.set(profile, for: scope, name: name)
    }

    /// Creates an override at `scope` as a copy of what that scope resolves
    /// to today, so editing starts from the familiar layout.
    public func createOverride(for scope: ControllerProfileScope, name: String) {
        guard !profiles.hasOverride(for: scope) else { return }
        let seed: ControllerProfile = switch scope {
        case .default: profiles.defaultProfile
        case let .platform(slug): profiles.resolve(platformSlug: slug, romID: nil)
        case let .game(romID): profiles.resolve(platformSlug: nil, romID: romID)
        }
        profiles.set(seed, for: scope, name: name)
    }

    /// Like `createOverride`, but a game override also inherits its
    /// platform's override when there is one.
    public func createGameOverride(romID: Int, platformSlug: String, name: String) {
        let scope = ControllerProfileScope.game(romID: romID)
        guard !profiles.hasOverride(for: scope) else { return }
        profiles.set(profiles.resolve(platformSlug: platformSlug, romID: nil), for: scope, name: name)
    }

    public func removeOverride(for scope: ControllerProfileScope) {
        profiles.removeOverride(for: scope)
    }

    public func removeAllOverrides() {
        profiles.platformOverrides = [:]
        profiles.gameOverrides = [:]
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }

    private static func load(from defaults: UserDefaults) -> ControllerProfileSet {
        if let data = defaults.data(forKey: defaultsKey),
           let set = try? JSONDecoder().decode(ControllerProfileSet.self, from: data) {
            return set
        }
        return ControllerProfileSet(defaultProfile: LegacyControllerDefaults.profile(from: defaults))
    }
}

/// The per-binding keys builds ≤ 52 used for the single global mapping.
/// Read once to seed the default profile; never written again.
enum LegacyControllerDefaults {
    static let startBindingKey = "games.channel3.atv.controller.startBinding"
    static let selectBindingKey = "games.channel3.atv.controller.selectBinding"

    static func buttonMapKey(for button: GameButton) -> String {
        "games.channel3.atv.controller.buttonMap.\(button.rawValue)"
    }

    static func profile(from defaults: UserDefaults) -> ControllerProfile {
        var profile = ControllerProfile.default
        profile.startBinding = binding(for: startBindingKey, in: defaults) ?? .menu
        profile.selectBinding = binding(for: selectBindingKey, in: defaults) ?? .options
        for button in GameButton.allCases {
            if let binding = binding(for: buttonMapKey(for: button), in: defaults) {
                profile.buttonMap.setBinding(binding, for: button)
            }
        }
        return profile
    }

    private static func binding(for key: String, in defaults: UserDefaults) -> ControllerBinding? {
        defaults.string(forKey: key).flatMap(ControllerBinding.init(rawValue:))
    }
}
