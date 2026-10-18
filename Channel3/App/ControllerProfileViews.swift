import Channel3API
import EmulatorKit
import SwiftUI

/// The platforms offered for a per-platform profile when no RomM library is
/// loaded (or the server has not answered yet): one representative RomM slug
/// per bundled core, so the list is never empty. With a library loaded the
/// server's own platforms are shown instead.
enum KnownPlatformCatalogue {
    static let entries: [(slug: String, name: String)] = [
        ("nes", "Nintendo Entertainment System"),
        ("snes", "Super Nintendo"),
        ("n64", "Nintendo 64"),
        ("gb", "Game Boy"),
        ("gbc", "Game Boy Color"),
        ("gba", "Game Boy Advance"),
        ("nds", "Nintendo DS"),
        ("virtualboy", "Virtual Boy"),
        ("genesis", "Sega Genesis / Mega Drive"),
        ("sms", "Sega Master System"),
        ("gamegear", "Sega Game Gear"),
        ("saturn", "Sega Saturn"),
        ("psx", "PlayStation"),
        ("tg16", "TurboGrafx-16 / PC Engine"),
        ("pc-fx", "PC-FX"),
        ("atari2600", "Atari 2600"),
        ("atari5200", "Atari 5200 / 800"),
        ("atari7800", "Atari 7800"),
        ("lynx", "Atari Lynx"),
        ("jaguar", "Atari Jaguar"),
        ("neo-geo-pocket", "Neo Geo Pocket"),
        ("wonderswan", "WonderSwan"),
        ("colecovision", "ColecoVision"),
        ("c64", "Commodore 64"),
        ("amiga", "Amiga"),
        ("dos", "DOS"),
        ("doom", "Doom"),
    ]
}

/// One platform row's worth of identity, from the server or the catalogue.
struct ProfilePlatformEntry: Identifiable, Hashable {
    let slug: String
    let name: String
    var id: String { ControllerProfileSet.platformKey(slug) }
}

/// Lists every platform with whether it has its own controller profile, and
/// opens the editor for one.
struct PlatformProfilesView: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @ObservedObject private var store: ControllerProfileStore
    @State private var editing: ProfilePlatformEntry?

    init(store: ControllerProfileStore) {
        self.store = store
    }

    private var entries: [ProfilePlatformEntry] {
        var seen = Set<String>()
        var list = [ProfilePlatformEntry]()
        func add(_ entry: ProfilePlatformEntry) {
            guard seen.insert(entry.id).inserted else { return }
            list.append(entry)
        }
        if connection.platforms.isEmpty {
            KnownPlatformCatalogue.entries.forEach { add(ProfilePlatformEntry(slug: $0.slug, name: $0.name)) }
        } else {
            connection.platforms.forEach { add(ProfilePlatformEntry(slug: $0.slug, name: $0.displayName)) }
        }
        // An override for a platform the current library does not list is
        // still shown, so it can be found and removed.
        for (scope, override) in store.profiles.platformOverrideScopes {
            if case let .platform(slug) = scope { add(ProfilePlatformEntry(slug: slug, name: override.name)) }
        }
        return list
    }

    var body: some View {
        ZStack {
            BrandPageBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ProfileScreenHeader(
                        icon: "square.grid.2x2.fill",
                        title: "Controller per platform",
                        subtitle: "A platform's profile applies to every game on it unless the game has its own. Platforms without one use the default."
                    )
                    ForEach(entries) { entry in
                        ProfileListRow(
                            title: entry.name,
                            subtitle: store.profiles.hasOverride(for: .platform(slug: entry.slug)) ? "Customized" : "Uses the default profile",
                            isCustomized: store.profiles.hasOverride(for: .platform(slug: entry.slug))
                        ) { editing = entry }
                        .accessibilityIdentifier("platform-profile-\(entry.id)")
                    }
                }
                .padding(.horizontal, 80)
                .padding(.vertical, 56)
            }
        }
        .navigationTitle("")
        .navigationDestination(item: $editing) { entry in
            ControllerProfileEditorView(
                store: store,
                scope: .platform(slug: entry.slug),
                title: entry.name,
                platformSlug: entry.slug,
                platformName: entry.name
            )
        }
    }
}

/// Lists the games that have their own profile. A game's profile is created
/// from its detail screen; this screen is where they are reviewed and removed.
struct GameProfilesView: View {
    @ObservedObject private var store: ControllerProfileStore
    @State private var editing: GameProfileEntry?

    private struct GameProfileEntry: Identifiable, Hashable {
        let romID: Int
        let name: String
        var id: Int { romID }
    }

