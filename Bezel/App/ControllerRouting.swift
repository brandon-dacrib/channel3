import Combine
@preconcurrency import GameController
import SwiftUI
import UIKit

@MainActor
final class ControllerRoutingCoordinator: ObservableObject {
    weak var host: GameControllerRootViewController?
    @Published private(set) var remoteBackCount = 0

    func beginGameplay() {
        host?.controllerUserInteractionEnabled = false
    }

    func endGameplay() {
        host?.controllerUserInteractionEnabled = true
    }

    func receiveRemoteBack() {
        remoteBackCount &+= 1
    }
}

final class GameControllerRootViewController: GCEventViewController {
    private let contentController: UIHostingController<AnyView>
    private weak var routing: ControllerRoutingCoordinator?
    private nonisolated(unsafe) var connectObserver: NSObjectProtocol?

    init(rootView: AnyView, routing: ControllerRoutingCoordinator) {
        contentController = UIHostingController(rootView: rootView)
        self.routing = routing
        super.init(nibName: nil, bundle: nil)
        controllerUserInteractionEnabled = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(contentController)
        contentController.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentController.view)
        NSLayoutConstraint.activate([
            contentController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentController.view.topAnchor.constraint(equalTo: view.topAnchor),
            contentController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        contentController.didMove(toParent: self)

        connectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            MainActor.assumeIsolated { self?.installRemoteBackHandler(on: controller) }
        }
        GCController.controllers().forEach(installRemoteBackHandler)
    }

    deinit {
        if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
    }

    private func installRemoteBackHandler(on controller: GCController) {
        guard controller.extendedGamepad == nil, let remote = controller.microGamepad else { return }
        remote.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            DispatchQueue.main.async {
                self?.routing?.receiveRemoteBack()
            }
        }
    }

}
