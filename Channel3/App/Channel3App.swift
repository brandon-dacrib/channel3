import EmulatorKit
import Channel3API
import Channel3Domain
import SwiftUI
import UIKit

@main
@MainActor
final class Channel3App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private let controllerInput = ControllerInputProvider()
    private let serverConnection: ServerConnectionCoordinator = {
        let environment = ProcessInfo.processInfo.environment
        #if DEBUG
        if environment["CHANNEL3_UI_TEST_PLAINTEXT_SERVER"] == "1" {
            return ServerConnectionCoordinator(
                validator: UITestPlaintextOnlyValidator(),
                automaticDiscoveryEnabled: false
            )
        }
        if environment["CHANNEL3_UI_TEST_DISCOVERY_SUCCESS"] == "1" {
            return ServerConnectionCoordinator(
                discoverer: UITestRomMDiscovery(),
                deviceAuthorizer: environment["CHANNEL3_UI_TEST_PAIRING_PENDING"] == "1"
                    ? UITestDeviceAuthorizer()
                    : RomMServerClient()
            )
        }
        #endif
        return ServerConnectionCoordinator(
            automaticDiscoveryEnabled: environment["CHANNEL3_UI_TEST_DISABLE_DISCOVERY"] != "1"
        )
    }()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_RESET_SERVER"] == "1" {
            serverConnection.resetForUITesting()
        }
        if let address = ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_SERVER_ADDRESS"] {
            serverConnection.prefillAddressForUITesting(address)
        }
        if ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_RESET_PROFILES"] == "1" {
            controllerInput.profileStore.removeAllOverrides()
        }
        #endif
        Analytics.shared.start()
        Analytics.shared.trackAppLaunched()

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

/// Stands in for a RomM install that serves plain HTTP on a container port and
/// has no TLS at all — the case that used to fail with "A TLS error caused the
/// secure connection to fail" when the address was typed without a scheme.
private struct UITestPlaintextOnlyValidator: RomMServerValidating {
    func validate(origin: ServerOrigin) async throws -> RomMHeartbeat {
        guard !origin.isSecure else {
            throw RomMServerError.connection(
                ServerConnectionFailure(origin: origin, error: URLError(.secureConnectionFailed))
            )
        }
        guard origin.description == "http://192.168.7.243:8090" else {
            throw RomMServerError.connection(
                ServerConnectionFailure(origin: origin, error: URLError(.cannotConnectToHost))
            )
        }
        return RomMHeartbeat(origin: origin, version: "5.0.0", setupRequired: false)
    }
}

private struct UITestDeviceAuthorizer: RomMDeviceAuthorizing {
    func beginDeviceAuthorization(
        origin: ServerOrigin,
        clientDeviceIdentifier: String,
        name: String,
        client: String,
        platform: String,
        clientVersion: String,
        requestedScopes: [String]
    ) async throws -> RomMDeviceAuthorization {
        RomMDeviceAuthorization(
            deviceCode: "ui-test-device-code",
            userCode: "ABCD1234",
            verificationURL: origin.webURL(path: "/pair/device"),
            verificationURLComplete: origin.webURL(path: "/pair/device?user_code=ABCD1234"),
            expiresIn: 600,
            interval: 60
        )
    }

    func pollDeviceAuthorization(
        origin: ServerOrigin,
        deviceCode: String
    ) async throws -> RomMDeviceAuthorizationPoll {
        .pending
    }
}
#endif