    init(store: ControllerProfileStore) {
        self.store = store
    }

    private var entries: [GameProfileEntry] {
        store.profiles.gameOverrideScopes.compactMap { scope, override in
            if case let .game(romID) = scope { return GameProfileEntry(romID: romID, name: override.name) }
            return nil
        }
    }

    var body: some View {
        ZStack {
            BrandPageBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ProfileScreenHeader(
                        icon: "gamecontroller.fill",
                        title: "Controller per game",
                        subtitle: "Games with their own profile. To give a game one, open it in the library and choose Controller."
                    )
                    if entries.isEmpty {
                        Text("No game has its own controller profile yet.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .padding(.top, 12)
                            .focusable()
                            .accessibilityIdentifier("game-profiles-empty")
                    }
                    ForEach(entries) { entry in
                        ProfileListRow(title: entry.name, subtitle: "Customized", isCustomized: true) { editing = entry }
                            .accessibilityIdentifier("game-profile-\(entry.romID)")
                    }
                }
                .padding(.horizontal, 80)
                .padding(.vertical, 56)
            }
        }
        .navigationTitle("")
        .navigationDestination(item: $editing) { entry in
            ControllerProfileEditorView(store: store, scope: .game(romID: entry.romID), title: entry.name)
        }
    }
}

/// Edits the profile stored at one scope. For the default scope the options
/// are always live; for a platform or game the screen first offers to create
/// the override (a copy of what that scope resolves to today) and, once it
/// exists, to remove it again.
struct ControllerProfileEditorView: View {
    let scope: ControllerProfileScope
    let title: String
    /// For a game scope: the platform the game is on, so a new override
    /// starts from the platform's profile when there is one.
    var platformSlug: String?
    var platformName: String?

    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @ObservedObject private var store: ControllerProfileStore

    /// `store` is the provider's own `profileStore` (the single provider's
    /// single store, CLAUDE.md); every screen passes it through so there is
    /// one source of truth and one object to observe.
    init(
        store: ControllerProfileStore,
        scope: ControllerProfileScope,
        title: String,
        platformSlug: String? = nil,
        platformName: String? = nil
    ) {
        self.scope = scope
        self.title = title
        self.platformSlug = platformSlug
        self.platformName = platformName
        _store = ObservedObject(wrappedValue: store)
    }

    private var isDefaultScope: Bool {
        if case .default = scope { return true }
        return false
    }

    private var hasOverride: Bool { store.profiles.hasOverride(for: scope) }
    private var isEditable: Bool { isDefaultScope || hasOverride }

    private var profile: ControllerProfile { store.profile(for: scope) }

    private var statusText: String {
        switch scope {
        case .default:
            return "Every platform and game starts from this profile."
        case .platform:
            return hasOverride
                ? "Games on this platform use this profile unless they have their own."
                : "Games on this platform use the default profile."
        case let .game(romID):
            if hasOverride { return "Only this game uses this profile." }
            let resolved = store.profiles.resolution(platformSlug: platformSlug, romID: romID).scope
            if case .platform = resolved {
                return "This game uses the \(platformName ?? "platform") profile."
            }
            return "This game uses the default profile."
        }
    }

    var body: some View {
        ZStack {
            BrandPageBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 34) {
                    ProfileScreenHeader(
                        icon: isDefaultScope ? "slider.horizontal.3" : "gamecontroller.fill",
                        title: isDefaultScope ? "Default controller profile" : title,
                        subtitle: statusText
                    )
                    .accessibilityIdentifier("profile-editor-status")

                    if !isDefaultScope {
                        overrideControls
                    }
                    if isEditable {
                        layoutSection
                        stickSection
                        buttonSection
                        playerSection
                    }
                }
                .frame(maxWidth: 1500, alignment: .leading)
                .padding(.horizontal, 80)
                .padding(.vertical, 56)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
    }

    // MARK: Sections

