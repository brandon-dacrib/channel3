import Combine
import Foundation
@preconcurrency import GameController

public enum ControllerBinding: String, CaseIterable, Identifiable, Sendable, Codable {
    case menu
    case options
    case home
    case buttonA
    case buttonB
    case buttonX
    case buttonY
    case leftShoulder
    case rightShoulder
    case leftTrigger
    case rightTrigger
    case leftThumbstickButton
    case rightThumbstickButton

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .menu: "Menu"
        case .options: "Options"
        case .home: "Home"
        case .buttonA: "A"
        case .buttonB: "B"
        case .buttonX: "X"
        case .buttonY: "Y"
        case .leftShoulder: "Left shoulder"
        case .rightShoulder: "Right shoulder"
        case .leftTrigger: "Left trigger"
        case .rightTrigger: "Right trigger"
        case .leftThumbstickButton: "Left stick click"
        case .rightThumbstickButton: "Right stick click"
        }
    }

    /// Physical controls a player may assign to an emulator button. Excludes
    /// System/Menu/Options/Home, which own navigation and Start/Select.
    public static let assignableGameControls: [ControllerBinding] = [
        .buttonA, .buttonB, .buttonX, .buttonY,
        .leftShoulder, .rightShoulder, .leftTrigger, .rightTrigger,
        .leftThumbstickButton, .rightThumbstickButton
    ]
}

/// An emulator (RetroPad) button whose physical control a player can remap.
/// Labels mirror the emulator's on-screen face-button names.
public enum GameButton: String, CaseIterable, Identifiable, Sendable, Codable {
    case primary
    case secondary
    case tertiary
    case quaternary
    case leftShoulder
    case rightShoulder

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .primary: "A button"
        case .secondary: "B button"
        case .tertiary: "Y button"
        case .quaternary: "X button"
        case .leftShoulder: "Left shoulder (L)"
        case .rightShoulder: "Right shoulder (R)"
        }
    }

    /// The physical control this emulator button uses out of the box.
    public var defaultBinding: ControllerBinding {
        switch self {
        case .primary: .buttonA
        case .secondary: .buttonB
        case .tertiary: .buttonY
        case .quaternary: .buttonX
        case .leftShoulder: .leftShoulder
        case .rightShoulder: .rightShoulder
        }
    }
}

/// A pure mapping from emulator buttons to physical controls. Missing entries
/// fall back to each button's default so the map is always complete.
public struct ControllerButtonMap: Equatable, Sendable, Codable {
    private var bindings: [GameButton: ControllerBinding]

    public init(bindings: [GameButton: ControllerBinding] = [:]) {
        self.bindings = bindings
    }

    public static let `default` = ControllerButtonMap()

    /// Encoded as `{"primary": "buttonA", …}`: Swift would otherwise write
    /// an enum-keyed dictionary as a flat array, which is unreadable in the
    /// stored JSON and brittle across key changes. Unknown keys and values
    /// are skipped so an older build's map still loads.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode([String: String].self)
        var bindings = [GameButton: ControllerBinding]()
        for (key, value) in raw {
            if let button = GameButton(rawValue: key), let binding = ControllerBinding(rawValue: value) {
                bindings[button] = binding
            }
        }
        self.bindings = bindings
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Dictionary(uniqueKeysWithValues: bindings.map { ($0.key.rawValue, $0.value.rawValue) }))
    }

    /// Whether every button is on its out-of-the-box control.
    public var isDefault: Bool {
        GameButton.allCases.allSatisfy { binding(for: $0) == $0.defaultBinding }
    }

    /// Two maps are equal when every button resolves to the same control,
    /// whether or not the defaults were written out explicitly.
    public static func == (lhs: ControllerButtonMap, rhs: ControllerButtonMap) -> Bool {
        GameButton.allCases.allSatisfy { lhs.binding(for: $0) == rhs.binding(for: $0) }
    }

    public func binding(for button: GameButton) -> ControllerBinding {
        bindings[button] ?? button.defaultBinding
    }

    public mutating func setBinding(_ binding: ControllerBinding, for button: GameButton) {
        bindings[button] = binding
    }

    /// Fills the emulator face/shoulder inputs from a physical-press predicate.
    func apply(to input: inout GameInput, isPressed: (ControllerBinding) -> Bool) {
        input.primary = isPressed(binding(for: .primary))
        input.secondary = isPressed(binding(for: .secondary))
        input.tertiary = isPressed(binding(for: .tertiary))
        input.quaternary = isPressed(binding(for: .quaternary))
        input.leftShoulder = isPressed(binding(for: .leftShoulder))
        input.rightShoulder = isPressed(binding(for: .rightShoulder))
    }
}

