import Foundation

/// One option a libretro core declared (`RETRO_ENVIRONMENT_SET_VARIABLES`),
/// as the gameplay menu lists it: the core's own description, its choices
/// in the core's order, the declared default, and the value the host answers
/// `GET_VARIABLE` with right now.
public struct CoreOption: Identifiable, Equatable, Hashable, Sendable {
    public let key: String
    /// The core's human description, "" when it declared only choices.
    public let description: String
    public let choices: [String]
    public let defaultValue: String
    public var value: String
    /// True for keys the app pins for every launch of this core
    /// (`BundledLibretroCore.launchCoreOptions`): the N64 software renderer,
    /// for example, is a requirement of the frontend, not a preference, so
    /// the menu shows it but does not offer to change it.
    public var isPinnedByApp: Bool

    public var id: String { key }
    /// What the menu calls the option: the description, else the raw key.
    public var title: String { description.isEmpty ? key : description }
    public var isDefault: Bool { value == defaultValue }

    public init(
        key: String,
        description: String,
        choices: [String],
        defaultValue: String,
        value: String,
        isPinnedByApp: Bool = false
    ) {
        self.key = key
        self.description = description
        self.choices = choices
        self.defaultValue = defaultValue
        self.value = value
        self.isPinnedByApp = isPinnedByApp
    }

    /// The choice `offset` steps from the current value, wrapping, so a
    /// single button can walk the list in either direction. A value the core
    /// did not declare (a stale stored one) steps from the first choice.
    public func choice(offset: Int) -> String? {
        guard !choices.isEmpty else { return nil }
        let current = choices.firstIndex(of: value) ?? 0
        let count = choices.count
        return choices[((current + offset) % count + count) % count]
    }

    /// Splits the "a|b|c" list the host hands over. Empty entries are
    /// dropped; a bare "" declares no choices at all.
    public static func parseChoices(_ raw: String) -> [String] {
        raw.split(separator: "|", omittingEmptySubsequences: true).map(String.init)
    }
}

/// Where the values a player chose for a core live between launches: one
/// `[key: value]` dictionary per core in `UserDefaults` (the durable store
/// that is writable on a real Apple TV). Only values that differ from the
/// core's default are kept, so a core update that changes a default is not
/// silently overridden by a value the player never chose.
public struct CoreOptionStore: @unchecked Sendable {
    public static func defaultsKey(forCore identifier: String) -> String {
        "channel3.core-options.\(identifier)"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Every stored value for the core, keyed by option name.
    public func values(forCore identifier: String) -> [String: String] {
        defaults.dictionary(forKey: Self.defaultsKey(forCore: identifier)) as? [String: String] ?? [:]
    }

    /// Stores `value` for `key`; nil forgets the key. An empty dictionary is
    /// removed rather than written.
    public func set(_ value: String?, forKey key: String, core identifier: String) {
        var stored = values(forCore: identifier)
        stored[key] = value
        let defaultsKey = Self.defaultsKey(forCore: identifier)
        if stored.isEmpty {
            defaults.removeObject(forKey: defaultsKey)
        } else {
            defaults.set(stored, forKey: defaultsKey)
        }
    }

    public func removeAll(forCore identifier: String) {
        defaults.removeObject(forKey: Self.defaultsKey(forCore: identifier))
    }

    /// The stored values to pin before the next launch of `core`, minus the
    /// keys the app pins itself: a stored value must never displace a launch
    /// requirement such as the N64 software renderer.
    public func launchValues(for core: BundledLibretroCore) -> [String: String] {
        values(forCore: core.rawValue).filter { core.launchCoreOptions[$0.key] == nil }
    }
}