    private var overrideControls: some View {
        ProfileCard {
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(hasOverride ? "Customized" : "Not customized")
                        .font(.title3.bold())
                    Text(hasOverride
                         ? "Remove the customization to go back to the profile this \(scopeNoun) inherited."
                         : "Start from the profile this \(scopeNoun) uses today and change what you like.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 24)
                if hasOverride {
                    Button("Remove customization") {
                        store.removeOverride(for: scope)
                        controllerInput.reloadActiveProfile()
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("profile-remove-override")
                } else {
                    Button("Customize for this \(scopeNoun)") {
                        switch scope {
                        case .default:
                            break
                        case .platform:
                            store.createOverride(for: scope, name: title)
                        case let .game(romID):
                            if let platformSlug {
                                store.createGameOverride(romID: romID, platformSlug: platformSlug, name: title)
                            } else {
                                store.createOverride(for: scope, name: title)
                            }
                        }
                        controllerInput.reloadActiveProfile()
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("profile-create-override")
                }
            }
        }
    }

    private var scopeNoun: String {
        switch scope {
        case .default: "profile"
        case .platform: "platform"
        case .game: "game"
        }
    }

    private var layoutSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            ProfileSectionHeading(
                "Layout",
                subtitle: "Presets applied on top of the button map below. Xbox swaps A with B and X with Y so the bottom button confirms."
            )
            ProfileCard(spacing: 0) {
                ProfilePickerRow(
                    icon: "a.circle.fill", color: .green,
                    title: "Face buttons", subtitle: "Nintendo keeps the emulator's labels",
                    selection: binding(\.faceLayout)
                ) {
                    ForEach(ControllerFaceLayout.allCases) { Text($0.label).tag($0) }
                }
                .accessibilityIdentifier("profile-face-layout")
                Divider().opacity(0.22)
                ProfileToggleRow(
                    icon: "arrow.up.arrow.down", color: .teal,
                    title: "Swap shoulders and triggers",
                    subtitle: "L ↔ L2 and R ↔ R2 for every binding, including Start and Select",
                    isOn: binding(\.swapShouldersAndTriggers)
                )
                .accessibilityIdentifier("profile-swap-shoulders")
            }
        }
    }

    private var stickSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            ProfileSectionHeading(
                "Sticks and D-pad",
                subtitle: "By default the core decides whether the left stick also presses the D-pad (digital consoles yes, Nintendo 64 no)."
            )
            ProfileCard(spacing: 0) {
                ProfilePickerRow(
                    icon: "dpad.fill", color: .orange,
                    title: "Left stick and D-pad", subtitle: "How the two relate on the way into the game",
                    selection: binding(\.stickMode)
                ) {
                    ForEach(ControllerStickMode.allCases) { Text($0.label).tag($0) }
                }
                .accessibilityIdentifier("profile-stick-mode")
                Divider().opacity(0.22)
                ProfilePickerRow(
                    icon: "circle.dashed", color: .purple,
                    title: "Stick dead zone", subtitle: "Travel that counts as centred, on top of the pad's own",
                    selection: deadzoneBinding
                ) {
                    ForEach(Self.deadzoneSteps, id: \.self) { step in
                        Text(step == 0 ? "Off" : "\(Int((step * 100).rounded()))%").tag(step)
                    }
                }
                .accessibilityIdentifier("profile-deadzone")
            }
        }
    }

    private static let deadzoneSteps: [Float] = [0, 0.1, 0.2, 0.3, 0.4, 0.5]

    private var deadzoneBinding: Binding<Float> {
        Binding(
            get: {
                let value = profile.deadzone
                return Self.deadzoneSteps.min { abs($0 - value) < abs($1 - value) } ?? 0
            },
            set: { value in update { $0.deadzone = value } }
        )
    }

    private var buttonSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                ProfileSectionHeading(
                    "Buttons",
                    subtitle: "Which physical control each emulator button, Start, and Select use. The layout presets above are applied afterwards."
                )
                Spacer(minLength: 24)
                Button("Reset buttons") {
                    update {
                        $0.buttonMap = .default
                        $0.startBinding = .menu
                        $0.selectBinding = .options
                    }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("profile-reset-buttons")
            }
            ProfileCard(spacing: 0) {
                ForEach(Array(GameButton.allCases.enumerated()), id: \.element.id) { index, button in
                    ProfilePickerRow(
                        icon: "circle.circle.fill", color: .green,
                        title: button.label, subtitle: "Default: \(button.defaultBinding.label)",
                        selection: Binding(
                            get: { profile.buttonMap.binding(for: button) },
                            set: { newValue in update { $0.buttonMap.setBinding(newValue, for: button) } }
                        )
                    ) {
                        ForEach(ControllerBinding.assignableGameControls) { Text($0.label).tag($0) }
                    }
                    .accessibilityIdentifier("profile-button-\(button.rawValue)")
                    Divider().opacity(0.22)
                }
                ProfilePickerRow(
                    icon: "play.fill", color: .blue,
                    title: "Start", subtitle: "Default: Menu",
                    selection: binding(\.startBinding)
                ) {
                    ForEach(ControllerBinding.allCases) { Text($0.label).tag($0) }
                }
                .accessibilityIdentifier("profile-start")
                Divider().opacity(0.22)
                ProfilePickerRow(
                    icon: "line.3.horizontal", color: .blue,
                    title: "Select", subtitle: "Default: Options",
                    selection: binding(\.selectBinding)
                ) {
                    ForEach(ControllerBinding.allCases) { Text($0.label).tag($0) }
                }
                .accessibilityIdentifier("profile-select")
            }
        }
    }

    private var playerSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            ProfileSectionHeading(
                "Players",
                subtitle: "Which player each connected controller is, in the order they connected. Choosing a player another controller holds swaps the two."
            )
            ProfileCard(spacing: 0) {
                ForEach(0..<ControllerProfile.portCount, id: \.self) { index in
                    ProfilePickerRow(
                        icon: "person.fill", color: .pink,
                        title: "Controller \(index + 1)",
                        subtitle: index < controllerInput.controllerNames.count
                            ? controllerInput.controllerNames[index]
                            : "Not connected",
                        selection: Binding(
                            get: { profile.playerPorts[index] },
                            set: { port in update { $0.assign(controller: index, toPort: port) } }
                        )
                    ) {
                        ForEach(0..<ControllerProfile.portCount, id: \.self) { Text("Player \($0 + 1)").tag($0) }
                    }
                    .accessibilityIdentifier("profile-player-\(index + 1)")
                    if index < ControllerProfile.portCount - 1 {
                        Divider().opacity(0.22)
                    }
                }
            }
        }
    }

    // MARK: Editing

    private func binding<Value>(_ keyPath: WritableKeyPath<ControllerProfile, Value>) -> Binding<Value> {
        Binding(
            get: { profile[keyPath: keyPath] },
            set: { newValue in update { $0[keyPath: keyPath] = newValue } }
        )
    }

    private func update(_ change: (inout ControllerProfile) -> Void) {
        var edited = profile
        change(&edited)
        store.set(edited, for: scope)
        controllerInput.reloadActiveProfile()
    }
}