public enum ControllerShortcutAction: String, CaseIterable, Identifiable, Sendable {
    /// Opens the in-game menu (the same overlay the remote's Menu button
    /// pauses into). Listed first so that, when a player has bound two
    /// actions to the same chord, the menu — which offers the others — is
    /// the one that fires (`ControllerShortcutDetector`).
    case openOverlay
    case exitGame
    case saveState
    case loadState

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .openOverlay: "Open game menu"
        case .exitGame: "Exit game"
        case .saveState: "Create save point"
        case .loadState: "Load save point"
        }
    }
}

public struct ControllerShortcut: Equatable, Sendable {
    public var first: ControllerBinding
    public var second: ControllerBinding

    public init(first: ControllerBinding, second: ControllerBinding) {
        self.first = first
        self.second = second
    }

    public var label: String { "\(first.label) + \(second.label)" }
    public var isValid: Bool { first != second }

    /// The same two buttons, in either order.
    public func isSameChord(as other: ControllerShortcut) -> Bool {
        (first == other.first && second == other.second) || (first == other.second && second == other.first)
    }

    func isPressed(in pressedBindings: Set<ControllerBinding>) -> Bool {
        isValid && pressedBindings.contains(first) && pressedBindings.contains(second)
    }
}

/// Turns held two-button chords into one command per press. A shortcut must be
/// released before it can fire again. Two actions bound to the same chord
/// fire only the first in `ControllerShortcutAction.allCases` order, so a
/// player who maps the game menu over Exit gets the menu, not both.
struct ControllerShortcutDetector {
    private var activeActions = Set<ControllerShortcutAction>()

    mutating func update(
        pressedBindings: Set<ControllerBinding>,
        shortcuts: [ControllerShortcutAction: ControllerShortcut]
    ) -> [ControllerShortcutAction] {
        let nowActive = Set(ControllerShortcutAction.allCases.filter {
            shortcuts[$0]?.isPressed(in: pressedBindings) == true
        })
        var triggered: [ControllerShortcutAction] = []
        var chordsTaken: [ControllerShortcut] = []
        for action in ControllerShortcutAction.allCases where nowActive.contains(action) && !activeActions.contains(action) {
            guard let chord = shortcuts[action], !chordsTaken.contains(where: { $0.isSameChord(as: chord) }) else { continue }
            chordsTaken.append(chord)
            triggered.append(action)
        }
        activeActions = nowActive
        return triggered
    }
}

public enum ControllerMappingTarget: String, Sendable {
    case start
    case select

    public var label: String { rawValue.capitalized }
}

/// Preserves a digital press that begins and ends between emulation frames.
/// Held controls still report their live state on every frame.
struct FramePressLatch {
    private var isPressed = false
    private var pendingPress = false

    mutating func update(isPressed newValue: Bool) {
        if newValue, !isPressed {
            pendingPress = true
        }
        isPressed = newValue
    }

    mutating func consume() -> Bool {
        let value = isPressed || pendingPress
        pendingPress = false
        return value
    }

    mutating func discardPendingPress() {
        pendingPress = false
    }
}

/// Maps up to four connected extended game controllers to libretro player ports.
/// Connection order determines player order; remaining players move up when a
/// controller disconnects. The provider is shared by iOS, tvOS, and macOS.
@MainActor
public final class ControllerInputProvider: ObservableObject {
    @Published public private(set) var input = GameInput()
    @Published public private(set) var inputs = [GameInput]()
    @Published public private(set) var controllerName: String?
    @Published public private(set) var controllerNames = [String]()
    /// The effective Start, Select, and button map of the active profile —
    /// what the pad is actually read through, with the face layout and the
    /// shoulder/trigger swap already applied.
    @Published public private(set) var startBinding: ControllerBinding
    @Published public private(set) var selectBinding: ControllerBinding
    @Published public private(set) var buttonMap: ControllerButtonMap
    /// The profile in force, as stored (before the layout transforms).
    @Published public private(set) var profile: ControllerProfile
    /// Which scope `profile` came from: `.default` outside gameplay, the
    /// resolved scope while a game runs.
    @Published public private(set) var activeScope: ControllerProfileScope = .default
    @Published public private(set) var shortcuts: [ControllerShortcutAction: ControllerShortcut]
    @Published public private(set) var lastDetectedBinding: ControllerBinding?
    @Published public private(set) var captureTarget: ControllerMappingTarget?
    @Published public private(set) var rawEventCount = 0
    @Published public private(set) var lastRawElementName: String?

