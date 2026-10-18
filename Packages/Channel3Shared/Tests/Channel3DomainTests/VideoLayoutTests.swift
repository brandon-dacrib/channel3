import CoreGraphics
import Foundation
import Testing
@testable import Channel3Domain

struct VideoLayoutTests {
    private let screen = CGSize(width: 1920, height: 1080)

    private func rect(_ mode: VideoAspectMode, core: CGFloat?, frame: CGSize, integer: Bool = false, in container: CGSize? = nil) -> CGRect {
        VideoFrameLayout.rect(mode: mode, coreAspect: core, frameSize: frame, containerSize: container ?? screen, integerScaling: integer)
    }

    private func expectClose(_ rect: CGRect, _ expected: CGRect, _ comment: Comment? = nil) {
        #expect(abs(rect.minX - expected.minX) < 0.5, comment)
        #expect(abs(rect.minY - expected.minY) < 0.5, comment)
        #expect(abs(rect.width - expected.width) < 0.5, comment)
        #expect(abs(rect.height - expected.height) < 0.5, comment)
    }

    // MARK: The tester's PlayStation case

    @Test func playStationWideModeDrawsFourByThreeByDefault() {
        // PCSX ReARMed's 640×240 hi-res mode, declared 4:3. Pixel-fitting it
        // (build 52's no-bezel path) made a 1920×720 letterbox: the stretch
        // the tester reported.
        let r = rect(.coreReported, core: 4.0 / 3.0, frame: CGSize(width: 640, height: 240))
        expectClose(r, CGRect(x: 240, y: 0, width: 1440, height: 1080))
        let wide = rect(.pixelPerfect, core: 4.0 / 3.0, frame: CGSize(width: 640, height: 240))
        expectClose(wide, CGRect(x: 0, y: 180, width: 1920, height: 720), "pixel-perfect is the old, stretched placement")
    }

    @Test func playStationFourByThreeMatchesCoreReportedWhenCoreDeclaresFourByThree() {
        let frame = CGSize(width: 512, height: 240)
        expectClose(rect(.fourByThree, core: 4.0 / 3.0, frame: frame), rect(.coreReported, core: 4.0 / 3.0, frame: frame))
    }

    // MARK: Other consoles

    @Test func nesDrawsFourByThreeFromItsTallPixels() {
        let r = rect(.coreReported, core: 4.0 / 3.0, frame: CGSize(width: 256, height: 240))
        expectClose(r, CGRect(x: 240, y: 0, width: 1440, height: 1080))
    }

    @Test func gameBoyWithNoDeclaredAspectUsesItsPixelAspect() {
        let r = rect(.coreReported, core: nil, frame: CGSize(width: 160, height: 144))
        let aspect = 160.0 / 144.0
        expectClose(r, CGRect(x: (1920 - 1080 * aspect) / 2, y: 0, width: 1080 * aspect, height: 1080))
        #expect(rect(.pixelPerfect, core: nil, frame: CGSize(width: 160, height: 144)) == r)
    }

    @Test func fourByThreeOverridesAWideDeclaration() {
        // BlastEm declares its bordered line buffer's 1.57 for a 320×224 frame.
        let r = rect(.fourByThree, core: 1.57, frame: CGSize(width: 320, height: 224))
        expectClose(r, CGRect(x: 240, y: 0, width: 1440, height: 1080))
    }

    @Test func stretchFillsTheContainerAndIgnoresIntegerScaling() {
        let frame = CGSize(width: 256, height: 240)
        #expect(rect(.stretch, core: 4.0 / 3.0, frame: frame) == CGRect(origin: .zero, size: screen))
        #expect(rect(.stretch, core: 4.0 / 3.0, frame: frame, integer: true) == CGRect(origin: .zero, size: screen))
    }

    // MARK: Integer scaling

    @Test func integerScalingRoundsHeightDownToWholeFrames() {
        // 1080 / 240 = 4.5 → 4× = 960 lines; the width follows 4:3.
        let r = rect(.coreReported, core: 4.0 / 3.0, frame: CGSize(width: 640, height: 240), integer: true)
        expectClose(r, CGRect(x: 320, y: 60, width: 1280, height: 960))
        // Pixel-perfect integer scaling is an exact whole multiple on both axes.
        let p = rect(.pixelPerfect, core: nil, frame: CGSize(width: 160, height: 144), integer: true)
        #expect(abs(p.height - 144 * 7) < 0.001)
        #expect(abs(p.width - 160 * 7) < 0.001)
    }

    @Test func integerScalingKeepsTheFittedRectWhenTheContainerIsSmallerThanOneFrame() {
        let small = CGSize(width: 200, height: 100)
        let r = rect(.coreReported, core: 4.0 / 3.0, frame: CGSize(width: 256, height: 240), integer: true, in: small)
        expectClose(r, CGRect(x: (200 - 100 * 4 / 3) / 2, y: 0, width: 100 * 4 / 3, height: 100))
    }

    @Test func integerScalingInsideAnOffsetContainerStaysCentred() {
        let window = CGRect(x: 300, y: 100, width: 1200, height: 900)
        let r = VideoFrameLayout.rect(mode: .coreReported, coreAspect: 4.0 / 3.0, frameSize: CGSize(width: 256, height: 240), in: window, integerScaling: true)
        expectClose(r, CGRect(x: 300 + (1200 - 960) / 2, y: 100 + (900 - 720) / 2, width: 960, height: 720))
    }

