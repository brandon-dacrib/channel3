import Channel3API
import Channel3Domain
import EmulatorKit
import SwiftUI

/// Which page of the in-game menu is showing. The menu itself is the root;
/// every other page is one level below it, and the remote's Menu press (or
/// the chord that opened the menu) steps back to the root before it resumes
/// the game — the same one-level-at-a-time rule the settings screens follow
/// (`docs/tvos-ui-learnings.md` §14).
enum GameplayOverlaySection: Equatable {
    case menu
    /// The full slot list, where a card becomes the current slot.
    case slots
    case coreOptions
    case controller
    case video
}

/// Pure bookkeeping for the in-game menu (issue #5): which page is up and
/// which save slot Save and Load act on. Kept out of the view so the slot
/// ring and the back-out rule can be tested without a core.
struct GameplayOverlayState: Equatable {
    enum BackOutcome: Equatable {
        /// A page was open; it closed and the root menu is showing.
        case returnedToMenu
        /// The root menu was showing; the caller resumes the game.
        case resume
    }

    private(set) var section: GameplayOverlaySection = .menu
    /// The RomM state Save overwrites and Load restores. Nil is the "New
    /// slot" position: Save creates a slot, Load restores the local save
    /// point when there is one.
    var currentSlotID: Int?

    /// The menu was just opened: always at its root.
    mutating func open() {
        section = .menu
    }

    mutating func show(_ section: GameplayOverlaySection) {
        self.section = section
    }

    /// A Menu press or the menu chord while the overlay is up.
    mutating func back() -> BackOutcome {
        guard section == .menu else {
            section = .menu
            return .returnedToMenu
        }
        return .resume
    }

    /// The positions the slot indicator walks: "New slot" first, then every
    /// slot in the order the picker lists them.
    static func slotRing(_ slotIDs: [Int]) -> [Int?] {
        [nil] + slotIDs.map(Optional.some)
    }

    /// Moves the current slot `offset` positions around the ring, wrapping.
    /// A current slot that is no longer listed (deleted on the server)
    /// steps from the "New slot" position.
    mutating func stepSlot(by offset: Int, among slotIDs: [Int]) {
        let ring = Self.slotRing(slotIDs)
        let index = ring.firstIndex(where: { $0 == currentSlotID }) ?? 0
        let count = ring.count
        currentSlotID = ring[((index + offset) % count + count) % count]
    }

    /// One-based position of the current slot in the ring, for the label;
    /// nil at the "New slot" position.
    func slotNumber(among slotIDs: [Int]) -> Int? {
        guard let currentSlotID, let index = slotIDs.firstIndex(of: currentSlotID) else { return nil }
        return index + 1
    }
}

/// The core's declared options, each a single focus stop that steps to the
/// next choice when pressed. Options the app pins at launch are shown but
/// locked. Nothing here is lazy-loaded or asynchronous, so the whole list is
/// a plain `VStack` inside the scroll view and focus never jumps
/// (`docs/tvos-ui-learnings.md` §1–3).
struct CoreOptionsOverlayPanel: View {
    @ObservedObject var session: LibretroSession
    let coreName: String
    let onBack: () -> Void

    @FocusState private var focusedKey: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("Core options")
                    .font(.title2.bold())
                Spacer()
                Text(coreName)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Text(session.coreOptions.isEmpty
                 ? "This core declares no options."
                 : "Press an option to step to its next choice. Most take effect at once; a few only on the next launch. Choices are kept for every game on this core.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(session.coreOptions) { option in
                        optionRow(option)
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 640)

            HStack(spacing: 14) {
                Button("Back", action: onBack)
                    .accessibilityIdentifier("gameplay-core-options-back")
                Button("Reset to defaults") {
                    session.resetOptionsToDefaults()
                }
                .disabled(session.coreOptions.allSatisfy { $0.isDefault || $0.isPinnedByApp })
                .accessibilityIdentifier("gameplay-core-options-reset")
            }
        }
        .padding(32)
        .frame(maxWidth: 1200)
        .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-core-options")
        .onAppear {
            focusedKey = session.coreOptions.first?.key
        }
    }

    private func optionRow(_ option: CoreOption) -> some View {
        Button {
            guard let next = option.choice(offset: 1) else { return }
            session.setOption(key: option.key, value: next)
        } label: {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.title)
                        .font(.headline)
                        .lineLimit(1)
                    if !option.description.isEmpty {
                        Text(option.key)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 20)
                if option.isPinnedByApp {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(option.value)
                    .font(.headline)
                    .foregroundStyle(option.isDefault ? .secondary : .primary)
                    .lineLimit(1)
                if !option.isPinnedByApp, option.choices.count > 1 {
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .disabled(option.isPinnedByApp || option.choices.count < 2)
        .focused($focusedKey, equals: option.key)
        .accessibilityIdentifier("gameplay-core-option-\(option.key)")
        .accessibilityValue(option.value)
    }
}

/// The Video page of the in-game menu: the platform's override of the
/// global video settings, applied to the running picture as each chip is
/// pressed. Per platform rather than per game because a console's aspect
/// is a property of the console (every PlayStation disc is 4:3), and the
/// Settings › Video page edits the same keys.
struct VideoOverlayPanel: View {
    let platformKey: String
    let platformName: String
    let onChange: () -> Void
    let onBack: () -> Void

    @State private var override = VideoSettingsOverride()
    private let store = VideoPreferenceStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Video")
                .font(.title2.bold())
            Text("Applies to every \(platformName) game, on top of the defaults in Settings › Video. The picture behind this menu updates as you choose.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VideoAspectChips(
                selection: override.aspectMode,
                allowsDefault: true,
                identifierPrefix: "gameplay-video-aspect"
            ) { mode in
                override.aspectMode = mode
                save()
            }
            VideoTriStateChips(
                title: "Integer scaling",
                selection: override.integerScaling,
                identifierPrefix: "gameplay-video-integer-scaling"
            ) { value in
                override.integerScaling = value
                save()
            }
            VideoTriStateChips(
                title: "Smooth pixels",
                selection: override.smoothing,
                identifierPrefix: "gameplay-video-smoothing"
            ) { value in
                override.smoothing = value
                save()
            }

            Button("Back", action: onBack)
                .accessibilityIdentifier("gameplay-video-back")
        }
        .padding(32)
        .frame(maxWidth: 1200)
        .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-video")
        .onAppear {
            override = store.override(forPlatform: platformKey)
        }
    }

    private func save() {
        store.setOverride(override, forPlatform: platformKey)
        onChange()
    }
}
