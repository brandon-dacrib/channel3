import Aptabase
import Combine
import EmulatorKit
import Foundation

/// Privacy-first usage analytics for the Apple TV app, layered over the
/// Aptabase SDK (anonymous by design: no account, no advertising identifier,
/// no persistent device ID, no IP address retained).
///
/// This wrapper is the single source of truth for **everything** the app can
/// ever transmit. The only custom values sent are:
///   - a bundled libretro core slug (e.g. `gambatte`) — never a game title,
///   - a RomM platform slug (e.g. `nintendo-64`) on missing-core errors,
///   - coarse, fixed enum outcomes for discovery / pairing / core errors.
///
/// The app never sends: server addresses, credentials/tokens, usernames,
/// library contents, ROM names, file paths, save data, or any free-form text.
///
/// Aptabase automatically attaches only generic environment facts (OS name +
/// version, app version + build, device model, locale, debug flag, and a
/// rotating session id). See `docs/analytics.md`.
@MainActor
final class Analytics: ObservableObject {
    static let shared = Analytics()

    /// Aptabase Cloud (US region) app key. Not a secret — it only authorizes
    /// anonymous event ingestion for this app.
    private static let appKey = "A-US-0485557354"

    // A new key requires fresh consent from installations that previously
    // inherited the default-on setting without a visible control.
    nonisolated static let enabledDefaultsKey = "analytics.usageSharingConsent.v1"

    /// No consent means no analytics, including on upgrade from the old key.
    /// Exposed so tests can pin the default without touching the singleton.
    /// `nonisolated` — pure UserDefaults logic, touches no main-actor state.
    nonisolated static func resolveEnabled(from defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: enabledDefaultsKey)
    }

    /// Explicit opt-in. When off, no new events are submitted to the SDK.
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledDefaultsKey) }
    }

    private var started = false

    private init() {
        isEnabled = Self.resolveEnabled(from: .standard)
    }

    /// Call once at launch. Initializing the SDK performs no network I/O and
    /// sends nothing on its own — no event leaves the device until `track` is
    /// called *and* sharing is enabled.
    func start() {
        guard !started else { return }
        started = true
        Aptabase.shared.initialize(appKey: Self.appKey)
    }

    // MARK: - Typed events (the complete set of what this app reports)

    /// App opened. Powers active-device / OS-version counts. Carries no props.
    func trackAppLaunched() {
        track("app_launched")
    }

    /// A game started on a bundled core. The core slug is the primary signal
    /// this instrumentation exists for.
    func trackCoreLaunched(_ core: BundledLibretroCore) {
        track("core_launched", ["core": core.rawValue])
    }

    /// The core rendered its first emulated frame after launch. Paired with
    /// `core_launched` (same core slug, no other data), a build where a core
    /// reports the launch but never the first frame is crashing on startup for
    /// that platform — the aggregate counterpart to a crash report.
    func trackGameplayStarted(_ core: BundledLibretroCore) {
        track("gameplay_started", ["core": core.rawValue])
    }

    /// Outcome of automatic local server discovery (no host/address included).
    func trackDiscoveryOutcome(found: Bool) {
        track("server_discovery", ["result": found ? "found" : "not_found"])
    }

    /// Terminal outcome of device pairing (no server or credential details).
    func trackPairingOutcome(_ outcome: PairingOutcome) {
        track("device_pairing", ["result": outcome.rawValue])
    }

    /// A launch failure, tagged with a fixed category. `platformSlug` is only
    /// attached for missing-core cases so we can learn which platforms need a
    /// core — a generic console name, never library or ROM data.
    func trackCoreError(
        _ category: CoreErrorCategory,
        core: BundledLibretroCore? = nil,
        platformSlug: String? = nil
    ) {
        var props = ["reason": category.rawValue]
        if let core { props["core"] = core.rawValue }
        if let platformSlug { props["platform"] = Self.sanitizedPlatform(platformSlug) }
        track("core_error", props)
    }

    enum PairingOutcome: String {
        case approved
        case denied
        case expired
        case failed
    }

    enum CoreErrorCategory: String {
        case unsupportedPlatform = "unsupported_platform"
        case coreNotBundled = "core_not_bundled"
        case requiresBIOS = "requires_bios"
        case sessionStartFailed = "session_start_failed"
        case romUnavailable = "rom_unavailable"
    }

    // MARK: - Gate

    /// Platform metadata comes from a user-controlled server. Never forward
    /// arbitrary strings, even when they are labelled as console identifiers.
    nonisolated static func sanitizedPlatform(_ slug: String) -> String {
        let allowed: Set<String> = [
            "nes", "snes", "gb", "gbc", "gba", "nds", "nintendo-64", "n64",
            "ps", "psx", "psp", "genesis", "megadrive", "mastersystem", "gamegear",
            "sg1000", "saturn", "segacd", "sega32", "3do", "arcade", "tg16",
            "turbografx16--1", "pcfx", "ngp", "ngpc", "virtualboy", "wonderswan",
            "wonderswan-color", "atari2600", "atari5200", "atari7800", "atari800",
            "jaguar", "lynx", "amiga", "c64", "colecovision", "dos"
        ]
        return allowed.contains(slug) ? slug : "other"
    }

    private func track(_ name: String, _ props: [String: String] = [:]) {
        guard started, isEnabled else { return }
        // Cast selects Aptabase's `[String: Any]` overload; props are always
        // short, fixed-vocabulary strings assembled above.
        Aptabase.shared.trackEvent(name, with: props as [String: Any])
    }
}
