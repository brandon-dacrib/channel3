import Combine
import Foundation
@preconcurrency import GameController

public enum ControllerBinding: String, CaseIterable, Identifiable, Sendable {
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

/// Maps the first connected extended game controller to the common emulator input.
/// The provider is platform-neutral across the app's iOS, tvOS, and macOS targets.
@MainActor
public final class ControllerInputProvider: ObservableObject {
    @Published public private(set) var input = GameInput()
    @Published public private(set) var controllerName: String?
    @Published public private(set) var startBinding: ControllerBinding
    @Published public private(set) var selectBinding: ControllerBinding
    @Published public private(set) var lastDetectedBinding: ControllerBinding?
    @Published public private(set) var captureTarget: ControllerMappingTarget?
    @Published public private(set) var rawEventCount = 0
    @Published public private(set) var lastRawElementName: String?

    private nonisolated(unsafe) var controller: GCController?
    private nonisolated(unsafe) var didConnectObserver: NSObjectProtocol?
    private nonisolated(unsafe) var didDisconnectObserver: NSObjectProtocol?
    private var previouslyPressedBinding: ControllerBinding?
    private var startPressLatch = FramePressLatch()
    private var selectPressLatch = FramePressLatch()

    private static let startBindingKey = "games.romm.romm5.controller.startBinding"
    private static let selectBindingKey = "games.romm.romm5.controller.selectBinding"

    public init() {
        startBinding = Self.binding(for: Self.startBindingKey, default: .menu)
        selectBinding = Self.binding(for: Self.selectBindingKey, default: .options)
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
        if let controller = GCController.controllers().first(where: { $0.extendedGamepad != nil }) {
            adopt(controller)
        }
    }

    deinit {
        if let didConnectObserver { NotificationCenter.default.removeObserver(didConnectObserver) }
        if let didDisconnectObserver { NotificationCenter.default.removeObserver(didDisconnectObserver) }
    }

    /// Poll once per emulation frame so held buttons and analog directions stay active.
    public func poll() {
        if let gamepad = controller?.extendedGamepad { read(gamepad) }
    }

    /// Drops menu-screen edges while retaining the current held state before
    /// the first gameplay frame.
    public func prepareForGameplay() {
        poll()
        startPressLatch.discardPendingPress()
        selectPressLatch.discardPendingPress()
    }

    /// Returns live controller state with short Start/Select taps stretched to
    /// one emulation frame so they cannot fall between the 60 Hz timer ticks.
    public func inputForNextFrame() -> GameInput {
        poll()
        var frameInput = input
        frameInput.start = startPressLatch.consume()
        frameInput.select = selectPressLatch.consume()
        return frameInput
    }

    public func setStartBinding(_ binding: ControllerBinding) {
        startBinding = binding
        UserDefaults.standard.set(binding.rawValue, forKey: Self.startBindingKey)
        startPressLatch = FramePressLatch()
        poll()
    }

    public func setSelectBinding(_ binding: ControllerBinding) {
        selectBinding = binding
        UserDefaults.standard.set(binding.rawValue, forKey: Self.selectBindingKey)
        selectPressLatch = FramePressLatch()
        poll()
    }

    public func beginCapture(for target: ControllerMappingTarget) {
        captureTarget = target
        previouslyPressedBinding = nil
    }

    public func cancelCapture() {
        captureTarget = nil
    }

    /// tvOS treats some controller controls as Back. Keep those events inside a
    /// running game so only the Apple TV remote performs navigation.
    public func isSystemBackControlPressed() -> Bool {
        guard let gamepad = controller?.extendedGamepad else { return false }
        return gamepad.buttonB.isPressed
            || gamepad.buttonMenu.isPressed
            || (gamepad.buttonOptions?.isPressed ?? false)
    }

    private func adopt(_ controller: GCController) {
        guard self.controller == nil, let gamepad = controller.extendedGamepad else { return }
        self.controller = controller
        controllerName = controller.vendorName ?? "Game Controller"
        installRawEventHandler(on: gamepad)
        read(gamepad)
    }

    private func remove(_ controller: GCController) {
        guard controller == self.controller else { return }
        self.controller = nil
        controller.extendedGamepad?.valueChangedHandler = nil
        controllerName = nil
        input = GameInput()
        startPressLatch = FramePressLatch()
        selectPressLatch = FramePressLatch()
        lastDetectedBinding = nil
        lastRawElementName = nil
        captureTarget = nil
        previouslyPressedBinding = nil
        if let replacement = GCController.controllers().first(where: { $0 != controller && $0.extendedGamepad != nil }) {
            adopt(replacement)
        }
    }

    private func read(_ gamepad: GCExtendedGamepad) {
        let threshold: Float = 0.35
        let dpad = gamepad.dpad
        let stick = gamepad.leftThumbstick

        input.up = dpad.up.isPressed || stick.yAxis.value > threshold
        input.down = dpad.down.isPressed || stick.yAxis.value < -threshold
        input.left = dpad.left.isPressed || stick.xAxis.value < -threshold
        input.right = dpad.right.isPressed || stick.xAxis.value > threshold

        // Preserve the controller's labeled face buttons so the physical A,
        // B, X, and Y controls match the emulator's on-screen labels.
        input.primary = gamepad.buttonA.isPressed
        input.secondary = gamepad.buttonB.isPressed
        input.quaternary = gamepad.buttonX.isPressed
        input.tertiary = gamepad.buttonY.isPressed
        input.leftShoulder = gamepad.leftShoulder.isPressed || gamepad.leftTrigger.isPressed
        input.rightShoulder = gamepad.rightShoulder.isPressed || gamepad.rightTrigger.isPressed
        let startPressed = isPressed(startBinding, on: gamepad)
        let selectPressed = isPressed(selectBinding, on: gamepad)
        startPressLatch.update(isPressed: startPressed)
        selectPressLatch.update(isPressed: selectPressed)
        input.start = startPressed
        input.select = selectPressed

        let pressedBinding = ControllerBinding.allCases.first { isPressed($0, on: gamepad) }
        if let pressedBinding, pressedBinding != previouslyPressedBinding {
            lastDetectedBinding = pressedBinding
            applyCapture(pressedBinding)
        }
        previouslyPressedBinding = pressedBinding
    }

    private static func binding(for key: String, default defaultValue: ControllerBinding) -> ControllerBinding {
        guard let rawValue = UserDefaults.standard.string(forKey: key), let binding = ControllerBinding(rawValue: rawValue) else {
            return defaultValue
        }
        return binding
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

    private func installRawEventHandler(on gamepad: GCExtendedGamepad) {
        gamepad.valueChangedHandler = { [weak self] gamepad, element in
            let name = element.unmappedLocalizedName ?? element.localizedName ?? String(describing: element)
            let binding = Self.binding(for: element, on: gamepad)
            // Capture this inside the Game Controller callback. By the time
            // the main-actor work runs, a short Menu/Options pulse may already
            // have returned to false on the live profile.
            let isPressed = (element as? GCControllerButtonInput)?.isPressed
            DispatchQueue.main.async {
                self?.recordRawEvent(name: name, binding: binding, isPressed: isPressed)
                self?.read(gamepad)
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

    private func recordRawEvent(name: String, binding: ControllerBinding?, isPressed: Bool?) {
        rawEventCount &+= 1
        lastRawElementName = name
        if let binding, let isPressed {
            if binding == startBinding {
                startPressLatch.update(isPressed: isPressed)
            }
            if binding == selectBinding {
                selectPressLatch.update(isPressed: isPressed)
            }
        }
        if let binding, isPressed == true {
            lastDetectedBinding = binding
            applyCapture(binding)
        }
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
