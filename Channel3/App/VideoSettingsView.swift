import Channel3API
import Channel3Domain
import SwiftUI

/// The Video settings page: how the emulated picture is shaped on screen,
/// globally and per platform.
///
/// Every control here is a plain focusable button or toggle in an eager
/// `VStack` — there is no text field and nothing arrives asynchronously, so
/// the focus-ownership traps in `docs/tvos-ui-learnings.md` §1–3 do not
/// apply. The aspect choice is a row of chips rather than a tvOS `Picker`
/// because a chip is one focus stop with a visible selected state, which
/// the remote can reach and a UI test can assert on.
struct VideoSettingsView: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @AppStorage(VideoPreferenceStore.Key.aspect) private var aspectRaw = VideoAspectMode.coreReported.rawValue
    @AppStorage(VideoPreferenceStore.Key.integerScaling) private var integerScaling = false
    @AppStorage(VideoPreferenceStore.Key.smoothing) private var smoothing = false
    @State private var editingPlatform: PlatformVideoTarget?
    /// Bumped when an override page closes so the platform rows re-read
    /// their summaries; the store is not observable.
    @State private var overrideRevision = 0

    private var aspectMode: VideoAspectMode {
        VideoAspectMode(rawValue: aspectRaw) ?? .coreReported
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Video")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                    Text("How the picture is shaped on your television. These apply to every system unless a platform below overrides them.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VideoAspectChips(
                    selection: aspectMode,
                    allowsDefault: false,
                    identifierPrefix: "video-aspect"
                ) { mode in
                    aspectRaw = (mode ?? .coreReported).rawValue
                }

                VideoSettingToggle(
                    icon: "squareshape.split.3x3",
                    color: .teal,
                    title: "Integer scaling",
                    subtitle: "Draws the picture at a whole multiple of its line count so every row of pixels is the same height. The picture is a little smaller: a 240-line console fills 960 of 1080 lines.",
                    isOn: $integerScaling
                )
                .accessibilityIdentifier("video-integer-scaling")

                VideoSettingToggle(
                    icon: "wand.and.stars",
                    color: .purple,
                    title: "Smooth pixels",
                    subtitle: "Softens the picture with bilinear filtering. Off keeps every pixel sharp-edged.",
                    isOn: $smoothing
                )
                .accessibilityIdentifier("video-smoothing")

                platformOverrides
            }
            .padding(.horizontal, 58)
            .padding(.vertical, 50)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("")
        .navigationDestination(item: $editingPlatform) { target in
            PlatformVideoSettingsView(target: target)
        }
        .onChange(of: editingPlatform) { _, target in
            if target == nil { overrideRevision += 1 }
        }
    }

    @ViewBuilder private var platformOverrides: some View {
        Text("Per-platform overrides")
            .font(.title2.bold())
            .padding(.top, 10)

        let platforms = playablePlatforms(connection.platforms)
        if platforms.isEmpty {
            Text(connection.isPaired
                 ? "Your library's playable platforms appear here once it has loaded."
                 : "Pair a RomM server to override these settings for a single platform.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("video-platforms-empty")
        } else {
            let store = VideoPreferenceStore()
            let _ = overrideRevision
            ForEach(platforms) { platform in
                let target = PlatformVideoTarget(slug: platform.slug, name: platform.displayName)
                VideoSettingsRow(
                    icon: "tv.and.mediabox",
                    color: BrandPalette.accent,
                    title: platform.displayName,
                    subtitle: Self.overrideSummary(store.override(forPlatform: platform.slug))
                ) { editingPlatform = target }
                .accessibilityIdentifier("video-platform-\(VideoPreferenceStore.Key.normalize(platform.slug))")
            }
        }
    }

    static func overrideSummary(_ override: VideoSettingsOverride) -> String {
        var parts: [String] = []
        if let mode = override.aspectMode { parts.append(mode.title) }
        if let integer = override.integerScaling { parts.append(integer ? "Integer scaling on" : "Integer scaling off") }
        if let smoothing = override.smoothing { parts.append(smoothing ? "Smooth pixels on" : "Smooth pixels off") }
        return parts.isEmpty ? "Uses the settings above" : parts.joined(separator: " · ")
    }
}

/// A platform chosen for a per-platform override; the slug keys the
/// preference and the name titles the page.
struct PlatformVideoTarget: Hashable, Identifiable {
    let slug: String
    let name: String
    var id: String { slug }
}

