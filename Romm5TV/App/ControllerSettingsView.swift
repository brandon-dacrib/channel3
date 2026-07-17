import Combine
import EmulatorKit
import SwiftUI

struct ControllerSettingsView: View {
    private enum ShortcutPart { case first, second }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var controllerRouting: ControllerRoutingCoordinator
    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @State private var startBinding = ControllerBinding.menu
    @State private var selectBinding = ControllerBinding.options
    private let inputClock = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Label("Controller Mapping", systemImage: "gamecontroller.fill")
                    .font(.largeTitle.bold())

                Text(controllerInput.controllerName.map { "Connected: \($0)" } ?? "Connect your controller, then choose the controls it reports.")
                    .foregroundStyle(.secondary)

                HStack(spacing: 28) {
                    Text("Start")
                        .font(.title2.bold())
                        .frame(width: 150, alignment: .leading)
                    Picker("Start", selection: $startBinding) {
                        ForEach(ControllerBinding.allCases) { binding in
                            Text(binding.label).tag(binding)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 280, alignment: .leading)
                }

                Button(controllerInput.captureTarget == .start ? "Press a button for Start…" : "Detect Start Button") {
                    controllerInput.beginCapture(for: .start)
                    controllerRouting.beginGameplay()
                }
                .buttonStyle(.bordered)

                HStack(spacing: 28) {
                    Text("Select")
                        .font(.title2.bold())
                        .frame(width: 150, alignment: .leading)
                    Picker("Select", selection: $selectBinding) {
                        ForEach(ControllerBinding.allCases) { binding in
                            Text(binding.label).tag(binding)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 280, alignment: .leading)
                }

                Button(controllerInput.captureTarget == .select ? "Press a button for Select…" : "Detect Select Button") {
                    controllerInput.beginCapture(for: .select)
                    controllerRouting.beginGameplay()
                }
                .buttonStyle(.bordered)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Raw input inspector")
                        .font(.title3.bold())
                    Text(controllerInput.lastDetectedBinding.map { "Last physical input: \($0.label)" } ?? "Choose a Detect button first. During detection, direct controller input is enabled and tvOS reports the pressed element here.")
                        .foregroundStyle(.secondary)
                    Text("Raw callbacks: \(controllerInput.rawEventCount) • Last element: \(controllerInput.lastRawElementName ?? "none")")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let captureTarget = controllerInput.captureTarget {
                        Text("Listening for \(captureTarget.label). Press the physical button you want to use.")
                            .foregroundStyle(.yellow)
                    }
                }

                Text("The selections are saved on this Apple TV. Green controls in a game show what tvOS is currently receiving.")
                    .foregroundStyle(.secondary)

                Divider()

                Text("Gameplay shortcuts")
                    .font(.title3.bold())
                Text("Choose two different controls for each action. A shortcut fires once per press and its buttons are withheld from the running game while held.")
                    .foregroundStyle(.secondary)

                ForEach(ControllerShortcutAction.allCases) { action in
                    shortcutRow(action)
                }

                Divider()

                Text("Apple TV navigation")
                    .font(.title3.bold())
                Text("Use the configured Exit game shortcut, or the Apple TV remote's Back/Menu control, to return to the library.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 900, alignment: .leading)

                Button("Simulate Apple Remote Back") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Returns to the library to test the same navigation result as Apple Remote Back")
            }
            .padding(80)
        }
        .onAppear {
            startBinding = controllerInput.startBinding
            selectBinding = controllerInput.selectBinding
            controllerRouting.endGameplay()
        }
        .onDisappear { controllerRouting.endGameplay() }
        .onReceive(inputClock) { _ in controllerInput.poll() }
        .onChange(of: startBinding) { _, binding in
            controllerInput.setStartBinding(binding)
        }
        .onChange(of: selectBinding) { _, binding in
            controllerInput.setSelectBinding(binding)
        }
        .onChange(of: controllerInput.startBinding) { _, binding in
            startBinding = binding
        }
        .onChange(of: controllerInput.selectBinding) { _, binding in
            selectBinding = binding
        }
        .onChange(of: controllerInput.captureTarget) { _, target in
            if target == nil {
                controllerRouting.endGameplay()
            }
        }
        .onChange(of: controllerRouting.remoteBackCount) { _, _ in dismiss() }
        .onExitCommand {
            if !controllerInput.isSystemBackControlPressed() {
                dismiss()
            }
        }
    }

    private func shortcutRow(_ action: ControllerShortcutAction) -> some View {
        HStack(spacing: 20) {
            Text(action.label)
                .font(.title2.bold())
                .frame(width: 250, alignment: .leading)
            shortcutPicker(action, part: .first)
            Text("+").font(.title2.bold())
            shortcutPicker(action, part: .second)
        }
    }

    private func shortcutPicker(_ action: ControllerShortcutAction, part: ShortcutPart) -> some View {
        Picker(action.label, selection: shortcutBinding(action, part: part)) {
            ForEach(ControllerBinding.allCases) { binding in
                Text(binding.label).tag(binding)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: 260, alignment: .leading)
    }

    private func shortcutBinding(_ action: ControllerShortcutAction, part: ShortcutPart) -> Binding<ControllerBinding> {
        Binding(
            get: {
                let shortcut = controllerInput.shortcuts[action]!
                return part == .first ? shortcut.first : shortcut.second
            },
            set: { newBinding in
                guard var shortcut = controllerInput.shortcuts[action] else { return }
                switch part {
                case .first:
                    if newBinding == shortcut.second { shortcut.second = shortcut.first }
                    shortcut.first = newBinding
                case .second:
                    if newBinding == shortcut.first { shortcut.first = shortcut.second }
                    shortcut.second = newBinding
                }
                controllerInput.setShortcut(shortcut, for: action)
            }
        )
    }

}
