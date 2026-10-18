import CoreGraphics
import Foundation

/// How the emulated picture's shape is chosen on screen.
///
/// Cores emit frames whose pixel grid is not the shape a television drew
/// from them: NES cores emit 256×240 and declare 4:3, PlayStation cores
/// switch between 256-, 320-, 512- and 640-wide modes at 240 lines and
/// declare 4:3 for all of them. Drawing the raw grid aspect-fitted (the
/// pixel aspect) is what stretched PlayStation games sideways in build 52.
public enum VideoAspectMode: String, CaseIterable, Codable, Sendable {
    /// The aspect the core declares for its picture; the frame's own pixel
    /// aspect when it declares none (Game Boy cores, for instance).
    case coreReported = "core"
    /// A 4:3 television, whatever the core says.
    case fourByThree = "4:3"
    /// Square pixels: the frame's grid aspect-fitted, no correction.
    case pixelPerfect = "pixel"
    /// Fill the whole screen (or bezel window), distorting as needed.
    case stretch = "stretch"

    public var title: String {
        switch self {
        case .coreReported: "Core-reported"
        case .fourByThree: "4:3"
        case .pixelPerfect: "Pixel-perfect"
        case .stretch: "Stretch to fill"
        }
    }

    public var summary: String {
        switch self {
        case .coreReported: "The shape the emulator says the console drew. Right for nearly everything."
        case .fourByThree: "A 4:3 television, whatever the emulator reports."
        case .pixelPerfect: "Square pixels, no correction. Wide-mode PlayStation and NES pictures look stretched."
        case .stretch: "Fills the screen edge to edge, distorting the picture."
        }
    }

    /// The width/height the picture is drawn at under this mode, given what
    /// the core declares and the frame it emitted. Nil only for `.stretch`,
    /// whose shape is the container's.
    public func targetAspect(coreAspect: CGFloat?, frameSize: CGSize) -> CGFloat? {
        let pixelAspect = frameSize.height > 0 ? frameSize.width / frameSize.height : nil
        switch self {
        case .coreReported:
            if let coreAspect, coreAspect > 0 { return coreAspect }
            return pixelAspect
        case .fourByThree:
            return 4.0 / 3.0
        case .pixelPerfect:
            return pixelAspect
        case .stretch:
            return nil
        }
    }
}

/// The video choices that apply to one running game, after the global
/// defaults and any per-platform override have been merged.
public struct VideoSettings: Equatable, Sendable {
    public var aspectMode: VideoAspectMode
    /// Draw the picture at a whole-number multiple of the frame's line count
    /// so scanlines and pixel rows are even. Shrinks the picture a little on
    /// a 1080p screen (240 lines × 4 = 960) in exchange for no shimmer.
    public var integerScaling: Bool
    /// Bilinear filtering instead of nearest-neighbour sampling.
    public var smoothing: Bool

    public init(aspectMode: VideoAspectMode = .coreReported, integerScaling: Bool = false, smoothing: Bool = false) {
        self.aspectMode = aspectMode
        self.integerScaling = integerScaling
        self.smoothing = smoothing
    }

    public static let `default` = VideoSettings()
}

/// A per-platform override: each field nil means "use the global setting".
public struct VideoSettingsOverride: Equatable, Sendable {
    public var aspectMode: VideoAspectMode?
    public var integerScaling: Bool?
    public var smoothing: Bool?

    public init(aspectMode: VideoAspectMode? = nil, integerScaling: Bool? = nil, smoothing: Bool? = nil) {
        self.aspectMode = aspectMode
        self.integerScaling = integerScaling
        self.smoothing = smoothing
    }

    public var isEmpty: Bool { aspectMode == nil && integerScaling == nil && smoothing == nil }

    public func applied(to base: VideoSettings) -> VideoSettings {
        VideoSettings(
            aspectMode: aspectMode ?? base.aspectMode,
            integerScaling: integerScaling ?? base.integerScaling,
            smoothing: smoothing ?? base.smoothing
        )
    }
}

