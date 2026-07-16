import Foundation

public struct Game: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let coreID: String

    public init(id: String, title: String, subtitle: String, coreID: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.coreID = coreID
    }
}

public enum GameLibrary {
    /// A public-domain fixture used by each client until a RomM-backed library is connected.
    public static let fixture = Game(
        id: "test-cartridge",
        title: "Test Cartridge",
        subtitle: "Bundled deterministic test core",
        coreID: "romm5.test-core"
    )
}
