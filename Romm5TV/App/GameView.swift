import EmulatorKit
import SwiftUI

struct GameView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var controllerRouting: ControllerRoutingCoordinator
    @ObservedObject private var core = TestCoreSession.shared
    @FocusState private var gameIsFocused: Bool

    var body: some View {
        ZStack {
            Color.black

            Image(decorative: core.frame, scale: 1)
                .interpolation(.none)
                .resizable()
                .aspectRatio(160.0 / 144.0, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("gameplay-surface")
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .focusable()
        .focusEffectDisabled()
        .focused($gameIsFocused)
        .onAppear {
            core.reset()
            gameIsFocused = true
            controllerRouting.beginGameplay()
        }
        .onDisappear { controllerRouting.endGameplay() }
        .onMoveCommand(perform: handleMove)
        .onPlayPauseCommand { press(primary: true) }
        .onTapGesture { press(primary: true) }
        .onChange(of: controllerRouting.remoteBackCount) { _, _ in dismiss() }
        .onExitCommand { dismiss() }
    }

    private func handleMove(_ direction: MoveCommandDirection) {
        switch direction {
        case .up: move(up: true)
        case .down: move(down: true)
        case .left: move(left: true)
        case .right: move(right: true)
        @unknown default: break
        }
    }

    private func move(up: Bool = false, down: Bool = false, left: Bool = false, right: Bool = false) {
        var input = GameInput()
        input.up = up
        input.down = down
        input.left = left
        input.right = right
        core.step(input)
    }

    private func press(primary: Bool = false, secondary: Bool = false) {
        var input = GameInput()
        input.primary = primary
        input.secondary = secondary
        core.step(input)
    }
}