/// `UserDefaults`-backed storage for the video settings: one global set and
/// an optional override per RomM platform slug.
///
/// Keys are stable strings (`channel3.video.aspect`,
/// `channel3.video.aspect.<slug>`, …) so the settings screen can bind to the
/// global ones with `@AppStorage` while the per-platform ones are read here.
public struct VideoPreferenceStore: @unchecked Sendable {
    public enum Key {
        public static let aspect = "channel3.video.aspect"
        public static let integerScaling = "channel3.video.integer-scaling"
        public static let smoothing = "channel3.video.smoothing"

        public static func aspect(forPlatform slug: String) -> String { "\(aspect).\(normalize(slug))" }
        public static func integerScaling(forPlatform slug: String) -> String { "\(integerScaling).\(normalize(slug))" }
        public static func smoothing(forPlatform slug: String) -> String { "\(smoothing).\(normalize(slug))" }

        /// RomM reports slugs in mixed spellings (`sega-cd`, `segacd`,
        /// `Sega_CD` from a folder); keys use one lower-case hyphenated form.
        public static func normalize(_ slug: String) -> String {
            slug.lowercased().replacingOccurrences(of: "_", with: "-")
        }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var global: VideoSettings {
        get {
            VideoSettings(
                aspectMode: defaults.string(forKey: Key.aspect).flatMap(VideoAspectMode.init(rawValue:)) ?? .coreReported,
                integerScaling: defaults.bool(forKey: Key.integerScaling),
                smoothing: defaults.bool(forKey: Key.smoothing)
            )
        }
        nonmutating set {
            defaults.set(newValue.aspectMode.rawValue, forKey: Key.aspect)
            defaults.set(newValue.integerScaling, forKey: Key.integerScaling)
            defaults.set(newValue.smoothing, forKey: Key.smoothing)
        }
    }

    public func override(forPlatform slug: String) -> VideoSettingsOverride {
        VideoSettingsOverride(
            aspectMode: defaults.string(forKey: Key.aspect(forPlatform: slug)).flatMap(VideoAspectMode.init(rawValue:)),
            integerScaling: defaults.object(forKey: Key.integerScaling(forPlatform: slug)) as? Bool,
            smoothing: defaults.object(forKey: Key.smoothing(forPlatform: slug)) as? Bool
        )
    }

    public func setOverride(_ override: VideoSettingsOverride, forPlatform slug: String) {
        if let mode = override.aspectMode {
            defaults.set(mode.rawValue, forKey: Key.aspect(forPlatform: slug))
        } else {
            defaults.removeObject(forKey: Key.aspect(forPlatform: slug))
        }
        if let integer = override.integerScaling {
            defaults.set(integer, forKey: Key.integerScaling(forPlatform: slug))
        } else {
            defaults.removeObject(forKey: Key.integerScaling(forPlatform: slug))
        }
        if let smoothing = override.smoothing {
            defaults.set(smoothing, forKey: Key.smoothing(forPlatform: slug))
        } else {
            defaults.removeObject(forKey: Key.smoothing(forPlatform: slug))
        }
    }

    /// The settings a game on `slug` plays with: the global defaults with the
    /// platform's override on top. Nil slug means the globals.
    public func resolved(forPlatform slug: String?) -> VideoSettings {
        guard let slug else { return global }
        return override(forPlatform: slug).applied(to: global)
    }
}

/// Where the emulated picture is drawn, as a pure function of the settings,
/// what the core declared, the frame it emitted and the space available.
public enum VideoFrameLayout {
    /// The rect to draw `frameSize` pixels in, inside `container`.
    ///
    /// - `.stretch` returns `container` itself; integer scaling does not
    ///   apply, because filling the space is the whole point of the mode.
    /// - Every other mode aspect-fits its target aspect in `container` and
    ///   centres it. With `integerScaling`, the height is then rounded down
    ///   to the largest whole multiple of the frame's line count that still
    ///   fits (the width follows the aspect, so a 4:3 PlayStation frame at
    ///   640×240 lands at 1280×960 on a 1080-line screen). A container too
    ///   small for even 1× keeps the fitted rect: shrinking below the
    ///   frame's own size would be worse than a fractional scale.
    public static func rect(
        mode: VideoAspectMode,
        coreAspect: CGFloat?,
        frameSize: CGSize,
        in container: CGRect,
        integerScaling: Bool
    ) -> CGRect {
        guard container.width > 0, container.height > 0, frameSize.width > 0, frameSize.height > 0 else {
            return container
        }
        guard let aspect = mode.targetAspect(coreAspect: coreAspect, frameSize: frameSize), aspect > 0 else {
            return container
        }
        let fitted = fittedRect(aspect: aspect, in: container)
        guard integerScaling else { return fitted }
        return integerScaled(fitted, frameSize: frameSize, centredIn: container)
    }

