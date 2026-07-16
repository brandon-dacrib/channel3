import Combine
import Foundation
import Romm5API
import Romm5Domain

@MainActor
final class ServerConnectionCoordinator: ObservableObject {
    enum State {
        case idle
        case discovering
        case checking
        case connected(RomMHeartbeat)
        case failed(String)
    }

    @Published var serverAddress: String
    @Published private(set) var state: State = .idle
    @Published private(set) var hasAttemptedDiscovery = false

    private let validator: any RomMServerValidating
    private let discoverer: any RomMServerDiscovering
    private let defaults: UserDefaults
    private let automaticDiscoveryEnabled: Bool
    private let addressKey = "romm.server.origin"

    init(
        validator: any RomMServerValidating = RomMServerClient(),
        discoverer: any RomMServerDiscovering = RomMServerDiscovery(),
        defaults: UserDefaults = .standard,
        automaticDiscoveryEnabled: Bool = true
    ) {
        self.validator = validator
        self.discoverer = discoverer
        self.defaults = defaults
        self.automaticDiscoveryEnabled = automaticDiscoveryEnabled
        serverAddress = defaults.string(forKey: addressKey) ?? ""
    }

    func discoverIfNeeded() async {
        guard automaticDiscoveryEnabled,
              !hasAttemptedDiscovery,
              serverAddress.isEmpty else { return }
        await discover()
    }

    func discover() async {
        guard !isBusy else { return }
        hasAttemptedDiscovery = true
        state = .discovering

        let heartbeat = await discoverer.discover()
        guard case .discovering = state else { return }
        if let heartbeat {
            save(heartbeat)
        } else {
            state = .idle
        }
    }

    var connectedHeartbeat: RomMHeartbeat? {
        guard case let .connected(heartbeat) = state else { return nil }
        return heartbeat
    }

    func connect() async {
        let origin: ServerOrigin
        do {
            origin = try ServerOrigin(serverAddress)
        } catch {
            state = .failed(error.localizedDescription)
            return
        }

        state = .checking
        do {
            let heartbeat = try await validator.validate(origin: origin)
            save(heartbeat)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func forgetServer() {
        defaults.removeObject(forKey: addressKey)
        serverAddress = ""
        state = .idle
        hasAttemptedDiscovery = true
    }

    #if DEBUG
    func resetForUITesting() {
        defaults.removeObject(forKey: addressKey)
        serverAddress = ""
        state = .idle
        hasAttemptedDiscovery = false
    }
    #endif

    private var isBusy: Bool {
        switch state {
        case .discovering, .checking: true
        default: false
        }
    }

    private func save(_ heartbeat: RomMHeartbeat) {
        serverAddress = heartbeat.origin.description
        defaults.set(heartbeat.origin.description, forKey: addressKey)
        state = .connected(heartbeat)
    }
}