/// One platform's override page. Each setting has a "Default" choice that
/// removes the override so the global value applies again.
struct PlatformVideoSettingsView: View {
    let target: PlatformVideoTarget
    @State private var override = VideoSettingsOverride()
    private let store = VideoPreferenceStore()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(target.name)
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                    Text("Video settings for this platform only. \"Default\" follows the Video settings page.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VideoAspectChips(
                    selection: override.aspectMode,
                    allowsDefault: true,
                    identifierPrefix: "video-platform-aspect"
                ) { mode in
                    override.aspectMode = mode
                    store.setOverride(override, forPlatform: target.slug)
                }

                VideoTriStateChips(
                    title: "Integer scaling",
                    selection: override.integerScaling,
                    identifierPrefix: "video-platform-integer"
                ) { value in
                    override.integerScaling = value
                    store.setOverride(override, forPlatform: target.slug)
                }

                VideoTriStateChips(
                    title: "Smooth pixels",
                    selection: override.smoothing,
                    identifierPrefix: "video-platform-smoothing"
                ) { value in
                    override.smoothing = value
                    store.setOverride(override, forPlatform: target.slug)
                }
            }
            .padding(.horizontal, 58)
            .padding(.vertical, 50)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("")
        .onAppear { override = store.override(forPlatform: target.slug) }
    }
}

/// The aspect-ratio choice as a titled row of chips. `selection` nil means
/// "Default" (only offered when `allowsDefault`).
private struct VideoAspectChips: View {
    let selection: VideoAspectMode?
    let allowsDefault: Bool
    let identifierPrefix: String
    let onSelect: (VideoAspectMode?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Aspect ratio")
                .font(.title2.bold())
            HStack(spacing: 14) {
                if allowsDefault {
                    VideoChip(title: "Default", isSelected: selection == nil) { onSelect(nil) }
                        .accessibilityIdentifier("\(identifierPrefix)-default")
                }
                ForEach(VideoAspectMode.allCases, id: \.self) { mode in
                    VideoChip(title: mode.title, isSelected: selection == mode) { onSelect(mode) }
                        .accessibilityIdentifier("\(identifierPrefix)-\(mode)")
                }
            }
            Text((selection ?? .coreReported).summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .opacity(selection == nil && allowsDefault ? 0 : 1)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Default / On / Off as chips: a tvOS toggle has no third state, and a
/// per-platform override needs one for "use the global value".
private struct VideoTriStateChips: View {
    let title: String
    let selection: Bool?
    let identifierPrefix: String
    let onSelect: (Bool?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title2.bold())
            HStack(spacing: 14) {
                VideoChip(title: "Default", isSelected: selection == nil) { onSelect(nil) }
                    .accessibilityIdentifier("\(identifierPrefix)-default")
                VideoChip(title: "On", isSelected: selection == true) { onSelect(true) }
                    .accessibilityIdentifier("\(identifierPrefix)-on")
                VideoChip(title: "Off", isSelected: selection == false) { onSelect(false) }
                    .accessibilityIdentifier("\(identifierPrefix)-off")
            }
        }
    }
}

private struct VideoChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.headline)
                Text(title).font(.headline).lineLimit(1)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background(
                isSelected ? AnyShapeStyle(BrandPalette.accentDeep.opacity(0.85)) : AnyShapeStyle(.white.opacity(0.08)),
                in: Capsule()
            )
            .focusRing(cornerRadius: 26)
        }
        .buttonStyle(CardFocusStyle(scale: 1.06))
        .raisedWhenFocused()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isSelected ? "selected" : "")
    }
}

/// The settings page's toggle row, drawn like `LibraryView`'s private
/// `SettingsToggleRow` (which stays private to keep that file's edits small).
private struct VideoSettingToggle: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 24) {
                Image(systemName: icon)
                    .font(.system(size: 34))
                    .frame(width: 72, height: 72)
                    .background(color.opacity(0.25), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold())
                    Text(subtitle)
                        .font(.subheadline)
                        .opacity(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 6)
        }
    }
}

private struct VideoSettingsRow: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: icon)
                    .font(.system(size: 38))
                    .frame(width: 72, height: 72)
                    .background(color.opacity(0.25), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold())
                    Text(subtitle).foregroundStyle(.secondary)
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
    }
}