    /// `rect(...)` for a container at the origin, as the no-bezel path uses.
    public static func rect(
        mode: VideoAspectMode,
        coreAspect: CGFloat?,
        frameSize: CGSize,
        containerSize: CGSize,
        integerScaling: Bool
    ) -> CGRect {
        rect(
            mode: mode,
            coreAspect: coreAspect,
            frameSize: frameSize,
            in: CGRect(origin: .zero, size: containerSize),
            integerScaling: integerScaling
        )
    }

    /// The rect an image of `aspect` occupies when aspect-fitted and centred
    /// in `container` — the same placement `.aspectRatio(contentMode: .fit)`
    /// gives.
    public static func fittedRect(aspect: CGFloat, in container: CGRect) -> CGRect {
        guard aspect > 0, container.width > 0, container.height > 0 else { return container }
        var size = container.size
        if container.width / container.height > aspect {
            size.width = container.height * aspect
        } else {
            size.height = container.width / aspect
        }
        return CGRect(
            x: container.midX - size.width / 2,
            y: container.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    /// Shrinks `rect` so its height is a whole multiple of `frameSize.height`,
    /// keeping its aspect, centred in `container`. Returns `rect` unchanged
    /// when it cannot hold even one frame height.
    public static func integerScaled(_ rect: CGRect, frameSize: CGSize, centredIn container: CGRect) -> CGRect {
        guard frameSize.height > 0, rect.height > 0 else { return rect }
        let multiple = floor(rect.height / frameSize.height)
        guard multiple >= 1 else { return rect }
        let height = multiple * frameSize.height
        let width = rect.width * (height / rect.height)
        return CGRect(
            x: container.midX - width / 2,
            y: container.midY - height / 2,
            width: width,
            height: height
        )
    }
}

extension VideoFrameLayout {
    /// The rect to draw the picture in when a bezel is shown: the mode
    /// applies inside the bezel's window rather than the whole screen.
    ///
    /// - `.coreReported` and `.fourByThree` go through
    ///   `BezelWindow.pictureRect`, so a window cut for that shape is filled
    ///   to its edges (the CRT curvature the bezel's corners round off) and
    ///   a mismatched one letterboxes the picture inside it.
    /// - `.pixelPerfect` aspect-fits the pixel grid inside the window with no
    ///   snapping: snapping would re-stretch the picture the mode exists to
    ///   keep square.
    /// - `.stretch` fills the window exactly.
    /// - `integerScaling` then shrinks the result to a whole multiple of the
    ///   frame's lines, centred in the window.
    public static func rect(
        settings: VideoSettings,
        coreAspect: CGFloat?,
        frameSize: CGSize,
        bezelWindow: BezelWindow,
        bezelDrawnAt bezelRect: CGRect,
        tolerance: CGFloat = BezelWindow.stretchTolerance
    ) -> CGRect {
        let window = bezelWindow.rect(inBezelDrawnAt: bezelRect)
        let pixelAspect = frameSize.height > 0 ? frameSize.width / frameSize.height : nil
        let base: CGRect
        switch settings.aspectMode {
        case .coreReported:
            base = bezelWindow.pictureRect(
                inBezelDrawnAt: bezelRect,
                displayAspect: (coreAspect ?? pixelAspect) ?? 0,
                pixelAspect: pixelAspect,
                tolerance: tolerance
            )
        case .fourByThree:
            base = bezelWindow.pictureRect(
                inBezelDrawnAt: bezelRect,
                displayAspect: 4.0 / 3.0,
                pixelAspect: nil,
                tolerance: tolerance
            )
        case .pixelPerfect, .stretch:
            base = rect(mode: settings.aspectMode, coreAspect: coreAspect, frameSize: frameSize, in: window, integerScaling: false)
        }
        guard settings.integerScaling, settings.aspectMode != .stretch else { return base }
        return integerScaled(base, frameSize: frameSize, centredIn: window)
    }
}