// MARK: - Shared pieces

struct ProfileScreenHeader: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 26) {
            Image(systemName: icon)
                .font(.system(size: 45, weight: .semibold))
                .frame(width: 88, height: 88)
                .foregroundStyle(BrandPalette.highlight)
                .background(BrandPalette.accent.opacity(0.2), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, 10)
    }
}

struct ProfileSectionHeading: View {
    let title: String
    let subtitle: String

    init(_ title: String, subtitle: String) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title.bold())
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 1_250, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ProfileCard<Content: View>: View {
    var spacing: CGFloat = 22
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 22, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing, content: content)
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(.white.opacity(0.075), lineWidth: 1)
            }
    }
}

/// A navigation row in the same card style as the Settings list.
struct ProfileListRow: View {
    let title: String
    let subtitle: String
    let isCustomized: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: isCustomized ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 34))
                    .frame(width: 72, height: 72)
                    .background((isCustomized ? BrandPalette.highlight : Color.white).opacity(0.18), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(isCustomized ? BrandPalette.highlight : Color.white.opacity(0.6))
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold()).lineLimit(1)
                    Text(subtitle).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(22)
            .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .focusRing(cornerRadius: 24)
        }
        .buttonStyle(CardFocusStyle(scale: 1.03))
        .raisedWhenFocused()
        .accessibilityValue(isCustomized ? "Customized" : "Default")
    }
}

struct ProfilePickerRow<Selection: Hashable, Options: View>: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    @Binding var selection: Selection
    @ViewBuilder let options: () -> Options

    init(
        icon: String, color: Color, title: String, subtitle: String,
        selection: Binding<Selection>,
        @ViewBuilder options: @escaping () -> Options
    ) {
        self.icon = icon
        self.color = color
        self.title = title
        self.subtitle = subtitle
        _selection = selection
        self.options = options
    }

    var body: some View {
        HStack(spacing: 24) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 54, height: 54)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.title3.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 560, alignment: .leading)
            Spacer(minLength: 24)
            Picker(title, selection: $selection, content: options)
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 420, alignment: .leading)
        }
        .padding(.vertical, 20)
    }
}

struct ProfileToggleRow: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        // Untinted and without an extra plate (tvos-ui-learnings §12).
        Toggle(isOn: $isOn) {
            HStack(spacing: 24) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 54, height: 54)
                    .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.title3.bold()).lineLimit(1)
                    Text(subtitle)
                        .font(.subheadline)
                        .opacity(0.7)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 6)
        }
    }
}
