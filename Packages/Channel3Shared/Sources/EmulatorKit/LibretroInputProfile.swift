import Foundation

/// How a core expects the RetroPad to be filled from the player's controller.
///
/// `ControllerInputProvider` reports the controller as it is: the D-pad in
/// `up`/`down`/`left`/`right`, the sticks as axes, and the face and shoulder
/// buttons through the player's `ControllerButtonMap`. Which libretro ids a
/// core then reads for which console button is a property of the core, so the
/// session translates every frame through the core's profile before it reaches
/// `retro_run`. Keeping the translation here, as a pure function, means it can
/// be proven without a gamepad and without the real core.
public enum LibretroInputProfile: String, Sendable, Equatable, CaseIterable {
    /// Digital consoles: the joypad ids are the console's own buttons, and the
    /// left stick doubles as the D-pad so a player can steer with either.
    case retroPad

    /// Mupen64Plus-Next with `mupen64plus-alt-map=True` ("Independent
    /// C-button Controls"), which gives every Nintendo 64 button its own
    /// libretro id (`emulate_game_controller_via_libretro.c`,
    /// `inputGetKeys_default`, pinned commit `6752836`):
    ///
    /// | N64 button | libretro id | Channel 3 default |
    /// |---|---|---|
    /// | A | B (0) | `primary` — physical A |
    /// | B | Y (1) | `secondary` — physical B |
    /// | C-up | X (9) | `tertiary` — physical Y (top of the diamond) |
    /// | C-left | L (10) | `quaternary` — physical X (left of the diamond) |
    /// | C-down | A (8) | right stick only |
    /// | C-right | R (11) | right stick only |
    /// | Z | L2 (12) | left trigger |
    /// | L | Select (2) | `leftShoulder` — physical left shoulder |
    /// | R | R2 (13) | `rightShoulder` — physical right shoulder |
    /// | Start | Start (3) | Start binding |
    /// | D-pad | Up/Down/Left/Right (4–7) | D-pad only, never the stick |
    /// | Control stick | analog left | left stick |
    /// | C-buttons | analog right | right stick |
    ///
    /// The stick must not also press the D-pad: the core hands D-pad ids to
    /// the game as real D-pad input, and in build 50 pushing forward in
    /// GoldenEye 007 sent stick-up *and* D-pad-up, which the game read as
    /// "look down". The Nintendo 64 has no Select, so the Select binding is
    /// unused here; the right trigger is unused too.
    case nintendo64

    /// Left-stick travel that counts as a D-pad press for digital consoles.
    /// The controller framework has already applied the pad's own dead zone.
    static let dpadSynthesisThreshold: Float = 0.35

    /// Whether the left stick also presses the D-pad under this profile when
    /// the player leaves the choice to the core.
    var synthesisesDPadFromStick: Bool {
        switch self {
        case .retroPad: true
        case .nintendo64: false
        }
    }

    /// Returns the snapshot the core should see for this profile, expressed
    /// in RetroPad ids (`GameInput.primary` is libretro A, and so on).
    /// `stickMode` is the player's profile setting; `.automatic` keeps the
    /// core's own choice, the others override it in either direction.
    public func retroPadInput(for input: GameInput, stickMode: ControllerStickMode = .automatic) -> GameInput {
        let prepared = Self.applyingStickMode(stickMode, to: input, coreSynthesises: synthesisesDPadFromStick)
        switch self {
        case .retroPad:
            return prepared

        case .nintendo64:
            let input = prepared
            var output = GameInput()
            output.up = input.up
            output.down = input.down
            output.left = input.left
            output.right = input.right
            output.secondary = input.primary          // libretro B  → N64 A
            output.tertiary = input.secondary         // libretro Y  → N64 B
            output.quaternary = input.tertiary        // libretro X  → C-up
            output.leftShoulder = input.quaternary    // libretro L  → C-left
            output.primary = false                    // libretro A  → C-down (right stick)
            output.rightShoulder = false              // libretro R  → C-right (right stick)
            output.leftTrigger = input.leftTrigger    // libretro L2 → Z
            output.rightTrigger = input.rightShoulder // libretro R2 → N64 R
            output.select = input.leftShoulder        // Select      → N64 L
            output.start = input.start
            output.leftStickX = input.leftStickX
            output.leftStickY = input.leftStickY
            output.rightStickX = input.rightStickX
            output.rightStickY = input.rightStickY
            return output
        }
    }

    /// The stick/D-pad relation as a pure step before the per-core table:
    /// stick travel beyond the threshold presses the D-pad when either the
    /// core wants it (`.automatic`) or the player forces it; `.dPadOnly`
    /// never does; `.dPadAlsoStick` additionally drives a centred left stick
    /// to full deflection from the D-pad (and still synthesises when the
    /// core wants it, which is harmless: the D-pad is already pressed).
    static func applyingStickMode(
        _ mode: ControllerStickMode,
        to input: GameInput,
        coreSynthesises: Bool
    ) -> GameInput {
        var output = input
        let threshold = dpadSynthesisThreshold
        let synthesise: Bool = switch mode {
        case .automatic, .dPadAlsoStick: coreSynthesises
        case .stickAlsoDPad: true
        case .dPadOnly: false
        }
        if synthesise {
            output.up = input.up || input.leftStickY > threshold
            output.down = input.down || input.leftStickY < -threshold
            output.left = input.left || input.leftStickX < -threshold
            output.right = input.right || input.leftStickX > threshold
        }
        if mode == .dPadAlsoStick, input.leftStickX == 0, input.leftStickY == 0 {
            output.leftStickX = input.right ? 1 : (input.left ? -1 : 0)
            output.leftStickY = input.up ? 1 : (input.down ? -1 : 0)
        }
        return output
    }
}