    private final class PlayerControllerState {
        let controller: GCController
        var input = GameInput()
        var startPressLatch = FramePressLatch()
        var selectPressLatch = FramePressLatch()
        var previouslyPressedBinding: ControllerBinding?

        init(controller: GCController) {
            self.controller = controller
        }
    }

    private var players = [PlayerControllerState]()
    private nonisolated(unsafe) var didConnectObserver: NSObjectProtocol?
    private nonisolated(unsafe) var didDisconnectObserver: NSObjectProtocol?
    private var shortcutDetector = ControllerShortcutDetector()
    private var pendingShortcutActions: [ControllerShortcutAction] = []
    private var activeShortcutBindings = Set<ControllerBinding>()
    private var storeObserver: AnyCancellable?

    /// Where profiles live. The provider reads the default profile from it
    /// at start, writes the active scope's profile back through it when a
    /// binding is edited here, and resolves gameplay scopes from it.
    public let profileStore: ControllerProfileStore

    /// Select + Start (the pad's Options and Menu buttons) opened nothing
    /// before build 52 and exited the game from build 52; it now opens the
    /// game menu, which offers Exit among everything else, and the direct
    /// exit chord moves to the stick clicks. A chord a player set in
    /// Controller Settings is kept over either default.
    static let defaultShortcuts: [ControllerShortcutAction: ControllerShortcut] = [
        .openOverlay: ControllerShortcut(first: .options, second: .menu),
        .exitGame: ControllerShortcut(first: .leftThumbstickButton, second: .rightThumbstickButton),
        .saveState: ControllerShortcut(first: .leftShoulder, second: .rightShoulder),
        .loadState: ControllerShortcut(first: .leftTrigger, second: .rightTrigger)
    ]

