import EmulatorKit
import SwiftUI

struct Snes9xGameView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var controllerRouting: ControllerRoutingCoordinator
    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @State private var session: LibretroSession?
    @State private var displayedFrame: CGImage?
    @State private var errorMessage: String?
    @FocusState private var gameIsFocused: Bool
    private let clock = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black

            if let displayedFrame {
                Image(decorative: displayedFrame, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ContentUnavailableView("Could not start Snes9x", systemImage: "exclamationmark.triangle", description: Text(errorMessage))
                    .padding(80)
            } else {
                ProgressView("Loading local Super Nintendo ROM…")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-surface")
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .focusable()
        .focusEffectDisabled()
        .focused($gameIsFocused)
        .onAppear {
            load()
            gameIsFocused = true
            controllerRouting.beginGameplay()
        }
        .onDisappear { controllerRouting.endGameplay() }
        .onReceive(clock) { _ in
            controllerInput.poll()
            refreshDisplay(controllerInput.input)
        }
        .onMoveCommand(perform: handleMove)
        .onPlayPauseCommand { step(start: true) }
        .onTapGesture { step(primary: true) }
        .onChange(of: controllerRouting.remoteBackCount) { _, _ in dismiss() }
        .onExitCommand { dismiss() }
    }

    private func load() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let romCandidates = ["TestROM.sfc", "TestROM.smc"].map { documents.appending(path: $0) }
        guard let romURL = romCandidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else {
            errorMessage = "Put your local .sfc or .smc file at Documents/TestROM.sfc. The helper script installs it into the Apple TV Simulator without bundling it."
            return
        }
        let supportDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        do {
            session = try LibretroSession(core: .snes9x, romURL: romURL, systemDirectoryURL: supportDirectory)
            refreshDisplay()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func step(up: Bool = false, down: Bool = false, left: Bool = false, right: Bool = false, primary: Bool = false, secondary: Bool = false, tertiary: Bool = false, quaternary: Bool = false, leftShoulder: Bool = false, rightShoulder: Bool = false, start: Bool = false, select: Bool = false) {
        var input = GameInput()
        input.up = up
        input.down = down
        input.left = left
        input.right = right
        input.primary = primary
        input.secondary = secondary
        input.tertiary = tertiary
        input.quaternary = quaternary
        input.leftShoulder = leftShoulder
        input.rightShoulder = rightShoulder
        input.start = start
        input.select = select
        refreshDisplay(input)
    }

    private func handleMove(_ direction: MoveCommandDirection) {
        switch direction {
        case .up: step(up: true)
        case .down: step(down: true)
        case .left: step(left: true)
        case .right: step(right: true)
        @unknown default: break
        }
    }

    private func refreshDisplay(_ input: GameInput = GameInput()) {
        session?.step(input)
        displayedFrame = session?.frame
    }
}
