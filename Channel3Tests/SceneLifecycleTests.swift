import Foundation
@testable import Channel3
import UIKit
import XCTest

/// Build 53 — the first archive made with Xcode 27 — was terminated during
/// launch on a real Apple TV running tvOS 27 (exit code 0, no crash report)
/// because the app built its window from the application delegate and declared
/// no scene. The tvOS 27 SDK requires the UIScene life cycle (TN3187). These
/// pin the wiring so a stray Info.plist edit or delegate refactor cannot bring
/// that back; the simulator alone would not catch it on an older runtime.
@MainActor
final class SceneLifecycleTests: XCTestCase {
    func testInfoPlistDeclaresASingleWindowSceneWithTheSceneDelegate() throws {
        let manifest = try XCTUnwrap(
            Bundle.main.object(forInfoDictionaryKey: "UIApplicationSceneManifest") as? [String: Any],
            "UIApplicationSceneManifest is missing; apps built with the tvOS 27 SDK will not launch without it"
        )
        XCTAssertEqual(manifest["UIApplicationSupportsMultipleScenes"] as? Bool, false)
        let configurations = try XCTUnwrap(manifest["UISceneConfigurations"] as? [String: Any])
        let application = try XCTUnwrap(configurations["UIWindowSceneSessionRoleApplication"] as? [[String: Any]])
        XCTAssertEqual(application.count, 1)
        let configuration = try XCTUnwrap(application.first)
        XCTAssertEqual(configuration["UISceneConfigurationName"] as? String, Channel3App.sceneConfigurationName)
        let className = try XCTUnwrap(configuration["UISceneDelegateClassName"] as? String)
        let delegateClass = try XCTUnwrap(NSClassFromString(className), "\(className) does not resolve at runtime")
        XCTAssertTrue(delegateClass == SceneDelegate.self, "the manifest names \(className), not SceneDelegate")
        XCTAssertTrue(delegateClass is UIWindowSceneDelegate.Type)
    }

    func testTheLiveSceneSessionUsesTheSceneDelegateConfiguration() throws {
        XCTAssertTrue(UIApplication.shared.delegate is Channel3App, "Channel3App is not the application delegate")
        let session = try XCTUnwrap(UIApplication.shared.openSessions.first, "the test host launched without a scene session")
        XCTAssertEqual(session.configuration.name, Channel3App.sceneConfigurationName)
        XCTAssertTrue(session.configuration.delegateClass == SceneDelegate.self,
                      "the session is configured with \(String(describing: session.configuration.delegateClass))")
    }

    func testTheHostAppWindowBelongsToAWindowScene() throws {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        XCTAssertEqual(scenes.count, 1, "one window scene is expected on tvOS")
        let scene = try XCTUnwrap(scenes.first)
        XCTAssertTrue(scene.delegate is SceneDelegate, "the scene is not driven by SceneDelegate: \(String(describing: scene.delegate))")
        let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow), "no key window on the scene")
        XCTAssertTrue(window.rootViewController is GameControllerRootViewController, "the window root is not the GCEventViewController host")
    }
}
