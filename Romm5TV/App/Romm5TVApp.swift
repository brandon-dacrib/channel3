import EmulatorKit
import Romm5API
import Romm5Domain
import SwiftUI
import UIKit

@main
@MainActor
final class Romm5TVApp: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private let controllerInput = ControllerInputProvider()
    private let serverConnection: ServerConnectionCoordinator = {
        let environment = ProcessInfo.processInfo.environment
        #if DEBUG
        if environment["ROMM5_UI_TEST_DISCOVERY_SUCCESS"] == "1" {
            return ServerConnectionCoordinator(discoverer: UITestRomMDiscovery())
        }
        #endif
        return ServerConnectionCoordinator(
            automaticDiscoveryEnabled: environment["ROMM5_UI_TEST_DISABLE_DISCOVERY"] != "1"
        )
    }()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["ROMM5_UI_TEST_RESET_SERVER"] == "1" {
            serverConnection.resetForUITesting()
        }
        #endif
        TestCoreSession.shared.reset()
        let routing = ControllerRoutingCoordinator()
        let root = GameControllerRootViewController(
            rootView: AnyView(
                LibraryView()
                    .environmentObject(routing)
                    .environmentObject(controllerInput)
                    .environmentObject(serverConnection)
            ),
            routing: routing
        )
        routing.host = root

        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = root
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}

#if DEBUG
private struct UITestRomMDiscovery: RomMServerDiscovering {
    func discover() async -> RomMHeartbeat? {
        guard let origin = try? ServerOrigin("http://romm.local:8080") else { return nil }
        return RomMHeartbeat(origin: origin, version: "5.0.0", setupRequired: false)
    }
}
#endif
