import SwiftUI

/// The ten-foot focus treatment shared by every card in the library.
///
/// tvOS's `.plain` button style lifts a focused button onto a white plate,
/// which washes out cover art and, because siblings in a lazy stack are drawn
/// in order, lets the next card paint over the lifted one. This style keeps
/// the artwork's colour: the focused card grows, casts a shadow, and picks up
/// a brand glow, and nothing is drawn over its content. Pair it with
/// ``View/raisedWhenFocused()`` so the grown card also sits above its
/// neighbours, and with ``View/focusRing(cornerRadius:)`` on the artwork so
/// the focused edge is unmistakable from across the room.
struct CardFocusStyle: ButtonStyle {
    /// How much the focused card grows. Shelf cards want a clear step; a
    /// full-width hero only a nudge, or it runs into the screen edges.
    var scale: CGFloat = 1.08

    func makeBody(configuration: Configuration) -> some View {
        CardFocusBody(configuration: configuration, scale: scale)
    }

    private struct CardFocusBody: View {
        let configuration: Configuration
        let scale: CGFloat
        @Environment(\.isFocused) private var isFocused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? scale * 0.96 : (isFocused ? scale : 1))
                .shadow(color: .black.opacity(isFocused ? 0.55 : 0), radius: isFocused ? 26 : 0, y: isFocused ? 16 : 0)
                .shadow(color: BrandPalette.glow.opacity(isFocused ? 0.35 : 0), radius: isFocused ? 34 : 0)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8),
                    value: isFocused
                )
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
        }
    }
}

/// Draws the focused card above its siblings.
///
/// `zIndex` has to be set on the card itself, where it is a sibling in the
/// shelf or grid, and a button style only sees the label inside. This
/// modifier watches the button's focus and raises it while focused, so the
/// scaled card is never clipped by the one drawn after it.
private struct RaisedWhenFocused: ViewModifier {
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .zIndex(isFocused ? 1 : 0)
    }
}

/// A thin brand-coloured ring on a focused card's artwork.
private struct FocusRing: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.isFocused) private var isFocused

    func body(content: Content) -> some View {
        content.overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(BrandPalette.highlight.opacity(isFocused ? 0.95 : 0), lineWidth: 4)
        }
    }
}

extension View {
    func raisedWhenFocused() -> some View {
        modifier(RaisedWhenFocused())
    }

    func focusRing(cornerRadius: CGFloat) -> some View {
        modifier(FocusRing(cornerRadius: cornerRadius))
    }
}

/// A cover for a game RomM has no art for.
///
/// A flat rectangle with a controller glyph says "missing"; a shelf half full
/// of them says the library is broken. This draws the title on a gradient
/// tinted per platform instead, so a shelf of unscraped homebrew still reads
/// as a row of distinct games, and the same title always gets the same
/// colour.
struct GeneratedCover: View {
    let title: String
    let subtitle: String?
    /// Whatever should decide the colour — the platform slug, so a system's
    /// unscraped titles share a hue.
    let seed: String

    var body: some View {
        GeometryReader { proxy in
            let hue = PlaceholderTint.hue(for: seed)
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: [
                        Color(hue: hue, saturation: 0.55, brightness: 0.62),
                        Color(hue: hue, saturation: 0.65, brightness: 0.22),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: proxy.size.width * 1.1)
                    .offset(x: proxy.size.width * 0.35, y: -proxy.size.height * 0.45)
                VStack(alignment: .leading, spacing: proxy.size.width * 0.03) {
                    Text(title)
                        .font(.system(size: proxy.size.width * 0.125, weight: .bold, design: .rounded))
                        .lineLimit(4)
                        .minimumScaleFactor(0.6)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle.uppercased())
                            .font(.system(size: proxy.size.width * 0.055, weight: .semibold))
                            .tracking(1.5)
                            .opacity(0.75)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .padding(proxy.size.width * 0.08)
            }
        }
    }
}

/// The stable colour a placeholder cover gets for a seed. Kept apart from the
/// view so the mapping can be tested: the same seed must always give the same
/// hue, and the common platform slugs must spread across the wheel rather than
/// bunch up.
enum PlaceholderTint {
    /// A hue in `0..<1`, from an FNV-1a hash of the seed. `hashValue` is
    /// salted per process and would recolour the library on every launch.
    static func hue(for seed: String) -> Double {
        var hash: UInt32 = 2_166_136_261
        for byte in seed.lowercased().utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return Double(hash % 360) / 360
    }
}

/// "1 game" / "31 games", for every count the library shows.
func gameCountLabel(_ count: Int) -> String {
    count == 1 ? "1 game" : "\(count) games"
}

/// The library's page background — brand gradient with a glow in the top
/// corner — for screens pushed on top of it, so the ROM detail is not a
/// flat black sheet under a library that is not.
struct BrandPageBackground: View {
    var body: some View {
        ZStack {
            BrandPalette.background
            RadialGradient(
                colors: [BrandPalette.glow.opacity(0.25), .clear],
                center: .topLeading,
                startRadius: 40,
                endRadius: 900
            )
        }
        .ignoresSafeArea()
    }
}