    @Test func degenerateInputsReturnTheContainer() {
        #expect(rect(.coreReported, core: nil, frame: .zero) == CGRect(origin: .zero, size: screen))
        #expect(rect(.coreReported, core: nil, frame: CGSize(width: 256, height: 240), in: .zero) == .zero)
    }

    // MARK: Preferences

    private func makeDefaults() -> UserDefaults {
        let name = "VideoLayoutTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsAreCoreReportedWithoutIntegerScalingOrSmoothing() {
        let store = VideoPreferenceStore(defaults: makeDefaults())
        #expect(store.global == .default)
        #expect(store.resolved(forPlatform: "psx") == .default)
        #expect(store.override(forPlatform: "psx").isEmpty)
    }

    @Test func platformOverrideLayersOverTheGlobalSettings() {
        let store = VideoPreferenceStore(defaults: makeDefaults())
        store.global = VideoSettings(aspectMode: .fourByThree, integerScaling: true, smoothing: false)
        store.setOverride(VideoSettingsOverride(aspectMode: .pixelPerfect), forPlatform: "gb")
        #expect(store.resolved(forPlatform: "gb") == VideoSettings(aspectMode: .pixelPerfect, integerScaling: true, smoothing: false))
        #expect(store.resolved(forPlatform: "psx") == store.global)
        #expect(store.resolved(forPlatform: nil) == store.global)
        store.setOverride(VideoSettingsOverride(integerScaling: false), forPlatform: "gb")
        #expect(store.resolved(forPlatform: "gb") == VideoSettings(aspectMode: .fourByThree, integerScaling: false, smoothing: false))
        store.setOverride(VideoSettingsOverride(), forPlatform: "gb")
        #expect(store.override(forPlatform: "gb").isEmpty)
    }

    @Test func platformKeysNormaliseSlugSpelling() {
        #expect(VideoPreferenceStore.Key.aspect(forPlatform: "Sega_CD") == "channel3.video.aspect.sega-cd")
        let store = VideoPreferenceStore(defaults: makeDefaults())
        store.setOverride(VideoSettingsOverride(aspectMode: .stretch), forPlatform: "PSX")
        #expect(store.override(forPlatform: "psx").aspectMode == .stretch)
    }

    @Test func unknownStoredAspectFallsBackToCoreReported() {
        let defaults = makeDefaults()
        defaults.set("widescreen", forKey: VideoPreferenceStore.Key.aspect)
        #expect(VideoPreferenceStore(defaults: defaults).global.aspectMode == .coreReported)
    }
}

struct VideoLayoutBezelTests {
    /// A 1920×1080 bezel with a 4:3 window centred in it (1200×900).
    private let window = BezelWindow(rect: CGRect(x: 360.0 / 1920.0, y: 90.0 / 1080.0, width: 1200.0 / 1920.0, height: 900.0 / 1080.0))
    private let bezelRect = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    private let windowRect = CGRect(x: 360, y: 90, width: 1200, height: 900)

    private func rect(_ settings: VideoSettings, core: CGFloat?, frame: CGSize) -> CGRect {
        VideoFrameLayout.rect(settings: settings, coreAspect: core, frameSize: frame, bezelWindow: window, bezelDrawnAt: bezelRect)
    }

    private func expectClose(_ rect: CGRect, _ expected: CGRect) {
        #expect(abs(rect.minX - expected.minX) < 0.5)
        #expect(abs(rect.minY - expected.minY) < 0.5)
        #expect(abs(rect.width - expected.width) < 0.5)
        #expect(abs(rect.height - expected.height) < 0.5)
    }

    @Test func coreReportedFillsAWindowCutForItsShape() {
        let r = rect(VideoSettings(aspectMode: .coreReported), core: 4.0 / 3.0, frame: CGSize(width: 640, height: 240))
        expectClose(r, windowRect)
    }

    @Test func fourByThreeFillsTheWindowEvenForAWideDeclaration() {
        let r = rect(VideoSettings(aspectMode: .fourByThree), core: 1.57, frame: CGSize(width: 320, height: 224))
        expectClose(r, windowRect)
    }

    @Test func pixelPerfectLetterboxesInsideTheWindowWithoutSnapping() {
        let r = rect(VideoSettings(aspectMode: .pixelPerfect), core: 4.0 / 3.0, frame: CGSize(width: 640, height: 240))
        expectClose(r, CGRect(x: 360, y: 90 + (900 - 450) / 2, width: 1200, height: 450))
    }

    @Test func stretchFillsTheWindowAndIgnoresIntegerScaling() {
        let r = rect(VideoSettings(aspectMode: .stretch, integerScaling: true), core: nil, frame: CGSize(width: 160, height: 144))
        expectClose(r, windowRect)
    }

    @Test func integerScalingShrinksToWholeLinesCentredInTheWindow() {
        // 900 / 240 = 3.75 → 3× = 720 lines, 4:3 → 960 wide, centred in the window.
        let r = rect(VideoSettings(aspectMode: .coreReported, integerScaling: true), core: 4.0 / 3.0, frame: CGSize(width: 256, height: 240))
        expectClose(r, CGRect(x: 360 + (1200 - 960) / 2, y: 90 + (900 - 720) / 2, width: 960, height: 720))
    }
}
