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
        ZStack {
            pageBackground

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 42) {
                    header
                    gameControlsSection
                    rawInputSection
                    shortcutsSection
                    navigationSection
                }
                .frame(maxWidth: 1500, alignment: .leading)
                .padding(.horizontal, 80)
                .padding(.vertical, 64)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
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

    private var pageBackground: some View {
        ZStack {
            Color(red: 0.025, green: 0.022, blue: 0.045)
            RadialGradient(
                colors: [.purple.opacity(0.28), .clear],
                center: .topLeading,
                startRadius: 60,
                endRadius: 1_100
            )
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 26) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 45, weight: .semibold))
                .frame(width: 88, height: 88)
                .foregroundStyle(.purple)
                .background(.purple.opacity(0.2), in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Text("Controller Mapping")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                Text("Choose how your controller behaves in games.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 40)

            HStack(spacing: 13) {
                Image(systemName: controllerInput.controllerName == nil ? "gamecontroller" : "checkmark.circle.fill")
                    .foregroundStyle(controllerInput.controllerName == nil ? Color.white.opacity(0.55) : Color.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text(controllerInput.controllerName == nil ? "No controller" : "Connected")
                        .font(.headline)
                    Text(controllerInput.controllerName ?? "Connect a gamepad")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private var gameControlsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionHeading(
                "Game controls",
                subtitle: "Map the two console buttons that vary most between controllers. Changes are saved automatically on this Apple TV."
            )

            HStack(alignment: .top, spacing: 28) {
                mappingCard(
                    title: "Start",
                    subtitle: "Pause or begin gameplay",
                    icon: "play.fill",
                    selection: $startBinding,
                    target: .start
                )
                mappingCard(
                    title: "Select",
                    subtitle: "Secondary console action",
                    icon: "rectangle.on.rectangle",
                    selection: $selectBinding,
                    target: .select
                )
            }
        }
    }

    private var rawInputSection: some View {
        sectionCard {
            HStack(alignment: .top, spacing: 26) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .frame(width: 68, height: 68)
                    .background(.cyan.opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Raw Input Inspector")
                        .font(.title2.bold())
                    Text("Shows the exact controller element tvOS reports. Use it when a button is not detected or has an unexpected name.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 32)

                inspectorValue(
                    title: "LAST INPUT",
                    value: controllerInput.lastDetectedBinding?.label ?? "None yet"
                )
                inspectorValue(
                    title: "LAST ELEMENT",
                    value: controllerInput.lastRawElementName ?? "None yet"
                )
                inspectorValue(
                    title: "RAW EVENTS",
                    value: "\(controllerInput.rawEventCount)"
                )
            }

            if let captureTarget = controllerInput.captureTarget {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Listening for \(captureTarget.label)… press the physical button you want to use.")
                        .font(.headline)
                }
                .foregroundStyle(.yellow)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.yellow.opacity(0.11), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .focusable()
        .accessibilityLabel("Raw Input Inspector")
        .accessibilityHint("Shows the latest physical controller input reported by tvOS")
    }

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionHeading(
                "Gameplay shortcuts",
                subtitle: "Choose a two-button combination for each action. Shortcut buttons are held back from the game while the combination is pressed."
            )

            sectionCard(spacing: 0) {
                ForEach(Array(ControllerShortcutAction.allCases.enumerated()), id: \.element.id) { index, action in
                    shortcutRow(action)
                    if index < ControllerShortcutAction.allCases.count - 1 {
                        Divider().opacity(0.22)
                    }
                }
            }
        }
    }

    private var navigationSection: some View {
        sectionCard {
            HStack(spacing: 24) {
                Image(systemName: "appletvremote.gen4.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(.orange)
                    .frame(width: 68, height: 68)
                    .background(.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 7) {
                    Text("Apple TV navigation")
                        .font(.title2.bold())
                    Text("Use your Exit Game shortcut or the Apple TV remote’s Back button to return to the library.")
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 40)

                Button("Test Remote Back") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Returns to the library to test the Apple TV remote Back action")
            }
        }
    }

    private func sectionHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.title.bold())
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 1_250, alignment: .leading)
        }
    }

    private func mappingCard(
        title: String,
        subtitle: String,
        icon: String,
        selection: Binding<ControllerBinding>,
        target: ControllerMappingTarget
    ) -> some View {
        let isListening = controllerInput.captureTarget == target

        return VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 18) {
                Image(systemName: icon)
                    .font(.system(size: 27, weight: .bold))
                    .foregroundStyle(.purple)
                    .frame(width: 56, height: 56)
                    .background(.purple.opacity(0.17), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.title2.bold())
                    Text(subtitle)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("ASSIGNED BUTTON")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .tracking(1.2)
                Picker(title, selection: selection) {
                    ForEach(ControllerBinding.allCases) { binding in
                        Text(binding.label).tag(binding)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                controllerInput.beginCapture(for: target)
                controllerRouting.beginGameplay()
            } label: {
                Label(
                    isListening ? "Press a button…" : "Detect \(title) Button",
                    systemImage: isListening ? "dot.radiowaves.left.and.right" : "scope"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(isListening ? .orange : .purple)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(isListening ? .orange.opacity(0.75) : .white.opacity(0.08), lineWidth: isListening ? 2 : 1)
        }
    }

    private func inspectorValue(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .tracking(1.1)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(width: 170, alignment: .leading)
    }

    private func shortcutRow(_ action: ControllerShortcutAction) -> some View {
        HStack(spacing: 24) {
            Image(systemName: shortcutIcon(for: action))
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(shortcutColor(for: action))
                .frame(width: 54, height: 54)
                .background(shortcutColor(for: action).opacity(0.15), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(action.label)
                    .font(.title3.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(shortcutSubtitle(for: action))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 430, alignment: .leading)

            Spacer(minLength: 24)
            shortcutPicker(action, part: .first)
            Text("+")
                .font(.title2.bold())
                .foregroundStyle(.secondary)
            shortcutPicker(action, part: .second)
        }
        .padding(.vertical, 20)
    }

    private func shortcutPicker(_ action: ControllerShortcutAction, part: ShortcutPart) -> some View {
        Picker(action.label, selection: shortcutBinding(action, part: part)) {
            ForEach(ControllerBinding.allCases) { binding in
                Text(binding.label).tag(binding)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: 280, alignment: .leading)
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

    private func shortcutIcon(for action: ControllerShortcutAction) -> String {
        switch action {
        case .exitGame: "rectangle.portrait.and.arrow.right"
        case .saveState: "bookmark.fill"
        case .loadState: "arrow.counterclockwise"
        }
    }

    private func shortcutColor(for action: ControllerShortcutAction) -> Color {
        switch action {
        case .exitGame: .orange
        case .saveState: .blue
        case .loadState: .pink
        }
    }

    private func shortcutSubtitle(for action: ControllerShortcutAction) -> String {
        switch action {
        case .exitGame: "Return to your library"
        case .saveState: "Store your current progress"
        case .loadState: "Resume from your save point"
        }
    }

    private func sectionCard<Content: View>(
        spacing: CGFloat = 22,
        @ViewBuilder content: () -> Content
    ) -> some View {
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
