import Combine
import EmulatorKit
import SwiftUI

struct ControllerSettingsView: View {
    private enum ShortcutPart { case first, second }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var controllerRouting: ControllerRoutingCoordinator
    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @ObservedObject private var analytics = Analytics.shared
    private let inputClock = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            pageBackground

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 42) {
                    header
                    profilesSection
                    rawInputSection
                    buttonMappingSection
                    shortcutsSection
                    privacySection
                }
                .frame(maxWidth: 1500, alignment: .leading)
                .padding(.horizontal, 80)
                .padding(.vertical, 64)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("")
        .onAppear {
            controllerRouting.endGameplay()
        }
        .onDisappear { controllerRouting.endGameplay() }
        .onReceive(inputClock) { _ in controllerInput.poll() }
        // A pushed profile screen receives the remote's Menu press itself
        // (the stack pops it); this view must not also dismiss, or both
        // screens go at once.
        .onChange(of: controllerRouting.remoteBackCount) { _, _ in
            if pushedScreen == nil { dismiss() }
        }
        .onExitCommand {
            if !controllerInput.isSystemBackControlPressed() {
                dismiss()
            }
        }
        .navigationDestination(item: $pushedScreen) { screen in
            switch screen {
            case .defaultOptions:
                ControllerProfileEditorView(
                    store: controllerInput.profileStore,
                    scope: .default,
                    title: "Default controller profile"
                )
            case .perPlatform:
                PlatformProfilesView(store: controllerInput.profileStore)
            case .perGame:
                GameProfilesView(store: controllerInput.profileStore)
            }
        }
    }

    private enum ProfileScreen: String, Identifiable {
        case defaultOptions, perPlatform, perGame
        var id: String { rawValue }
    }

    @State private var pushedScreen: ProfileScreen?

    private var profilesSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionHeading(
                "Profiles",
                subtitle: "The mapping below is the default profile. Give a platform or a single game its own layout, stick behaviour, dead zone, and player order; a game's profile wins over its platform's, which wins over the default."
            )
            profileRow(
                icon: "slider.horizontal.3",
                title: "Default profile options",
                subtitle: "Face layout, shoulder/trigger swap, stick mode, dead zone, players",
                identifier: "controller-profiles-default-options"
            ) { pushedScreen = .defaultOptions }
            profileRow(
                icon: "square.grid.2x2.fill",
                title: "Per platform",
                subtitle: platformSummary,
                identifier: "controller-profiles-per-platform"
            ) { pushedScreen = .perPlatform }
            profileRow(
                icon: "gamecontroller.fill",
                title: "Per game",
                subtitle: gameSummary,
                identifier: "controller-profiles-per-game"
            ) { pushedScreen = .perGame }
        }
    }

    private var platformSummary: String {
        let count = controllerInput.profileStore.profiles.platformOverrides.count
        return count == 0 ? "No platform has its own profile" : "\(count) platform\(count == 1 ? "" : "s") customized"
    }

    private var gameSummary: String {
        let count = controllerInput.profileStore.profiles.gameOverrides.count
        return count == 0 ? "No game has its own profile — choose Controller on a game's page" : "\(count) game\(count == 1 ? "" : "s") customized"
    }

    private func profileRow(
        icon: String,
        title: String,
        subtitle: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: icon)
                    .font(.system(size: 34))
                    .frame(width: 72, height: 72)
                    .background(BrandPalette.accent.opacity(0.25), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(BrandPalette.accent)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold())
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
        .accessibilityIdentifier(identifier)
    }

    private var pageBackground: some View {
        ZStack {
            BrandPalette.background
            RadialGradient(
                colors: [BrandPalette.glow.opacity(0.28), .clear],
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
                .foregroundStyle(BrandPalette.highlight)
                .background(BrandPalette.accent.opacity(0.2), in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Text("Controller Settings")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                Text("Inspect controller input and customize gameplay shortcuts.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 40)

            HStack(spacing: 13) {
                Image(systemName: controllerInput.controllerNames.isEmpty ? "gamecontroller" : "checkmark.circle.fill")
                    .foregroundStyle(controllerInput.controllerNames.isEmpty ? Color.white.opacity(0.55) : BrandPalette.highlight)
                VStack(alignment: .leading, spacing: 2) {
                    Text(controllerInput.controllerNames.isEmpty ? "No controller" : "\(controllerInput.controllerNames.count) connected")
                        .font(.headline)
                    Text(controllerInput.controllerNames.isEmpty ? "Connect a gamepad" : connectedControllerSummary)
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

        }
        .focusable()
        .accessibilityLabel("Raw Input Inspector")
        .accessibilityHint("Shows the latest physical controller input reported by tvOS")
    }

    private var buttonMappingSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                sectionHeading(
                    "Button mapping",
                    subtitle: "Choose which physical control each emulator button uses. Applies to every connected controller. The D-pad, left stick, Start, and Select are set elsewhere."
                )
                Spacer(minLength: 24)
                Button("Reset to defaults") { controllerInput.resetButtonMap() }
                    .buttonStyle(.bordered)
            }

            sectionCard(spacing: 0) {
                ForEach(Array(GameButton.allCases.enumerated()), id: \.element.id) { index, button in
                    buttonMappingRow(button)
                    if index < GameButton.allCases.count - 1 {
                        Divider().opacity(0.22)
                    }
                }
            }

            Text("Nintendo 64: the A and B buttons are the N64 A and B, the Y button is C-up, the X button is C-left, the shoulders are L and R, the left trigger is Z, and the right stick moves all four C-buttons. The left stick is the control stick only.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func buttonMappingRow(_ button: GameButton) -> some View {
        HStack(spacing: 24) {
            Image(systemName: "circle.circle.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.green)
                .frame(width: 54, height: 54)
                .background(.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(button.label)
                    .font(.title3.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text("Default: \(button.defaultBinding.label)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 430, alignment: .leading)

            Spacer(minLength: 24)

            Picker(button.label, selection: buttonMappingBinding(button)) {
                ForEach(ControllerBinding.assignableGameControls) { binding in
                    Text(binding.label).tag(binding)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 280, alignment: .leading)
        }
        .padding(.vertical, 20)
    }

    private func buttonMappingBinding(_ button: GameButton) -> Binding<ControllerBinding> {
        Binding(
            get: { controllerInput.buttonMap.binding(for: button) },
            set: { controllerInput.setButtonBinding($0, for: button) }
        )
    }

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionHeading(
                "Gameplay shortcuts",
                subtitle: "Choose Player 1’s two-button combination for each action. Shortcut buttons are held back from the game while the combination is pressed."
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

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionHeading(
                "Privacy",
                subtitle: "Channel 3 shares anonymous usage — which emulator cores run, launch outcomes, and your Apple TV's tvOS version — to guide which systems to support. It never sends your library, game titles, server address, or account."
            )

            sectionCard {
                Toggle(isOn: $analytics.isEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Share anonymous usage")
                            .font(.title3.bold())
                        Text("No personal data, no identifiers, no library contents. Turn off to send nothing.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(BrandPalette.accent)
            }
        }
    }

    private var connectedControllerSummary: String {
        controllerInput.controllerNames.enumerated()
            .map { "P\($0.offset + 1) \($0.element)" }
            .joined(separator: " • ")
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
        case .openOverlay: "list.bullet.rectangle"
        case .exitGame: "rectangle.portrait.and.arrow.right"
        case .saveState: "bookmark.fill"
        case .loadState: "arrow.counterclockwise"
        }
    }

    private func shortcutColor(for action: ControllerShortcutAction) -> Color {
        switch action {
        case .openOverlay: .green
        case .exitGame: .orange
        case .saveState: .blue
        case .loadState: .pink
        }
    }

    private func shortcutSubtitle(for action: ControllerShortcutAction) -> String {
        switch action {
        case .openOverlay: "Pause into the game menu: slots, restart, core options, controller, video"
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