    public init(profileStore: ControllerProfileStore? = nil) {
        let store = profileStore ?? ControllerProfileStore()
        self.profileStore = store
        let initial = store.profile(for: .default)
        profile = initial
        startBinding = initial.effectiveStartBinding
        selectBinding = initial.effectiveSelectBinding
        buttonMap = initial.effectiveButtonMap
        shortcuts = Dictionary(uniqueKeysWithValues: ControllerShortcutAction.allCases.map { action in
            let fallback = Self.defaultShortcuts[action]!
            return (action, Self.shortcut(for: action, default: fallback))
        })
        // Screens observe the provider; an override added or removed in the
        // store must redraw their counts and badges too.
        storeObserver = store.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        didConnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            MainActor.assumeIsolated { self?.adopt(controller) }
        }
        didDisconnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            MainActor.assumeIsolated { self?.remove(controller) }
        }
        GCController.controllers().forEach(adopt)
    }

    deinit {
        if let didConnectObserver { NotificationCenter.default.removeObserver(didConnectObserver) }
        if let didDisconnectObserver { NotificationCenter.default.removeObserver(didDisconnectObserver) }
    }

    /// Poll once per emulation frame so held buttons and analog directions stay active.
    public func poll() {
        for (index, player) in players.enumerated() {
            if let gamepad = player.controller.extendedGamepad {
                read(gamepad, into: player, handlesShortcuts: index == 0)
            }
        }
        publishPlayerState()
    }

    /// Drops menu-screen edges while retaining the current held state before
    /// the first gameplay frame.
    public func prepareForGameplay() {
        poll()
        for player in players {
            player.startPressLatch.discardPendingPress()
            player.selectPressLatch.discardPendingPress()
        }
        pendingShortcutActions.removeAll(keepingCapacity: true)
    }

    /// Returns live controller state with short Start/Select taps stretched to
    /// one emulation frame so they cannot fall between the 60 Hz timer ticks.
    public func inputForNextFrame() -> GameInput {
        inputsForNextFrame().first ?? GameInput()
    }

    /// Returns one input snapshot per connected controller, ordered by player.
    /// Libretro supports four conventional joypad ports, so additional
    /// controllers remain connected to the system but are not assigned here.
    public func inputsForNextFrame() -> [GameInput] {
        poll()
        let perController = players.enumerated().map { index, player in
            var frameInput = player.input
            frameInput.start = player.startPressLatch.consume()
            frameInput.select = player.selectPressLatch.consume()
            if index == 0 { suppressShortcutBindings(in: &frameInput) }
            return profile.applyingDeadzone(to: frameInput)
        }
        return profile.portInputs(from: perController)
    }

    // MARK: Profiles

    /// Makes `profile` the one the pad is read through. The single provider
    /// instance is what every screen observes (CLAUDE.md), so profiles are
    /// swapped on it rather than by creating another provider.
    public func apply(_ newProfile: ControllerProfile, scope: ControllerProfileScope = .default) {
        profile = newProfile
        activeScope = scope
        startBinding = newProfile.effectiveStartBinding
        selectBinding = newProfile.effectiveSelectBinding
        buttonMap = newProfile.effectiveButtonMap
        players.forEach {
            $0.startPressLatch = FramePressLatch()
            $0.selectPressLatch = FramePressLatch()
        }
        poll()
    }

    /// Resolves and applies the profile for a launch: the game's override,
    /// else its platform's, else the default. Returns what was applied so
    /// the session can take its stick mode.
    @discardableResult
    public func activate(platformSlug: String?, romID: Int?) -> ControllerProfile {
        let resolution = profileStore.profiles.resolution(platformSlug: platformSlug, romID: romID)
        apply(resolution.profile, scope: resolution.scope)
        return resolution.profile
    }

    /// Back to the default profile when gameplay ends, so Settings edits
    /// what every game starts from.
    public func activateDefaultProfile() {
        apply(profileStore.profile(for: .default), scope: .default)
    }

    /// Re-reads the active scope from the store, for when a screen edited
    /// that scope's profile directly.
    public func reloadActiveProfile() {
        apply(profileStore.profile(for: activeScope), scope: activeScope)
    }

    private func persistActiveProfile() {
        profileStore.set(profile, for: activeScope)
    }

    /// Returns gameplay commands once, in the order their chords were detected.
    public func consumePendingShortcutActions() -> [ControllerShortcutAction] {
        let actions = pendingShortcutActions
        pendingShortcutActions.removeAll(keepingCapacity: true)
        return actions
    }

    /// The setters below edit the active profile's *stored* bindings and
    /// persist them at the active scope. Outside gameplay that scope is the
    /// default profile, so the Settings screen keeps editing what it always
    /// did.
    public func setStartBinding(_ binding: ControllerBinding) {
        var edited = profile
        edited.startBinding = binding
        apply(edited, scope: activeScope)
        persistActiveProfile()
    }

    public func setSelectBinding(_ binding: ControllerBinding) {
        var edited = profile
        edited.selectBinding = binding
        apply(edited, scope: activeScope)
        persistActiveProfile()
    }

    public func setButtonBinding(_ binding: ControllerBinding, for button: GameButton) {
        var edited = profile
        edited.buttonMap.setBinding(binding, for: button)
        apply(edited, scope: activeScope)
        persistActiveProfile()
    }

    public func resetButtonMap() {
        var edited = profile
        edited.buttonMap = .default
        apply(edited, scope: activeScope)
        persistActiveProfile()
    }

    public func setShortcut(_ shortcut: ControllerShortcut, for action: ControllerShortcutAction) {
        guard shortcut.isValid else { return }
        shortcuts[action] = shortcut
        UserDefaults.standard.set(shortcut.first.rawValue, forKey: Self.shortcutKey(for: action, part: "first"))
        UserDefaults.standard.set(shortcut.second.rawValue, forKey: Self.shortcutKey(for: action, part: "second"))
        poll()
    }

    public func beginCapture(for target: ControllerMappingTarget) {
        captureTarget = target
        players.forEach { $0.previouslyPressedBinding = nil }
    }

    public func cancelCapture() {
        captureTarget = nil
    }

    /// tvOS treats some controller controls as Back. Keep those events inside a
    /// running game so only the Apple TV remote performs navigation.
    public func isSystemBackControlPressed() -> Bool {
        players.contains { player in
            guard let gamepad = player.controller.extendedGamepad else { return false }
            return gamepad.buttonB.isPressed
                || gamepad.buttonMenu.isPressed
                || (gamepad.buttonOptions?.isPressed ?? false)
        }
    }

    private func adopt(_ controller: GCController) {
        guard players.count < 4,
              !players.contains(where: { $0.controller === controller }),
              let gamepad = controller.extendedGamepad else { return }
        let player = PlayerControllerState(controller: controller)
        players.append(player)
        installRawEventHandler(on: gamepad, controller: controller)
        read(gamepad, into: player, handlesShortcuts: players.count == 1)
        publishPlayerState()
    }

    private func remove(_ controller: GCController) {
        guard let index = players.firstIndex(where: { $0.controller === controller }) else { return }
        players.remove(at: index)
        controller.extendedGamepad?.valueChangedHandler = nil
        shortcutDetector = ControllerShortcutDetector()
        pendingShortcutActions = []
        activeShortcutBindings = []
        lastDetectedBinding = nil
        lastRawElementName = nil
        captureTarget = nil
        players.forEach { $0.previouslyPressedBinding = nil }
        GCController.controllers().forEach(adopt)
        poll()
    }

    private func read(_ gamepad: GCExtendedGamepad, into player: PlayerControllerState, handlesShortcuts: Bool) {
        let dpad = gamepad.dpad
        let stick = gamepad.leftThumbstick

        // The D-pad and the sticks are reported separately. Whether the left
        // stick also counts as the D-pad is the running core's decision
        // (`LibretroInputProfile`): digital consoles want it, the Nintendo 64
        // must not get it. Synthesising here for every core sent GoldenEye
        // stick-up and D-pad-up together in build 50.
        player.input.up = dpad.up.isPressed
        player.input.down = dpad.down.isPressed
        player.input.left = dpad.left.isPressed
        player.input.right = dpad.right.isPressed

        // The framework already applies each controller's dead zone.
        player.input.leftStickX = stick.xAxis.value
        player.input.leftStickY = stick.yAxis.value
        player.input.rightStickX = gamepad.rightThumbstick.xAxis.value
        player.input.rightStickY = gamepad.rightThumbstick.yAxis.value
        player.input.leftTrigger = gamepad.leftTrigger.isPressed
        player.input.rightTrigger = gamepad.rightTrigger.isPressed

        // Route each emulator button through the player's mapping. Defaults
        // keep the physical A, B, X, and Y controls matching the emulator's
        // on-screen labels until a player remaps them in Settings.
        buttonMap.apply(to: &player.input) { isPressed($0, on: gamepad) }
        let startPressed = isPressed(startBinding, on: gamepad)
        let selectPressed = isPressed(selectBinding, on: gamepad)
        player.startPressLatch.update(isPressed: startPressed)
        player.selectPressLatch.update(isPressed: selectPressed)
        player.input.start = startPressed
        player.input.select = selectPressed

        let pressedBindings = Set(ControllerBinding.allCases.filter { isPressed($0, on: gamepad) })
        if handlesShortcuts {
            let triggeredActions = shortcutDetector.update(pressedBindings: pressedBindings, shortcuts: shortcuts)
            pendingShortcutActions.append(contentsOf: triggeredActions)
            activeShortcutBindings = Set(shortcuts.values.flatMap { shortcut in
                shortcut.isPressed(in: pressedBindings) ? [shortcut.first, shortcut.second] : []
            })
        }

        let pressedBinding = ControllerBinding.allCases.first { pressedBindings.contains($0) }
        if let pressedBinding, pressedBinding != player.previouslyPressedBinding {
            lastDetectedBinding = pressedBinding
            applyCapture(pressedBinding)
        }
        player.previouslyPressedBinding = pressedBinding
    }

    private static func binding(for key: String, default defaultValue: ControllerBinding) -> ControllerBinding {
        guard let rawValue = UserDefaults.standard.string(forKey: key), let binding = ControllerBinding(rawValue: rawValue) else {
            return defaultValue
        }
        return binding
    }

    private static func shortcut(for action: ControllerShortcutAction, default defaultValue: ControllerShortcut) -> ControllerShortcut {
        let first = binding(for: shortcutKey(for: action, part: "first"), default: defaultValue.first)
        let second = binding(for: shortcutKey(for: action, part: "second"), default: defaultValue.second)
        let shortcut = ControllerShortcut(first: first, second: second)
        return shortcut.isValid ? shortcut : defaultValue
    }

    private static func shortcutKey(for action: ControllerShortcutAction, part: String) -> String {
        "games.channel3.atv.controller.shortcut.\(action.rawValue).\(part)"
    }

    private func suppressShortcutBindings(in frameInput: inout GameInput) {
        for button in GameButton.allCases where activeShortcutBindings.contains(buttonMap.binding(for: button)) {
            switch button {
            case .primary: frameInput.primary = false
            case .secondary: frameInput.secondary = false
            case .tertiary: frameInput.tertiary = false
            case .quaternary: frameInput.quaternary = false
            case .leftShoulder: frameInput.leftShoulder = false
            case .rightShoulder: frameInput.rightShoulder = false
            }
        }
        for binding in activeShortcutBindings {
            if binding == startBinding { frameInput.start = false }
            if binding == selectBinding { frameInput.select = false }
        }
    }

    private func isPressed(_ binding: ControllerBinding, on gamepad: GCExtendedGamepad) -> Bool {
        switch binding {
        case .menu: gamepad.buttonMenu.isPressed
        case .options: gamepad.buttonOptions?.isPressed ?? false
        case .home: gamepad.buttonHome?.isPressed ?? false
        case .buttonA: gamepad.buttonA.isPressed
        case .buttonB: gamepad.buttonB.isPressed
        case .buttonX: gamepad.buttonX.isPressed
        case .buttonY: gamepad.buttonY.isPressed
        case .leftShoulder: gamepad.leftShoulder.isPressed
        case .rightShoulder: gamepad.rightShoulder.isPressed
        case .leftTrigger: gamepad.leftTrigger.isPressed
        case .rightTrigger: gamepad.rightTrigger.isPressed
        case .leftThumbstickButton: gamepad.leftThumbstickButton?.isPressed ?? false
        case .rightThumbstickButton: gamepad.rightThumbstickButton?.isPressed ?? false
        }
    }

    private func installRawEventHandler(on gamepad: GCExtendedGamepad, controller: GCController) {
        gamepad.valueChangedHandler = { [weak self] gamepad, element in
            let name = element.unmappedLocalizedName ?? element.localizedName ?? String(describing: element)
            let binding = Self.binding(for: element, on: gamepad)
            // Capture this inside the Game Controller callback. By the time
            // the main-actor work runs, a short Menu/Options pulse may already
            // have returned to false on the live profile.
            let isPressed = (element as? GCControllerButtonInput)?.isPressed
            DispatchQueue.main.async {
                guard let self,
                      let index = self.players.firstIndex(where: { $0.controller === controller }) else { return }
                let player = self.players[index]
                self.recordRawEvent(name: name, binding: binding, isPressed: isPressed, player: player)
                self.read(gamepad, into: player, handlesShortcuts: index == 0)
                self.publishPlayerState()
            }
        }
    }

    private static func binding(for element: GCControllerElement, on gamepad: GCExtendedGamepad) -> ControllerBinding? {
        if element === gamepad.buttonMenu { return .menu }
        if element === gamepad.buttonOptions { return .options }
        if element === gamepad.buttonHome { return .home }
        if element === gamepad.buttonA { return .buttonA }
        if element === gamepad.buttonB { return .buttonB }
        if element === gamepad.buttonX { return .buttonX }
        if element === gamepad.buttonY { return .buttonY }
        if element === gamepad.leftShoulder { return .leftShoulder }
        if element === gamepad.rightShoulder { return .rightShoulder }
        if element === gamepad.leftTrigger { return .leftTrigger }
        if element === gamepad.rightTrigger { return .rightTrigger }
        if element === gamepad.leftThumbstickButton { return .leftThumbstickButton }
        if element === gamepad.rightThumbstickButton { return .rightThumbstickButton }
        return nil
    }

    private func recordRawEvent(
        name: String,
        binding: ControllerBinding?,
        isPressed: Bool?,
        player: PlayerControllerState
    ) {
        rawEventCount &+= 1
        lastRawElementName = name
        if let binding, let isPressed {
            if binding == startBinding {
                player.startPressLatch.update(isPressed: isPressed)
            }
            if binding == selectBinding {
                player.selectPressLatch.update(isPressed: isPressed)
            }
        }
        if let binding, isPressed == true {
            lastDetectedBinding = binding
            applyCapture(binding)
        }
    }

    private func publishPlayerState() {
        inputs = players.map(\.input)
        input = inputs.first ?? GameInput()
        controllerNames = players.map { $0.controller.vendorName ?? "Game Controller" }
        controllerName = controllerNames.first
    }

    private func applyCapture(_ binding: ControllerBinding) {
        let target = captureTarget
        captureTarget = nil
        switch target {
        case .start:
            setStartBinding(binding)
        case .select:
            setSelectBinding(binding)
        case nil:
            break
        }
    }
}
