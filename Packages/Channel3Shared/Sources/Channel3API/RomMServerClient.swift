import CryptoKit
import Foundation
import DNSResolverC
import Channel3Domain

public struct RomMHeartbeat: Equatable, Sendable {
    public let origin: ServerOrigin
    public let version: String
    public let setupRequired: Bool

    public init(origin: ServerOrigin, version: String, setupRequired: Bool) {
        self.origin = origin
        self.version = version
        self.setupRequired = setupRequired
    }

    /// The release RomM reports in `SYSTEM.VERSION`, or nil when the server
    /// sends something this app cannot read as a version number.
    public var serverVersion: RomMServerVersion? { RomMServerVersion(parsing: version) }

    /// Whether the paired server is new enough for an optional capability.
    ///
    /// RomM exposes no explicit API version (rommapp/romm#4169), so the release
    /// string from `/api/heartbeat` is the only signal available, and a version
    /// this app cannot read counts as "not supported" rather than as an
    /// invitation to probe. Probing is worse than it looks: RomM 5.1 answers
    /// `GET /roms/random` with 422 rather than 404, because `random` falls
    /// through to `/roms/{rom_id}` and fails integer validation — a status code
    /// that says nothing about whether the route exists.
    public func supports(_ capability: RomMServerCapability) -> Bool {
        guard let serverVersion else { return false }
        return serverVersion >= capability.minimumVersion
    }
}

/// A RomM release, parsed from the `SYSTEM.VERSION` string in `/api/heartbeat`.
///
/// Ordering uses only the numeric `major.minor.patch` core. A pre-release
/// suffix is deliberately ignored rather than sorted below its release as
/// strict semver would have it: `5.2.0-rc.1` carries the 5.2 endpoints, and
/// ranking it under 5.2.0 would withhold capabilities the server really has.
public struct RomMServerVersion: Equatable, Comparable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int = 0, patch: Int = 0) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    /// Parses a RomM version string, or fails when the leading component is not
    /// a number. Missing or non-numeric later components read as zero, so `5`,
    /// `5.2`, `v5.2.0`, `5.2.0-rc.1` and `5.2.0.dev0` all parse; `latest` and
    /// other non-numeric tags do not.
    public init?(parsing value: String) {
        var text = Substring(value)
        if text.first == "v" || text.first == "V" { text = text.dropFirst() }
        // Stop at the first character that can begin a pre-release or build
        // suffix, so `5.2.0-rc.1` compares equal to `5.2.0`.
        let core = text.prefix { $0.isNumber || $0 == "." }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        guard let first = parts.first, let major = Int(first) else { return nil }
        self.major = major
        minor = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        patch = parts.count > 2 ? Int(parts[2]) ?? 0 : 0
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (lhs: RomMServerVersion, rhs: RomMServerVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}

/// A server feature this app uses only when the paired RomM is new enough to
/// have it, so an older server keeps the behaviour it already had instead of
/// being sent a request it was never going to answer.
public enum RomMServerCapability: String, CaseIterable, Sendable {
    /// `GET /roms/random`: one ROM picked at random within an optional
    /// platform/collection scope, or `null` when the scope holds none.
    case randomGame

    /// `GET /roms?with_total=false`: skips the COUNT query behind a page, at
    /// the cost of a null `total` in the response.
    case optionalRomTotal

    /// The first RomM release that shipped the capability.
    public var minimumVersion: RomMServerVersion {
        switch self {
        case .randomGame, .optionalRomTotal: RomMServerVersion(major: 5, minor: 2)
        }
    }
}

public protocol RomMServerValidating: Sendable {
    func validate(origin: ServerOrigin) async throws -> RomMHeartbeat
}

public protocol RomMServerDiscovering: Sendable {
    func discover() async -> RomMHeartbeat?
}

public struct RomMDeviceAuthorization: Equatable, Sendable {
    public let deviceCode: String
    public let userCode: String
    public let verificationURL: URL
    public let verificationURLComplete: URL
    public let expiresIn: Int
    public let interval: Int

    public init(
        deviceCode: String,
        userCode: String,
        verificationURL: URL,
        verificationURLComplete: URL,
        expiresIn: Int,
        interval: Int
    ) {
        self.deviceCode = deviceCode
        self.userCode = userCode
        self.verificationURL = verificationURL
        self.verificationURLComplete = verificationURLComplete
        self.expiresIn = expiresIn
        self.interval = interval
    }
}

public struct RomMAuthenticatedSession: Equatable, Sendable, Codable {
    public let accessToken: String
    public let deviceID: String
    public let scopes: [String]
    public let expiresAt: String?

    public init(accessToken: String, deviceID: String, scopes: [String], expiresAt: String?) {
        self.accessToken = accessToken
        self.deviceID = deviceID
        self.scopes = scopes
        self.expiresAt = expiresAt
    }
}

public enum RomMDeviceAuthorizationPoll: Equatable, Sendable {
    case pending
    case slowDown
    case approved(RomMAuthenticatedSession)
    case denied
    case expired
}

public protocol RomMDeviceAuthorizing: Sendable {
    func beginDeviceAuthorization(
        origin: ServerOrigin,
        clientDeviceIdentifier: String,
        name: String,
        client: String,
        platform: String,
        clientVersion: String,
        requestedScopes: [String]
    ) async throws -> RomMDeviceAuthorization

    func pollDeviceAuthorization(
        origin: ServerOrigin,
        deviceCode: String
    ) async throws -> RomMDeviceAuthorizationPoll
}

/// Least-privilege permissions used by the gameplay client. Keeping this list
/// beside the device-auth contract makes it directly testable: `assets.write`
/// is distinct from library read access and is required by RomM's save and
/// state upload endpoints, `roms.user.write` records play history and game
/// status, `collections.write` edits the Favorites collection, and the device
/// scopes enable RomM's conflict-aware save negotiation.
public enum RomMGameplayClientScopes {
    public static let requested: [String] = [
        "roms.read",
        "roms.user.read",
        "roms.user.write",
        "platforms.read",
        "collections.read",
        "collections.write",
        "assets.read",
        "assets.write",
        "devices.read",
        "devices.write",
        // Console firmware the user uploaded to RomM (Saturn, PC-FX,
        // ColecoVision BIOS). Read-only; the platform list already names the
        // files, this scope is what lets the content endpoint serve them.
        "firmware.read",
    ]
}

/// A firmware (BIOS) file the user uploaded to RomM for one platform. RomM
/// keeps these under `library/bios/<platform>/` and its own web player loads
/// them from the same content endpoint Channel 3 uses, so a system that
/// "works in RomM" already has what the core needs.
public struct RomMFirmware: Identifiable, Equatable, Hashable, Sendable, Decodable {
    public let id: Int
    public let platformID: Int
    public let fileName: String
    public let fileSizeBytes: Int
    /// RomM still lists a file whose bytes were deleted from disk; such a row
    /// cannot be downloaded and must not count as available.
    public let missingFromFileSystem: Bool

    public init(id: Int, platformID: Int, fileName: String, fileSizeBytes: Int = 0, missingFromFileSystem: Bool = false) {
        self.id = id
        self.platformID = platformID
        self.fileName = fileName
        self.fileSizeBytes = fileSizeBytes
        self.missingFromFileSystem = missingFromFileSystem
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case platformID = "platform_id"
        case fileName = "file_name"
        case fileSizeBytes = "file_size_bytes"
        case missingFromFileSystem = "missing_from_fs"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        platformID = try container.decodeIfPresent(Int.self, forKey: .platformID) ?? 0
        fileName = try container.decode(String.self, forKey: .fileName)
        fileSizeBytes = try container.decodeIfPresent(Int.self, forKey: .fileSizeBytes) ?? 0
        missingFromFileSystem = try container.decodeIfPresent(Bool.self, forKey: .missingFromFileSystem) ?? false
    }
}

public struct RomMPlatform: Identifiable, Equatable, Sendable, Decodable {
    public let id: Int
    public let slug: String
    public let fsSlug: String?
    public let name: String
    public let displayNameOverride: String?
    public let customName: String?
    public let romCount: Int
    public let logoPath: String?
    /// Firmware uploaded to RomM for this platform. RomM's platform payload
    /// carries the list, so no second request is needed to know whether a
    /// BIOS-dependent core can boot.
    public let firmware: [RomMFirmware]

    public var displayName: String {
        displayNameOverride?.nilIfBlank ?? customName?.nilIfBlank ?? name
    }

    /// The uploaded firmware files that satisfy `fileNames` (a core's required
    /// BIOS names), matched case-insensitively and excluding rows RomM reports
    /// as missing from disk.
    public func firmware(matching fileNames: [String]) -> [RomMFirmware] {
        let wanted = Set(fileNames.map { $0.lowercased() })
        return firmware.filter { !$0.missingFromFileSystem && wanted.contains($0.fileName.lowercased()) }
    }

    private enum CodingKeys: String, CodingKey {
        case id, slug, name, firmware
        case fsSlug = "fs_slug"
        case displayNameOverride = "display_name"
        case customName = "custom_name"
        case romCount = "rom_count"
        case logoPath = "url_logo"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        slug = try container.decode(String.self, forKey: .slug)
        fsSlug = try container.decodeIfPresent(String.self, forKey: .fsSlug)
        name = try container.decode(String.self, forKey: .name)
        displayNameOverride = try container.decodeIfPresent(String.self, forKey: .displayNameOverride)
        customName = try container.decodeIfPresent(String.self, forKey: .customName)
        romCount = try container.decodeIfPresent(Int.self, forKey: .romCount) ?? 0
        logoPath = try container.decodeIfPresent(String.self, forKey: .logoPath)
        firmware = try container.decodeIfPresent([RomMFirmware].self, forKey: .firmware) ?? []
    }
}

public struct RomMCollection: Identifiable, Equatable, Sendable, Decodable {
    public let id: Int
    public let name: String
    public let description: String
    public let romCount: Int
    public let coverPath: String?
    public let coverPaths: [String]
    public let romIDs: [Int]
    public let isFavorite: Bool

    private enum CodingKeys: String, CodingKey {
        case id, name, description
        case romCount = "rom_count"
        case coverPath = "path_cover_large"
        case coverPaths = "path_covers_large"
        case romIDs = "rom_ids"
        case isFavorite = "is_favorite"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        romCount = try container.decodeIfPresent(Int.self, forKey: .romCount) ?? 0
        coverPath = try container.decodeIfPresent(String.self, forKey: .coverPath)
        coverPaths = try container.decodeIfPresent([String].self, forKey: .coverPaths) ?? []
        romIDs = try container.decodeIfPresent([Int].self, forKey: .romIDs) ?? []
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
    }
}

public enum RomMGameStatus: String, CaseIterable, Codable, Equatable, Hashable, Sendable {
    case incomplete
    case finished
    case completed100 = "completed_100"
    case retired
    case neverPlaying = "never_playing"

    public var displayName: String {
        switch self {
        case .incomplete: "In Progress"
        case .finished: "Finished"
        case .completed100: "100% Complete"
        case .retired: "Retired"
        case .neverPlaying: "Never Playing"
        }
    }
}

public struct RomMGameUserProperties: Equatable, Hashable, Sendable, Codable {
    public var backlogged: Bool?
    public var nowPlaying: Bool?
    public var hidden: Bool?
    public var rating: Int?
    public var difficulty: Int?
    public var completion: Int?
    public var status: RomMGameStatus?

    public init(
        backlogged: Bool? = nil,
        nowPlaying: Bool? = nil,
        hidden: Bool? = nil,
        rating: Int? = nil,
        difficulty: Int? = nil,
        completion: Int? = nil,
        status: RomMGameStatus? = nil
    ) {
        self.backlogged = backlogged
        self.nowPlaying = nowPlaying
        self.hidden = hidden
        self.rating = rating
        self.difficulty = difficulty
        self.completion = completion
        self.status = status
    }

    private enum CodingKeys: String, CodingKey {
        case backlogged
        case nowPlaying = "now_playing"
        case hidden, rating, difficulty, completion, status
    }
}

public struct RomMGame: Identifiable, Equatable, Hashable, Sendable, Decodable {
    public let id: Int
    public let name: String?
    public let fileName: String
    public let platformName: String
    public let platformSlug: String
    public let summary: String?
    public let coverPath: String?
    public let createdAt: String
    public let favorite: Bool
    public let lastPlayed: String?
    public let userProperties: RomMGameUserProperties
    public let files: [RomMGameFile]
    /// Scraped artwork beyond the cover. Every field is optional: a library
    /// scanned before `scan.media` was widened, or a title ScreenScraper has
    /// no media for, decodes as ``RomMGameMedia/none`` and the UI falls back
    /// to the cover alone.
    public let media: RomMGameMedia

    public var displayName: String { name?.nilIfBlank ?? fileName }
    public var launchFile: RomMGameFile? {
        files.first(where: \.isTopLevel) ?? files.first
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, summary
        case fileName = "fs_name_no_tags"
        case fallbackFileName = "fs_name_no_ext"
        case platformName = "platform_display_name"
        case platformSlug = "platform_slug"
        case coverPath = "path_cover_large"
        case smallCoverPath = "path_cover_small"
        case createdAt = "created_at"
        case romUser = "rom_user"
        case files
        case videoPath = "path_video"
        case screenshotPaths = "merged_screenshots"
        case screenScraperMetadata = "ss_metadata"
        case gamelistMetadata = "gamelist_metadata"
    }

    /// The `*_path` keys RomM writes into a provider's metadata blob when
    /// `scan.media` asks for that type. ScreenScraper and the gamelist.xml
    /// importer share the key names; the values are relative to RomM's
    /// resources root, unlike the cover paths, which arrive absolute.
    private struct ScrapedMediaPaths: Decodable {
        let bezelPath: String?
        let box3DPath: String?
        let titleScreenPath: String?
        let videoPath: String?

        private enum CodingKeys: String, CodingKey {
            case bezelPath = "bezel_path"
            case box3DPath = "box3d_path"
            case titleScreenPath = "title_screen_path"
            case videoPath = "video_path"
        }
    }

    private struct UserProperties: Decodable {
        let favorite: Bool?
        let lastPlayed: String?
        let backlogged: Bool?
        let nowPlaying: Bool?
        let hidden: Bool?
        let rating: Int?
        let difficulty: Int?
        let completion: Int?
        let status: RomMGameStatus?

        private enum CodingKeys: String, CodingKey {
            case favorite
            case lastPlayed = "last_played"
            case backlogged
            case nowPlaying = "now_playing"
            case hidden, rating, difficulty, completion, status
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            favorite = try container.decodeIfPresent(Bool.self, forKey: .favorite)
            lastPlayed = try container.decodeIfPresent(String.self, forKey: .lastPlayed)
            backlogged = try container.decodeIfPresent(Bool.self, forKey: .backlogged)
            nowPlaying = try container.decodeIfPresent(Bool.self, forKey: .nowPlaying)
            hidden = try container.decodeIfPresent(Bool.self, forKey: .hidden)
            rating = try container.decodeIfPresent(Int.self, forKey: .rating)
            difficulty = try container.decodeIfPresent(Int.self, forKey: .difficulty)
            completion = try container.decodeIfPresent(Int.self, forKey: .completion)
            // RomM's status list is a server-side enum that a later 5.x may
            // extend. A status this build cannot name reads as "no status":
            // one unfamiliar word in one game's user data must not fail the
            // whole library page it arrived in.
            status = (try? container.decodeIfPresent(String.self, forKey: .status))
                .flatMap { $0 }
                .flatMap(RomMGameStatus.init(rawValue:))
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        fileName = try container.decodeIfPresent(String.self, forKey: .fileName)
            ?? container.decodeIfPresent(String.self, forKey: .fallbackFileName)
            ?? "Untitled Game"
        platformName = try container.decodeIfPresent(String.self, forKey: .platformName) ?? "Unknown Platform"
        platformSlug = try container.decodeIfPresent(String.self, forKey: .platformSlug) ?? "unknown"
        summary = try container.decodeIfPresent(String.self, forKey: .summary)
        coverPath = try container.decodeIfPresent(String.self, forKey: .coverPath)
            ?? container.decodeIfPresent(String.self, forKey: .smallCoverPath)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        let properties = try container.decodeIfPresent(UserProperties.self, forKey: .romUser)
        favorite = properties?.favorite ?? false
        lastPlayed = properties?.lastPlayed
        userProperties = RomMGameUserProperties(
            backlogged: properties?.backlogged,
            nowPlaying: properties?.nowPlaying,
            hidden: properties?.hidden,
            rating: properties?.rating,
            difficulty: properties?.difficulty,
            completion: properties?.completion,
            status: properties?.status
        )
        files = try container.decodeIfPresent([RomMGameFile].self, forKey: .files) ?? []

        // A provider blob that fails to decode must not sink the whole ROM:
        // the media is decoration, the ROM is the point.
        let screenScraper = try? container.decodeIfPresent(ScrapedMediaPaths.self, forKey: .screenScraperMetadata)
        let gamelist = try? container.decodeIfPresent(ScrapedMediaPaths.self, forKey: .gamelistMetadata)
        media = RomMGameMedia(
            videoPath: try container.decodeIfPresent(String.self, forKey: .videoPath)
                ?? screenScraper?.videoPath ?? gamelist?.videoPath,
            bezelPath: screenScraper?.bezelPath,
            titleScreenPath: screenScraper?.titleScreenPath ?? gamelist?.titleScreenPath,
            box3DPath: screenScraper?.box3DPath ?? gamelist?.box3DPath,
            screenshotPaths: (try? container.decodeIfPresent([String].self, forKey: .screenshotPaths)) ?? []
        )
    }
}

/// Artwork RomM scrapes beside a ROM when `scan.media` asks for it: the
/// gameplay clip, the 16:9 bezel drawn around the running game, the title
/// screen, the 3D box render, and in-game screenshots.
///
/// Paths are normalised to the form the cover paths already use — rooted at
/// RomM's web origin (`/assets/romm/resources/...`) — so every field can be
/// handed to the same artwork loader. RomM serves that tree without
/// authentication, which is what lets a video play straight from its URL.
public struct RomMGameMedia: Equatable, Hashable, Sendable {
    /// Where RomM's web app mounts the scraped-resources tree. Cover paths
    /// arrive already prefixed; the provider `*_path` values do not.
    public static let resourcesRoot = "/assets/romm/resources"

    public let videoPath: String?
    public let bezelPath: String?
    public let titleScreenPath: String?
    public let box3DPath: String?
    public let screenshotPaths: [String]

    public static let none = RomMGameMedia(
        videoPath: nil, bezelPath: nil, titleScreenPath: nil, box3DPath: nil, screenshotPaths: []
    )

    public init(
        videoPath: String?,
        bezelPath: String?,
        titleScreenPath: String?,
        box3DPath: String?,
        screenshotPaths: [String]
    ) {
        self.videoPath = Self.resourcePath(videoPath)
        self.bezelPath = Self.resourcePath(bezelPath)
        self.titleScreenPath = Self.resourcePath(titleScreenPath)
        self.box3DPath = Self.resourcePath(box3DPath)
        self.screenshotPaths = screenshotPaths.compactMap(Self.resourcePath)
    }

    /// The title screen when RomM has one, else the first screenshot: the one
    /// still image that best stands in for "what this game looks like".
    public var stillPath: String? { titleScreenPath ?? screenshotPaths.first }

    /// The images worth showing as a strip on a detail screen, title screen
    /// first, without repeating the cover.
    public var screenPaths: [String] {
        var paths: [String] = []
        if let titleScreenPath { paths.append(titleScreenPath) }
        for path in screenshotPaths where !paths.contains(path) { paths.append(path) }
        return paths
    }

    /// Roots a provider path at the resources tree. Absolute URLs and paths
    /// that are already origin-rooted pass through untouched; blank values
    /// become nil so "scraped nothing" reads the same as "field absent".
    static func resourcePath(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if raw.hasPrefix("/") { return raw }
        if let url = URL(string: raw), url.scheme != nil { return raw }
        return "\(resourcesRoot)/\(raw)"
    }
}

public struct RomMGameFile: Identifiable, Equatable, Hashable, Sendable, Decodable {
    public let id: Int
    public let fileName: String
    public let isTopLevel: Bool

    private enum CodingKeys: String, CodingKey {
        case id
        case fileName = "file_name"
        case isTopLevel = "is_top_level"
    }
}

public struct RomMGamePage: Equatable, Sendable, Decodable {
    public let items: [RomMGame]
    /// How many ROMs match the query, or nil when the count was skipped.
    ///
    /// RomM 5.2 made this nullable so `with_total=false` can avoid the COUNT
    /// query behind a page. Callers must treat a missing total as "unknown"
    /// rather than as zero or as the end of the results.
    public let total: Int?
    public let limit: Int
    public let offset: Int
}

/// A battery/SRAM save record from RomM's `/api/saves`. RomM keys saves on the
/// parent ROM (`rom_id`, i.e. `RomMGame.id`), not the individual rom-file id.
/// Only the fields this app relies on are modeled; fields absent on older RomM
/// 5.x builds decode as nil/empty rather than failing the whole response.
public struct RomMSave: Identifiable, Equatable, Sendable, Decodable {
    public let id: Int
    public let romID: Int
    public let fileName: String
    public let fileSizeBytes: Int
    public let downloadPath: String?
    /// Free-form emulator tag RomM stores alongside the save. For cross-device
    /// round-trips with the RomM web app this should match RomM's EmulatorJS
    /// core name, but the server does not enforce any particular value.
    public let emulator: String?
    /// Present on RomM builds that hash save contents; used for conflict
    /// detection. Nil when the server does not report it.
    public let contentHash: String?
    public let slot: String?
    public let createdAt: String
    public let updatedAt: String

    private enum CodingKeys: String, CodingKey {
        case id, emulator
        case romID = "rom_id"
        case fileName = "file_name"
        case fileSizeBytes = "file_size_bytes"
        case downloadPath = "download_path"
        case contentHash = "content_hash"
        case slot
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        romID = try container.decode(Int.self, forKey: .romID)
        fileName = try container.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        fileSizeBytes = try container.decodeIfPresent(Int.self, forKey: .fileSizeBytes) ?? 0
        downloadPath = try container.decodeIfPresent(String.self, forKey: .downloadPath)
        emulator = try container.decodeIfPresent(String.self, forKey: .emulator)
        contentHash = try container.decodeIfPresent(String.self, forKey: .contentHash)
        slot = try container.decodeIfPresent(String.self, forKey: .slot)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
    }

    public init(
        id: Int,
        romID: Int,
        fileName: String,
        fileSizeBytes: Int,
        downloadPath: String?,
        emulator: String?,
        contentHash: String?,
        slot: String? = nil,
        createdAt: String,
        updatedAt: String
    ) {
        self.id = id
        self.romID = romID
        self.fileName = fileName
        self.fileSizeBytes = fileSizeBytes
        self.downloadPath = downloadPath
        self.emulator = emulator
        self.contentHash = contentHash
        self.slot = slot
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// The common shape shared by RomM save and state records that pull-selection
/// needs, so the "which one to pull" rule is written once for both.
public protocol RomMAssetRecord {
    var updatedAt: String { get }
    var emulator: String? { get }
}

extension RomMSave: RomMAssetRecord {}

/// A save-state (full serialized snapshot) record from RomM's `/api/states`.
/// Structurally the same as a save; kept distinct because states are a
/// different asset (core-specific snapshots, not the game's own battery memory).
public struct RomMState: Identifiable, Equatable, Sendable, Decodable, RomMAssetRecord {
    public let id: Int
    public let romID: Int
    public let fileName: String
    public let fileSizeBytes: Int
    public let downloadPath: String?
    public let emulator: String?
    public let createdAt: String
    public let updatedAt: String
    /// The screenshot RomM stored beside the state, when one was uploaded;
    /// the same `download_path` form as covers, for the artwork loader.
    public let screenshotPath: String?

    private enum CodingKeys: String, CodingKey {
        case id, emulator, screenshot
        case romID = "rom_id"
        case fileName = "file_name"
        case fileSizeBytes = "file_size_bytes"
        case downloadPath = "download_path"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    private struct Screenshot: Decodable {
        let downloadPath: String?
        private enum CodingKeys: String, CodingKey { case downloadPath = "download_path" }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        romID = try container.decode(Int.self, forKey: .romID)
        fileName = try container.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        fileSizeBytes = try container.decodeIfPresent(Int.self, forKey: .fileSizeBytes) ?? 0
        downloadPath = try container.decodeIfPresent(String.self, forKey: .downloadPath)
        emulator = try container.decodeIfPresent(String.self, forKey: .emulator)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        screenshotPath = (try? container.decodeIfPresent(Screenshot.self, forKey: .screenshot))??.downloadPath
    }

    public init(
        id: Int,
        romID: Int,
        fileName: String,
        fileSizeBytes: Int,
        downloadPath: String?,
        emulator: String?,
        createdAt: String,
        updatedAt: String,
        screenshotPath: String? = nil
    ) {
        self.id = id
        self.romID = romID
        self.fileName = fileName
        self.fileSizeBytes = fileSizeBytes
        self.downloadPath = downloadPath
        self.emulator = emulator
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.screenshotPath = screenshotPath
    }
}

public struct RomMGameQuery: Equatable, Sendable {
    public var searchTerm: String?
    public var platformIDs: [Int]
    public var collectionID: Int?
    public var favorite: Bool?
    public var lastPlayed: Bool?
    /// Only games RomM holds at least one save state for (`has_states`).
    public var hasStates: Bool?
    public var orderBy: String
    public var orderDirection: String
    public var limit: Int
    public var offset: Int
    /// Whether the response should carry the total match count.
    ///
    /// Only honoured by servers with `RomMServerCapability.optionalRomTotal`;
    /// the parameter is omitted entirely otherwise, so an older server is never
    /// sent a flag it does not know. Setting it false leaves
    /// `RomMGamePage.total` nil, so callers that page must terminate on a short
    /// page rather than on a count.
    public var includeTotal: Bool

    public init(
        searchTerm: String? = nil,
        platformIDs: [Int] = [],
        collectionID: Int? = nil,
        favorite: Bool? = nil,
        lastPlayed: Bool? = nil,
        hasStates: Bool? = nil,
        orderBy: String = "name",
        orderDirection: String = "asc",
        limit: Int = 40,
        offset: Int = 0,
        includeTotal: Bool = true
    ) {
        self.searchTerm = searchTerm
        self.platformIDs = platformIDs
        self.collectionID = collectionID
        self.favorite = favorite
        self.lastPlayed = lastPlayed
        self.hasStates = hasStates
        self.orderBy = orderBy
        self.orderDirection = orderDirection
        self.limit = limit
        self.offset = offset
        self.includeTotal = includeTotal
    }
}

public protocol RomMLibraryServing: Sendable {
    func platforms(origin: ServerOrigin, accessToken: String) async throws -> [RomMPlatform]
    func collections(origin: ServerOrigin, accessToken: String) async throws -> [RomMCollection]
    func games(origin: ServerOrigin, accessToken: String, query: RomMGameQuery) async throws -> RomMGamePage
    func game(origin: ServerOrigin, accessToken: String, id: Int) async throws -> RomMGame
    func randomGame(
        origin: ServerOrigin,
        accessToken: String,
        platformIDs: [Int],
        collectionID: Int?
    ) async throws -> RomMGame?
    func downloadROMFile(
        origin: ServerOrigin,
        accessToken: String,
        file: RomMGameFile,
        to destination: URL,
        progress: @escaping @Sendable (RomMDownloadProgress) -> Void
    ) async throws
    func downloadFirmware(
        origin: ServerOrigin,
        accessToken: String,
        firmware: RomMFirmware,
        to destination: URL
    ) async throws
    func artwork(origin: ServerOrigin, accessToken: String, path: String) async throws -> Data
    func updateLastPlayed(origin: ServerOrigin, accessToken: String, romID: Int) async throws
    func removeLastPlayed(origin: ServerOrigin, accessToken: String, romID: Int) async throws
    func updateUserProperties(origin: ServerOrigin, accessToken: String, romID: Int, properties: RomMGameUserProperties) async throws
    func createFavoritesCollection(origin: ServerOrigin, accessToken: String) async throws -> RomMCollection
    func addROM(origin: ServerOrigin, accessToken: String, romID: Int, toCollectionID collectionID: Int) async throws -> RomMCollection
    func removeROM(origin: ServerOrigin, accessToken: String, romID: Int, fromCollectionID collectionID: Int) async throws -> RomMCollection
}

public struct RomMPlaySession: Equatable, Sendable, Codable {
    public let romID: Int
    public let saveSlot: String?
    public let startTime: Date
    public let endTime: Date
    public let durationMS: Int

    public init(romID: Int, saveSlot: String? = "autosave", startTime: Date, endTime: Date, durationMS: Int) {
        self.romID = romID
        self.saveSlot = saveSlot
        self.startTime = startTime
        self.endTime = endTime
        self.durationMS = max(0, durationMS)
    }

    private enum CodingKeys: String, CodingKey {
        case romID = "rom_id"
        case saveSlot = "save_slot"
        case startTime = "start_time"
        case endTime = "end_time"
        case durationMS = "duration_ms"
    }
}

public protocol RomMPlaySessionSyncing: Sendable {
    func uploadPlaySessions(origin: ServerOrigin, accessToken: String, deviceID: String, sessions: [RomMPlaySession]) async throws
}

public struct RomMClientSaveState: Equatable, Sendable, Codable {
    public let romID: Int
    public let fileName: String
    public let slot: String?
    public let emulator: String?
    public let contentHash: String?
    public let updatedAt: Date
    public let fileSizeBytes: Int

    public init(romID: Int, fileName: String, slot: String?, emulator: String?, data: Data, updatedAt: Date) {
        self.romID = romID
        self.fileName = fileName
        self.slot = slot
        self.emulator = emulator
        contentHash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        self.updatedAt = updatedAt
        fileSizeBytes = data.count
    }

    private enum CodingKeys: String, CodingKey {
        case romID = "rom_id"
        case fileName = "file_name"
        case slot, emulator
        case contentHash = "content_hash"
        case updatedAt = "updated_at"
        case fileSizeBytes = "file_size_bytes"
    }
}

public struct RomMSyncOperation: Equatable, Sendable, Decodable {
    /// What RomM asks the device to do with one save during `/sync/negotiate`.
    ///
    /// The set is not closed: RomM 5.4 added `delete` to a response that had
    /// carried four actions since 5.0, and a strict enum turned that one new
    /// word into a decode failure for the whole negotiation — every save on
    /// the device stopped syncing because of one slot. An action this build
    /// does not know therefore decodes as ``unsupported`` and is skipped on
    /// its own, leaving the rest of the plan usable.
    public enum Action: String, Decodable, Sendable {
        case upload, download, conflict
        case noOp = "no_op"
        /// RomM 5.4+: the slot this device still holds was emptied on the
        /// server (the save was deleted there after the device last wrote it).
        /// There is no server save to fetch; `save_id` is null.
        case delete
        /// An action added by a RomM release newer than this build.
        case unsupported

        public init(from decoder: any Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = Action(rawValue: raw) ?? .unsupported
        }
    }
    public let action: Action
    public let romID: Int
    public let saveID: Int?
    public let fileName: String
    public let slot: String?
    public let emulator: String?
    public let reason: String
    public let serverUpdatedAt: Date?
    public let serverContentHash: String?

    private enum CodingKeys: String, CodingKey {
        case action
        case romID = "rom_id"
        case saveID = "save_id"
        case fileName = "file_name"
        case slot, emulator, reason
        case serverUpdatedAt = "server_updated_at"
        case serverContentHash = "server_content_hash"
    }
}

public struct RomMSyncNegotiation: Equatable, Sendable, Decodable {
    public let sessionID: Int
    public let operations: [RomMSyncOperation]
    private enum CodingKeys: String, CodingKey { case sessionID = "session_id"; case operations }
}

public protocol RomMDeviceSaveSyncing: Sendable {
    func negotiate(origin: ServerOrigin, accessToken: String, deviceID: String, saves: [RomMClientSaveState]) async throws -> RomMSyncNegotiation
    func completeSync(origin: ServerOrigin, accessToken: String, sessionID: Int, completed: Int, failed: Int) async throws
    func confirmSaveDownload(origin: ServerOrigin, accessToken: String, saveID: Int, deviceID: String) async throws
}

/// Pure, filesystem-free decision rules for battery-save sync. Kept separate
/// from the coordinator's I/O so the choices (which remote save to pull, which
/// bytes to stage, whether to re-upload) are deterministic and unit-testable.
public enum BatterySaveSync {
    /// The remote asset to pull for a ROM: prefer one tagged with this emulator,
    /// else the most recently updated. Returns nil when there are none. Works for
    /// both saves and states — for states this is the "resume from latest" pick.
    public static func remoteToPull<T: RomMAssetRecord>(from assets: [T], emulatorTag: String) -> T? {
        let byRecency = assets.sorted { $0.updatedAt > $1.updatedAt }
        return byRecency.first { $0.emulator == emulatorTag } ?? byRecency.first
    }

    /// Which bytes to stage into the core at launch. A local staging file that
    /// survived a previous session is unsynced and precious, so it wins over the
    /// remote copy; otherwise the remote bytes (if any) are used.
    public static func bytesToStage(localStaged: Data?, remote: Data?) -> Data? {
        localStaged ?? remote
    }

    /// The file a ROM's battery save is staged under: `<emulator>-romm-<id>.srm`.
    ///
    /// The tag is not always this app's own core name. A sync negotiation
    /// names saves written by other devices, and their `emulator` value is
    /// whatever that client sent RomM, so it is reduced to something that can
    /// only ever be one path component: separators and control characters
    /// become `-`, and the length is bounded so the name stays a legal one.
    /// A leading dot goes too — the pending-save scan skips hidden files, so
    /// a save staged under one would never be uploaded or cleaned up.
    public static func stagingFileName(emulatorTag: String, romID: Int) -> String {
        var cleaned = String(String.UnicodeScalarView(emulatorTag.unicodeScalars.prefix(64).map { scalar in
            scalar == "/" || scalar == "\\" || scalar == ":" || scalar.value < 0x20 || scalar.value == 0x7F
                ? "-" : scalar
        }))
        if cleaned.hasPrefix(".") { cleaned = "-" + cleaned.dropFirst() }
        return "\(cleaned.isEmpty ? "unknown" : cleaned)-romm-\(romID).srm"
    }

    /// Whether the current SRAM must be uploaded on exit. Skips empty SRAM and
    /// the case where nothing changed since what was staged at launch.
    public static func needsUpload(current: Data?, stagedAtLaunch: Data?, pendingAtLaunch: Bool = false) -> Bool {
        guard let current, !current.isEmpty else { return false }
        return pendingAtLaunch || current != stagedAtLaunch
    }
}

/// Pure selection rules for choosing the save-state snapshot offered when a
/// game launches. The local save point is written before its asynchronous RomM
/// upload starts, so it must remain eligible while that upload is pending or
/// has failed. A genuinely newer RomM state still wins for cross-device play.
public enum SaveStateResumeSync {
    public enum Choice: Equatable, Sendable {
        case local
        case remote
        case none
    }

    public static func choice(localModifiedAt: Date?, remoteUpdatedAt: Date?) -> Choice {
        switch (localModifiedAt, remoteUpdatedAt) {
        case (nil, nil):
            .none
        case (.some, nil):
            .local
        case (nil, .some):
            .remote
        case let (.some(local), .some(remote)):
            local >= remote ? .local : .remote
        }
    }
}

public protocol RomMSaveSyncing: Sendable {
    /// Lists the battery saves RomM holds for a parent ROM (`RomMGame.id`).
    func listSaves(origin: ServerOrigin, accessToken: String, romID: Int) async throws -> [RomMSave]
    /// Downloads the raw bytes of a save via `/api/saves/{id}/content`.
    func downloadSave(origin: ServerOrigin, accessToken: String, saveID: Int, deviceID: String?, sessionID: Int?) async throws -> Data
    /// Uploads battery-save bytes for a ROM. `emulator` is the free-form tag
    /// stored alongside the save; `overwrite` replaces an existing matching
    /// save server-side instead of creating a duplicate. Returns the created
    /// or updated save record.
    func uploadSave(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        emulator: String?,
        fileName: String,
        data: Data,
        overwrite: Bool,
        slot: String?,
        deviceID: String?,
        sessionID: Int?,
        screenshot: Data?
    ) async throws -> RomMSave
}

public protocol RomMStateSyncing: Sendable {
    /// Lists the save-state snapshots RomM holds for a parent ROM.
    func listStates(origin: ServerOrigin, accessToken: String, romID: Int) async throws -> [RomMState]
    /// Downloads the raw snapshot bytes of a state via `/api/states/{id}/content`.
    func downloadState(origin: ServerOrigin, accessToken: String, stateID: Int) async throws -> Data
    /// Replaces the snapshot (and screenshot) of an existing state in place,
    /// via `PUT /api/states/{id}`. This is how a slot is overwritten and how
    /// the auto-save slot stays one record instead of one per exit.
    func updateState(
        origin: ServerOrigin,
        accessToken: String,
        stateID: Int,
        data: Data,
        fileName: String,
        screenshot: Data?
    ) async throws -> RomMState
    /// Uploads a new save-state snapshot for a ROM. Unlike battery saves, states
    /// accumulate on the server (each save point is a new snapshot), so there is
    /// no overwrite flag. Returns the created state record.
    func uploadState(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        emulator: String?,
        fileName: String,
        data: Data,
        screenshot: Data?
    ) async throws -> RomMState
}

public extension RomMSaveSyncing {
    func downloadSave(origin: ServerOrigin, accessToken: String, saveID: Int) async throws -> Data {
        try await downloadSave(origin: origin, accessToken: accessToken, saveID: saveID, deviceID: nil, sessionID: nil)
    }

    func uploadSave(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        emulator: String?,
        fileName: String,
        data: Data,
        overwrite: Bool
    ) async throws -> RomMSave {
        try await uploadSave(
            origin: origin, accessToken: accessToken, romID: romID,
            emulator: emulator, fileName: fileName, data: data,
            overwrite: overwrite, slot: nil, deviceID: nil, sessionID: nil, screenshot: nil
        )
    }
}

public extension RomMStateSyncing {
    func uploadState(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        emulator: String?,
        fileName: String,
        data: Data
    ) async throws -> RomMState {
        try await uploadState(
            origin: origin, accessToken: accessToken, romID: romID,
            emulator: emulator, fileName: fileName, data: data, screenshot: nil
        )
    }
}

public protocol DNSSearchDomainProviding: Sendable {
    func searchDomains() -> [String]
}

public struct SystemDNSSearchDomainProvider: DNSSearchDomainProviding {
    public init() {}

    public func searchDomains() -> [String] {
        (0..<6).compactMap { index in
            var buffer = [CChar](repeating: 0, count: 256)
            let length = channel3_copy_dns_search_domain(index, &buffer, buffer.count)
            guard length > 0 else { return nil }
            let bytes = buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }
            return String(decoding: bytes, as: UTF8.self)
        }
    }
}

public protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)

    /// Streams a response body straight to `destination` instead of buffering it
    /// in memory. ROM downloads are the one request in this client whose body is
    /// unbounded — a CD-based title is hundreds of megabytes, which an Apple TV
    /// cannot afford to hold in RAM.
    ///
    /// The contract, which `RomMServerClient` relies on to resume a transfer
    /// that a dropped connection cut short:
    ///
    /// - A `206 Partial Content` response **appends** to whatever `destination`
    ///   already holds: the caller sent a `Range` header continuing its own
    ///   partial file. Any other 2xx status **replaces** the file, so a server
    ///   that ignores the range and sends everything still lands correctly.
    /// - `progress` reports the destination's byte count so far and the
    ///   expected final size (the `Content-Range` total, or the appended offset
    ///   plus `Content-Length`), or nil when the server sent neither.
    /// - When the transfer fails partway, the bytes already written **stay on
    ///   disk** so the caller can ask for the rest; the thrown error says why it
    ///   stopped.
    /// - On a non-success status the body is a small JSON error rather than
    ///   content, so it is returned in memory and `destination` is left
    ///   untouched. A `nil` error body means the transfer succeeded.
    func download(
        _ request: URLRequest,
        to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws -> (HTTPURLResponse, Data?)
}

public extension HTTPTransport {
    /// Buffering fallback so a transport only has to implement `data(for:)`.
    /// Correct but memory-hungry, and it can only report completion; the
    /// URLSession transport overrides it with a true streaming implementation.
    func download(
        _ request: URLRequest,
        to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws -> (HTTPURLResponse, Data?) {
        let (data, response) = try await data(for: request)
        guard (200...299).contains(response.statusCode) else { return (response, data) }
        if response.statusCode == 206, let handle = try? FileHandle(forWritingTo: destination) {
            defer { try? handle.close() }
            let offset = try handle.seekToEnd()
            try handle.write(contentsOf: data)
            let size = Int64(offset) + Int64(data.count)
            progress(size, size)
        } else {
            try data.write(to: destination, options: .atomic)
            progress(Int64(data.count), Int64(data.count))
        }
        return (response, nil)
    }
}

public struct URLSessionHTTPTransport: HTTPTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw RomMServerError.invalidResponse
        }
        return (data, httpResponse)
    }

    /// A data task with a streaming delegate rather than a
    /// `URLSessionDownloadTask`: the download task hands over its temporary
    /// file only on success and discards it on failure, which is exactly the
    /// case where the bytes already received are worth keeping. Writing the
    /// chunks ourselves keeps them, and lets a `206` append to the partial
    /// file in place.
    public func download(
        _ request: URLRequest,
        to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws -> (HTTPURLResponse, Data?) {
        let writer = StreamingFileWriter(destination: destination, progress: progress)
        let task = downloadSession.dataTask(with: request)
        task.delegate = writer
        do {
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    writer.begin(continuation)
                    task.resume()
                }
            } onCancel: {
                task.cancel()
            }
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw error
        }
    }

    /// `URLSession.shared` does not deliver per-task delegate callbacks, so a
    /// shared-session transport would report no progress at all until the whole
    /// file had landed — which is precisely the wait this progress exists to
    /// explain. Downloads therefore run on a dedicated session unless the caller
    /// injected one of their own.
    private var downloadSession: URLSession {
        session === URLSession.shared ? Self.defaultDownloadSession : session
    }

    private static let defaultDownloadSession = URLSession(configuration: .default)
}

/// Writes a data task's body to a file as it arrives and settles the awaiting
/// continuation when the task completes. URLSession serialises a task's
/// delegate callbacks, so the mutable state below is only ever touched from
/// that one queue; the lock guards the continuation hand-off from the caller.
private final class StreamingFileWriter: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let destination: URL
    private let progress: @Sendable (Int64, Int64?) -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<(HTTPURLResponse, Data?), Error>?
    private var response: HTTPURLResponse?
    private var handle: FileHandle?
    private var errorBody = Data()
    private var written: Int64 = 0
    private var expected: Int64?
    private var writeFailure: Error?

    init(destination: URL, progress: @escaping @Sendable (Int64, Int64?) -> Void) {
        self.destination = destination
        self.progress = progress
    }

    func begin(_ continuation: CheckedContinuation<(HTTPURLResponse, Data?), Error>) {
        lock.lock()
        self.continuation = continuation
        lock.unlock()
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        guard let http = response as? HTTPURLResponse else {
            writeFailure = RomMServerError.invalidResponse
            completionHandler(.cancel)
            return
        }
        self.response = http
        guard (200...299).contains(http.statusCode) else {
            // An error payload: collect it in memory, never on disk.
            completionHandler(.allow)
            return
        }
        do {
            let fileManager = FileManager.default
            let existing = Self.fileSize(at: destination)
            if http.statusCode == 206 {
                // The server must be continuing from exactly where the file ends;
                // anything else cannot be spliced into a correct ROM.
                if let start = Self.rangeStart(of: http), start != existing {
                    throw RomMServerError.invalidResponse
                }
                if existing == 0 {
                    _ = fileManager.createFile(atPath: destination.path, contents: nil)
                }
                let fileHandle = try FileHandle(forWritingTo: destination)
                written = Int64(try fileHandle.seekToEnd())
                handle = fileHandle
            } else {
                _ = fileManager.createFile(atPath: destination.path, contents: nil)
                handle = try FileHandle(forWritingTo: destination)
                written = 0
            }
            expected = Self.expectedFinalSize(of: http, offset: written)
            completionHandler(.allow)
        } catch {
            writeFailure = error
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let handle else {
            errorBody.append(data)
            return
        }
        do {
            try handle.write(contentsOf: data)
            written += Int64(data.count)
            progress(written, expected)
        } catch {
            writeFailure = error
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        try? handle?.close()
        handle = nil
        lock.lock()
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        guard let continuation else { return }
        if let writeFailure {
            continuation.resume(throwing: writeFailure)
        } else if let error {
            continuation.resume(throwing: error)
        } else if let response {
            let succeeded = (200...299).contains(response.statusCode)
            continuation.resume(returning: (response, succeeded ? nil : errorBody))
        } else {
            continuation.resume(throwing: RomMServerError.invalidResponse)
        }
    }

    private static func fileSize(at url: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? NSNumber)?.int64Value ?? 0
    }

    /// `Content-Range: bytes 4096-8191/8192` → 4096.
    static func rangeStart(of response: HTTPURLResponse) -> Int64? {
        guard let value = response.value(forHTTPHeaderField: "Content-Range"),
              let unit = value.range(of: "bytes ") else { return nil }
        let span = value[unit.upperBound...]
        guard let dash = span.firstIndex(of: "-") else { return nil }
        return Int64(span[..<dash].trimmingCharacters(in: .whitespaces))
    }

    /// The size the file will have when this response has been written in full:
    /// the `Content-Range` total when the server states it, otherwise the bytes
    /// already in the file plus this body's `Content-Length`. Nil for a chunked
    /// body of unknown length.
    static func expectedFinalSize(of response: HTTPURLResponse, offset: Int64) -> Int64? {
        if let value = response.value(forHTTPHeaderField: "Content-Range"),
           let slash = value.lastIndex(of: "/"),
           let total = Int64(value[value.index(after: slash)...].trimmingCharacters(in: .whitespaces)) {
            return total
        }
        if response.expectedContentLength >= 0 {
            return offset + response.expectedContentLength
        }
        return nil
    }
}

/// Where a streamed transfer stands, in bytes rather than a bare fraction, so a
/// screen can say "3.2 MB of 8.4 MB" and tell a stalled connection from a slow
/// one.
public struct RomMDownloadProgress: Equatable, Sendable {
    public var bytesReceived: Int64
    /// The final size once the server has stated it (`Content-Length` or a
    /// `Content-Range` total); nil while it is unknown.
    public var totalBytes: Int64?
    /// 1 for the first request. Anything higher means the connection dropped
    /// and this is a resumed attempt continuing from `bytesReceived`.
    public var attempt: Int

    public init(bytesReceived: Int64, totalBytes: Int64?, attempt: Int = 1) {
        self.bytesReceived = bytesReceived
        self.totalBytes = totalBytes
        self.attempt = attempt
    }

    /// 0...1 when the total is known, nil otherwise (draw an indeterminate bar).
    public var fraction: Double? {
        guard let totalBytes, totalBytes > 0 else { return nil }
        return min(1, Double(bytesReceived) / Double(totalBytes))
    }

    public var isComplete: Bool {
        guard let totalBytes else { return false }
        return bytesReceived >= totalBytes
    }

    public var isResumed: Bool { attempt > 1 }
}

/// How a content download rides out a dropped or black-holed connection.
///
/// The App Review server sits behind a relay that drops out for a minute or
/// three several times a day; a reviewer who pressed Play in one of those
/// windows watched a progress bar sit still until the request timed out.
/// Retrying with a `Range` request from the bytes already on disk turns that
/// into a visible pause that recovers on its own.
public struct RomMDownloadRetryPolicy: Equatable, Sendable {
    /// Seconds without a single byte before one attempt is abandoned. This is
    /// the request's idle timeout, not a ceiling on the whole transfer: a slow
    /// download that keeps delivering bytes never trips it.
    public var idleTimeout: TimeInterval
    /// Consecutive attempts that may end without adding a byte before the
    /// download fails. An attempt that made progress resets the count.
    public var attemptsWithoutProgress: Int
    /// Pause before each retry, indexed by consecutive attempts without
    /// progress; the last entry repeats.
    public var backoff: [TimeInterval]
    /// Ceiling on attempts of any kind, so a connection that trickles a few
    /// bytes per attempt cannot loop forever.
    public var maximumAttempts: Int

    public init(
        idleTimeout: TimeInterval,
        attemptsWithoutProgress: Int,
        backoff: [TimeInterval],
        maximumAttempts: Int
    ) {
        self.idleTimeout = idleTimeout
        self.attemptsWithoutProgress = max(1, attemptsWithoutProgress)
        self.backoff = backoff
        self.maximumAttempts = max(1, maximumAttempts)
    }

    /// Six attempts of at most 20 idle seconds each with 1/2/4/8/8-second
    /// pauses between them: about two and a half minutes of "Waiting for the
    /// server…" before the user is asked to try again, which covers the relay
    /// dropouts measured against the review server.
    public static let standard = RomMDownloadRetryPolicy(
        idleTimeout: 20,
        attemptsWithoutProgress: 6,
        backoff: [1, 2, 4, 8],
        maximumAttempts: 20
    )

    /// One attempt, no retry — the pre-build-52 behaviour, kept for tests.
    public static let none = RomMDownloadRetryPolicy(
        idleTimeout: 60,
        attemptsWithoutProgress: 1,
        backoff: [],
        maximumAttempts: 1
    )

    /// The pause before the retry that follows `consecutiveFailures` attempts
    /// without progress.
    public func delay(afterConsecutiveFailures consecutiveFailures: Int) -> TimeInterval {
        guard !backoff.isEmpty else { return 0 }
        return backoff[min(max(consecutiveFailures, 1), backoff.count) - 1]
    }
}

public struct RomMServerClient: RomMServerValidating, Sendable {
    private let transport: any HTTPTransport
    private let requestTimeout: TimeInterval
    private let downloadRetryPolicy: RomMDownloadRetryPolicy
    private let sleep: @Sendable (TimeInterval) async throws -> Void

    /// - Parameters:
    ///   - requestTimeout: idle timeout for the JSON API calls.
    ///   - downloadRetryPolicy: how ROM and firmware transfers recover from a
    ///     dropped connection; see `RomMDownloadRetryPolicy`.
    ///   - sleep: the pause between retries, injectable so tests need not wait.
    public init(
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        requestTimeout: TimeInterval = 15,
        downloadRetryPolicy: RomMDownloadRetryPolicy = .standard,
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { seconds in
            try await Task.sleep(for: .seconds(seconds))
        }
    ) {
        self.transport = transport
        self.requestTimeout = requestTimeout
        self.downloadRetryPolicy = downloadRetryPolicy
        self.sleep = sleep
    }

    public func validate(origin: ServerOrigin) async throws -> RomMHeartbeat {
        var request = URLRequest(url: origin.heartbeatURL)
        request.httpMethod = "GET"
        request.timeoutInterval = requestTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.data(for: request)
        } catch let error as RomMServerError {
            throw error
        } catch {
            throw RomMServerError.connection(ServerConnectionFailure(origin: origin, error: error))
        }

        guard response.statusCode == 200 else {
            throw RomMServerError.httpStatus(response.statusCode)
        }

        let payload: HeartbeatPayload
        do {
            payload = try JSONDecoder().decode(HeartbeatPayload.self, from: data)
        } catch {
            throw RomMServerError.notRomM
        }

        guard let version = RomMServerVersion(parsing: payload.system.version) else {
            throw RomMServerError.invalidVersion(payload.system.version)
        }
        guard version.major == 5 else {
            throw RomMServerError.unsupportedVersion(payload.system.version)
        }

        return RomMHeartbeat(
            origin: origin,
            version: payload.system.version,
            setupRequired: payload.system.showSetupWizard
        )
    }
}

public struct RomMServerDiscovery: RomMServerDiscovering, Sendable {
    private let validator: any RomMServerValidating
    private let searchDomainProvider: any DNSSearchDomainProviding
    private let explicitCandidates: [ServerOrigin]?

    public init(
        validator: any RomMServerValidating = RomMServerClient(requestTimeout: 3),
        searchDomainProvider: any DNSSearchDomainProviding = SystemDNSSearchDomainProvider()
    ) {
        self.validator = validator
        self.searchDomainProvider = searchDomainProvider
        explicitCandidates = nil
    }

    public init(
        validator: any RomMServerValidating,
        candidates: [ServerOrigin]
    ) {
        self.validator = validator
        searchDomainProvider = EmptySearchDomainProvider()
        explicitCandidates = candidates
    }

    public func discover() async -> RomMHeartbeat? {
        let candidates = explicitCandidates ?? Self.candidates(
            searchDomains: searchDomainProvider.searchDomains()
        )
        return await withTaskGroup(of: CandidateResult.self) { group in
            for (priority, origin) in candidates.enumerated() {
                group.addTask {
                    do {
                        let heartbeat = try await validator.validate(origin: origin)
                        return CandidateResult(priority: priority, heartbeat: heartbeat)
                    } catch {
                        return CandidateResult(priority: priority, heartbeat: nil)
                    }
                }
            }

            var best: CandidateResult?
            for await result in group where result.heartbeat != nil {
                if best == nil || result.priority < best!.priority {
                    best = result
                }
            }
            return best?.heartbeat
        }
    }

    public static func candidates(searchDomains: [String]) -> [ServerOrigin] {
        var values: [String] = []
        for domain in searchDomains {
            let normalized = domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))
            guard !normalized.isEmpty else { continue }
            values.append(contentsOf: [
                "https://romm.\(normalized)",
                "http://romm.\(normalized)",
                "http://romm.\(normalized):8080",
            ])
        }
        values.append(contentsOf: [
            "https://romm.local",
            "http://romm.local",
            "http://romm.local:8080",
            "https://romm",
            "http://romm",
            "http://romm:8080",
        ])

        var seen = Set<ServerOrigin>()
        return values.compactMap { try? ServerOrigin($0) }.filter { seen.insert($0).inserted }
    }
}

private struct EmptySearchDomainProvider: DNSSearchDomainProviding {
    func searchDomains() -> [String] { [] }
}

private struct CandidateResult: Sendable {
    let priority: Int
    let heartbeat: RomMHeartbeat?
}

public enum RomMServerError: Error, Equatable, LocalizedError {
    case invalidResponse
    case connection(ServerConnectionFailure)
    case httpStatus(Int)
    case notRomM
    case invalidVersion(String)
    case unsupportedVersion(String)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: "The server returned an invalid response."
        case let .connection(failure): failure.message
        case let .httpStatus(code): "The server returned HTTP \(code) for /api/heartbeat."
        case .notRomM: "The response did not look like a RomM server."
        case let .invalidVersion(version): "RomM returned an invalid version: \(version)."
        case let .unsupportedVersion(version): "RomM \(version) is not supported. This app requires RomM 5.x."
        }
    }
}

/// Why one address could not be reached, in terms the person who typed it can
/// act on.
///
/// `URLError`'s own text does not survive contact with a home network: a RomM
/// server entered as `192.168.1.50:8090` and tried over HTTPS reports "A TLS
/// error caused the secure connection to fail", which says nothing about the
/// one thing that would fix it. Every message here names the address back and
/// says what to change.
public struct ServerConnectionFailure: Error, Equatable, Sendable {
    public enum Reason: Equatable, Sendable {
        case tls
        case insecureBlocked
        case hostNotFound
        case refused
        case timedOut
        case offline
        case other(String)
    }

    /// The address as typed, without a scheme: "192.168.1.50:8090".
    public let address: String
    /// The scheme of the attempt this failure came from.
    public let isSecure: Bool
    public let reason: Reason
    /// Set when the app probed both schemes for the address, so advice to
    /// "enter it as http://" is not offered for a scheme already tried.
    public var triedBothSchemes: Bool

    public init(address: String, isSecure: Bool, reason: Reason, triedBothSchemes: Bool = false) {
        self.address = address
        self.isSecure = isSecure
        self.reason = reason
        self.triedBothSchemes = triedBothSchemes
    }

    public init(origin: ServerOrigin, error: Error) {
        self.init(
            address: origin.displayAddress,
            isSecure: origin.isSecure,
            reason: Self.reason(for: error)
        )
    }

    public static func reason(for error: Error) -> Reason {
        guard let urlError = error as? URLError else {
            return .other((error as NSError).localizedDescription)
        }
        switch urlError.code {
        case .secureConnectionFailed,
             .serverCertificateUntrusted,
             .serverCertificateHasBadDate,
             .serverCertificateHasUnknownRoot,
             .serverCertificateNotYetValid,
             .clientCertificateRequired,
             .clientCertificateRejected:
            return .tls
        case .appTransportSecurityRequiresSecureConnection:
            return .insecureBlocked
        case .cannotFindHost, .dnsLookupFailed:
            return .hostNotFound
        case .cannotConnectToHost:
            return .refused
        case .timedOut:
            return .timedOut
        case .notConnectedToInternet:
            return .offline
        default:
            return .other(urlError.localizedDescription)
        }
    }

    public var message: String {
        switch reason {
        case .tls where triedBothSchemes:
            return "\(address) refused a secure connection, and plain HTTP did not answer either. Check the port, and whether RomM is behind a reverse proxy."
        case .tls where isSecure:
            return "\(address) refused a secure connection. If RomM there is not set up for HTTPS, enter the address as http://\(address)."
        case .tls:
            return "The secure connection to \(address) failed. Check the server's certificate."
        case .insecureBlocked:
            return "Apple TV blocked a plain HTTP connection to \(address). Use https://\(address), or reach the server by its local network address."
        case .hostNotFound:
            return "Could not find \(address) on this network. Check the spelling, or enter the server's IP address."
        case .refused:
            return "Nothing answered at \(address). Check that RomM is running and that the port is right."
        case .timedOut:
            return "\(address) did not respond. Check that this Apple TV is on the same network as RomM."
        case .offline:
            return "This Apple TV is not connected to a network."
        case let .other(detail):
            return "Could not reach \(address): \(detail)"
        }
    }
}

public extension RomMServerValidating {
    /// Validates ordered candidates for one typed address and returns the
    /// heartbeat of the highest-priority candidate that answers.
    ///
    /// Candidates are probed concurrently: a household where nothing is
    /// listening on the first-choice scheme should wait one timeout, not one
    /// per candidate. When every candidate fails, the most informative failure
    /// is thrown — a server that answered but is not RomM says more than a
    /// connection that never opened.
    func validate(candidates: [ServerOrigin]) async throws -> RomMHeartbeat {
        guard candidates.count > 1 else {
            guard let only = candidates.first else { throw ServerOriginError.empty }
            return try await validate(origin: only)
        }

        let outcomes = await withTaskGroup(of: (priority: Int, result: Result<RomMHeartbeat, Error>).self) { group in
            for (priority, origin) in candidates.enumerated() {
                group.addTask {
                    do {
                        return (priority, .success(try await validate(origin: origin)))
                    } catch {
                        return (priority, .failure(error))
                    }
                }
            }
            var collected: [(priority: Int, result: Result<RomMHeartbeat, Error>)] = []
            for await outcome in group { collected.append(outcome) }
            return collected.sorted { $0.priority < $1.priority }
        }

        for outcome in outcomes {
            if case let .success(heartbeat) = outcome.result { return heartbeat }
        }
        let failures = outcomes.compactMap { outcome -> Error? in
            guard case let .failure(error) = outcome.result else { return nil }
            return error
        }
        throw RomMServerProbe.representativeError(
            from: failures,
            triedBothSchemes: Set(candidates.map(\.isSecure)).count > 1
        )
    }
}

public enum RomMServerProbe {
    /// Picks the failure worth showing from a set of candidate attempts.
    ///
    /// `errors` is in candidate priority order. A candidate that got far enough
    /// to be judged — a response that was not RomM, or a RomM too old — outranks
    /// one whose connection never opened, because it tells the user something
    /// true about the address they typed. Ties go to the earlier candidate.
    public static func representativeError(from errors: [Error], triedBothSchemes: Bool) -> Error {
        let ranked = errors.enumerated().max { left, right in
            let leftRank = rank(left.element)
            let rightRank = rank(right.element)
            if leftRank != rightRank { return leftRank < rightRank }
            return left.offset > right.offset
        }
        guard let best = ranked?.element else {
            return RomMServerError.invalidResponse
        }
        guard triedBothSchemes, case let .connection(failure)? = best as? RomMServerError else {
            return best
        }
        var combined = failure
        combined.triedBothSchemes = true
        return RomMServerError.connection(combined)
    }

    private static func rank(_ error: Error) -> Int {
        switch error as? RomMServerError {
        case .invalidVersion, .unsupportedVersion: 4
        case .notRomM: 3
        case .httpStatus: 2
        case .connection, .invalidResponse: 1
        case .none: 0
        }
    }
}

public enum RomMAPIError: Error, Equatable, LocalizedError {
    case invalidResponse
    case network(String)
    case httpStatus(Int, String?)
    case invalidPayload

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: "RomM returned an invalid response."
        case let .network(message): "Could not reach RomM: \(message)"
        case let .httpStatus(code, detail): detail ?? "RomM returned HTTP \(code)."
        case .invalidPayload: "RomM returned data this app could not read."
        }
    }
}

private struct HeartbeatPayload: Decodable {
    let system: System

    enum CodingKeys: String, CodingKey { case system = "SYSTEM" }

    struct System: Decodable {
        let version: String
        let showSetupWizard: Bool

        enum CodingKeys: String, CodingKey {
            case version = "VERSION"
            case showSetupWizard = "SHOW_SETUP_WIZARD"
        }
    }
}

extension RomMServerClient: RomMDeviceAuthorizing {
    public func beginDeviceAuthorization(
        origin: ServerOrigin,
        clientDeviceIdentifier: String,
        name: String,
        client: String,
        platform: String,
        clientVersion: String,
        requestedScopes: [String]
    ) async throws -> RomMDeviceAuthorization {
        let body = DeviceAuthorizationInitPayload(
            clientDeviceIdentifier: clientDeviceIdentifier,
            name: name,
            client: client,
            platform: platform,
            clientVersion: clientVersion,
            requestedScopes: requestedScopes
        )
        let (data, response) = try await send(
            origin.apiURL(path: "auth/device/init"),
            method: "POST",
            body: try JSONEncoder().encode(body)
        )
        guard response.statusCode == 201 else { throw apiError(response: response, data: data) }
        guard let payload = try? JSONDecoder().decode(DeviceAuthorizationInitResponse.self, from: data) else {
            throw RomMAPIError.invalidPayload
        }
        return RomMDeviceAuthorization(
            deviceCode: payload.deviceCode,
            userCode: payload.userCode,
            verificationURL: origin.webURL(path: payload.verificationPath),
            verificationURLComplete: origin.webURL(path: payload.verificationPathComplete),
            expiresIn: payload.expiresIn,
            interval: payload.interval
        )
    }

    public func pollDeviceAuthorization(
        origin: ServerOrigin,
        deviceCode: String
    ) async throws -> RomMDeviceAuthorizationPoll {
        let body = try JSONEncoder().encode(DeviceAuthorizationTokenPayload(deviceCode: deviceCode))
        let (data, response) = try await send(
            origin.apiURL(path: "auth/device/token"),
            method: "POST",
            body: body
        )
        if response.statusCode == 200 {
            guard let payload = try? JSONDecoder().decode(DeviceAuthorizationTokenResponse.self, from: data) else {
                throw RomMAPIError.invalidPayload
            }
            return .approved(
                RomMAuthenticatedSession(
                    accessToken: payload.accessToken,
                    deviceID: payload.deviceID,
                    scopes: payload.scopes,
                    expiresAt: payload.expiresAt
                )
            )
        }

        let detail = (try? JSONDecoder().decode(APIErrorPayload.self, from: data))?.detail
        switch detail {
        case "authorization_pending": return .pending
        case "slow_down": return .slowDown
        case "access_denied": return .denied
        case "expired_token": return .expired
        default: throw RomMAPIError.httpStatus(response.statusCode, detail)
        }
    }
}

extension RomMServerClient: RomMLibraryServing {
    public func platforms(origin: ServerOrigin, accessToken: String) async throws -> [RomMPlatform] {
        try await authorizedJSON(
            [RomMPlatform].self,
            url: origin.apiURL(path: "platforms"),
            accessToken: accessToken
        )
    }

    public func collections(origin: ServerOrigin, accessToken: String) async throws -> [RomMCollection] {
        try await authorizedJSON(
            [RomMCollection].self,
            url: origin.apiURL(path: "collections"),
            accessToken: accessToken
        )
    }

    public func games(
        origin: ServerOrigin,
        accessToken: String,
        query: RomMGameQuery
    ) async throws -> RomMGamePage {
        var queryItems = [
            URLQueryItem(name: "limit", value: String(query.limit)),
            URLQueryItem(name: "offset", value: String(query.offset)),
            URLQueryItem(name: "order_by", value: query.orderBy),
            URLQueryItem(name: "order_dir", value: query.orderDirection),
            URLQueryItem(name: "with_char_index", value: "false"),
            URLQueryItem(name: "with_filter_values", value: "false"),
            // RomM omits file records unless requested. They are required to
            // identify the actual ROM file and build its content URL.
            URLQueryItem(name: "with_files", value: "true"),
        ]
        if let value = query.searchTerm?.nilIfBlank {
            queryItems.append(URLQueryItem(name: "search_term", value: value))
        }
        if !query.platformIDs.isEmpty {
            queryItems.append(contentsOf: query.platformIDs.map {
                URLQueryItem(name: "platform_ids", value: String($0))
            })
        }
        if let value = query.collectionID {
            queryItems.append(URLQueryItem(name: "collection_id", value: String(value)))
        }
        if let value = query.favorite {
            queryItems.append(URLQueryItem(name: "favorite", value: String(value)))
        }
        if let value = query.lastPlayed {
            queryItems.append(URLQueryItem(name: "last_played", value: String(value)))
        }
        if let value = query.hasStates {
            queryItems.append(URLQueryItem(name: "has_states", value: String(value)))
        }
        // Only sent when skipping the count. RomM defaults to `true`, so
        // omitting the parameter keeps pre-5.2 servers on a request shape they
        // already answer rather than relying on them ignoring an unknown flag.
        if !query.includeTotal {
            queryItems.append(URLQueryItem(name: "with_total", value: "false"))
        }
        return try await authorizedJSON(
            RomMGamePage.self,
            url: origin.apiURL(path: "roms", queryItems: queryItems),
            accessToken: accessToken
        )
    }

    /// Reads one ROM complete with its file records.
    ///
    /// `GET /roms/{id}` answers with RomM's detailed schema, which is what the
    /// launch path needs: the lighter schema behind list and random responses
    /// can arrive without `files`, and a game with no files cannot be launched.
    public func game(origin: ServerOrigin, accessToken: String, id: Int) async throws -> RomMGame {
        try await authorizedJSON(
            RomMGame.self,
            url: origin.apiURL(path: "roms/\(id)"),
            accessToken: accessToken
        )
    }

    /// Picks one ROM at random from an optional platform/collection scope, or
    /// nil when the scope holds none.
    ///
    /// Requires `RomMServerCapability.randomGame`; check before calling, since
    /// an older server misreads the path as `/roms/{rom_id}` and answers 422.
    /// The pick arrives without file records — the endpoint has no `with_files`
    /// parameter — so a caller that intends to launch it must re-read the id
    /// through ``game(origin:accessToken:id:)``.
    public func randomGame(
        origin: ServerOrigin,
        accessToken: String,
        platformIDs: [Int] = [],
        collectionID: Int? = nil
    ) async throws -> RomMGame? {
        var queryItems = platformIDs.map { URLQueryItem(name: "platform_ids", value: String($0)) }
        if let collectionID {
            queryItems.append(URLQueryItem(name: "collection_id", value: String(collectionID)))
        }
        let (data, response) = try await send(
            origin.apiURL(path: "roms/random", queryItems: queryItems),
            method: "GET",
            accessToken: accessToken
        )
        guard response.statusCode == 200 else { throw apiError(response: response, data: data) }
        // An empty scope is answered with a literal `null` body and a 200, so
        // it is a result rather than a decode failure.
        let body = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if body == "null" { return nil }
        guard let game = try? JSONDecoder().decode(RomMGame.self, from: data) else {
            throw RomMAPIError.invalidPayload
        }
        return game
    }

    /// Downloads one image named by the server's library metadata.
    ///
    /// `path` is server-supplied and is usually relative to the paired origin,
    /// but RomM also hands back absolute URLs — a platform's `url_logo` points
    /// at a metadata provider's image host. The bearer token is the paired
    /// server's credential and is sent to that origin only: a request to any
    /// other host goes out with no `Authorization` header, and a URL that is
    /// not HTTP(S) is refused outright.
    public func artwork(origin: ServerOrigin, accessToken: String, path: String) async throws -> Data {
        let absolute = URL(string: path).flatMap { $0.scheme == nil ? nil : $0 }
        if let scheme = absolute?.scheme?.lowercased(), scheme != "https", scheme != "http" {
            throw RomMAPIError.invalidPayload
        }
        let url = absolute ?? origin.webURL(path: path)
        let (data, response) = try await send(
            url,
            method: "GET",
            accessToken: origin.isSameOrigin(as: url) ? accessToken : nil
        )
        guard response.statusCode == 200 else { throw apiError(response: response, data: data) }
        return data
    }

    public func updateLastPlayed(origin: ServerOrigin, accessToken: String, romID: Int) async throws {
        let (data, response) = try await send(
            origin.apiURL(
                path: "roms/\(romID)/props",
                queryItems: [URLQueryItem(name: "update_last_played", value: "true")]
            ),
            method: "PUT",
            body: Data("{}".utf8),
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else {
            throw apiError(response: response, data: data)
        }
    }

    public func removeLastPlayed(origin: ServerOrigin, accessToken: String, romID: Int) async throws {
        let (data, response) = try await send(
            origin.apiURL(
                path: "roms/\(romID)/props",
                queryItems: [URLQueryItem(name: "remove_last_played", value: "true")]
            ),
            method: "PUT",
            body: Data("{}".utf8),
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: data) }
    }

    public func updateUserProperties(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        properties: RomMGameUserProperties
    ) async throws {
        let encoder = JSONEncoder()
        let (data, response) = try await send(
            origin.apiURL(path: "roms/\(romID)/props"),
            method: "PUT",
            body: try encoder.encode(properties),
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: data) }
    }

    public func createFavoritesCollection(origin: ServerOrigin, accessToken: String) async throws -> RomMCollection {
        let body = Data("name=Favorites".utf8)
        let (data, response) = try await send(
            origin.apiURL(path: "collections", queryItems: [URLQueryItem(name: "is_favorite", value: "true")]),
            method: "POST",
            body: body,
            contentType: "application/x-www-form-urlencoded",
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode),
              let collection = try? JSONDecoder().decode(RomMCollection.self, from: data) else {
            throw apiError(response: response, data: data)
        }
        return collection
    }

    public func addROM(origin: ServerOrigin, accessToken: String, romID: Int, toCollectionID collectionID: Int) async throws -> RomMCollection {
        try await mutateCollection(origin: origin, accessToken: accessToken, romID: romID, collectionID: collectionID, method: "POST")
    }

    public func removeROM(origin: ServerOrigin, accessToken: String, romID: Int, fromCollectionID collectionID: Int) async throws -> RomMCollection {
        try await mutateCollection(origin: origin, accessToken: accessToken, romID: romID, collectionID: collectionID, method: "DELETE")
    }

    private func mutateCollection(origin: ServerOrigin, accessToken: String, romID: Int, collectionID: Int, method: String) async throws -> RomMCollection {
        let body = try JSONSerialization.data(withJSONObject: ["rom_ids": [romID]])
        let (data, response) = try await send(
            origin.apiURL(path: "collections/\(collectionID)/roms"),
            method: method,
            body: body,
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode),
              let collection = try? JSONDecoder().decode(RomMCollection.self, from: data) else {
            throw apiError(response: response, data: data)
        }
        return collection
    }

    public func downloadROMFile(
        origin: ServerOrigin,
        accessToken: String,
        file: RomMGameFile,
        to destination: URL,
        progress: @escaping @Sendable (RomMDownloadProgress) -> Void
    ) async throws {
        // A ROM filename is a single path component; allowing a slash here
        // would let a server-provided name alter the API route.
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        let fileName = file.fileName.addingPercentEncoding(withAllowedCharacters: allowed) ?? file.fileName
        try await downloadResumably(
            origin.apiURL(path: "roms/\(file.id)/files/content/\(fileName)"),
            accessToken: accessToken,
            to: destination,
            progress: progress
        )
    }

    /// `GET /api/firmware/{id}/content/{file_name}` — the same endpoint RomM's
    /// web player reads BIOS files from. Needs the `firmware.read` scope; a
    /// device paired before that scope was requested gets a 403 here.
    public func downloadFirmware(
        origin: ServerOrigin,
        accessToken: String,
        firmware: RomMFirmware,
        to destination: URL
    ) async throws {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        let fileName = firmware.fileName.addingPercentEncoding(withAllowedCharacters: allowed) ?? firmware.fileName
        try await downloadResumably(
            origin.apiURL(path: "firmware/\(firmware.id)/content/\(fileName)"),
            accessToken: accessToken,
            to: destination,
            progress: { _ in }
        )
    }

    /// Streams `url` to `destination`, and when the connection drops or goes
    /// quiet, asks for the rest with a `Range` request from the bytes already
    /// on disk, pausing per `downloadRetryPolicy` between attempts.
    ///
    /// Only transport failures are retried. An HTTP error is the server's
    /// answer and is thrown at once, with one exception: `416 Range Not
    /// Satisfiable` after a resume means the partial file no longer matches
    /// what the server has, so the transfer starts over from nothing.
    /// Cancellation is never retried.
    ///
    /// Deliberately not clamped to `requestTimeout`: that budget sizes JSON
    /// API calls, and a multi-hundred-megabyte ROM would abort under it. The
    /// policy's `idleTimeout` is the time between packets, not a total.
    func downloadResumably(
        _ url: URL,
        accessToken: String,
        to destination: URL,
        progress: @escaping @Sendable (RomMDownloadProgress) -> Void
    ) async throws {
        let policy = downloadRetryPolicy
        // A transfer never continues a file it did not write itself.
        try? FileManager.default.removeItem(at: destination)

        var attempt = 0
        var consecutiveFailures = 0
        let knownTotal = LockedValue<Int64?>(nil)
        var lastFailure: Error?
        while attempt < policy.maximumAttempts {
            attempt += 1
            let currentAttempt = attempt
            let offset = Self.fileSize(at: destination)

            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            request.timeoutInterval = policy.idleTimeout
            if offset > 0 {
                request.setValue("bytes=\(offset)-", forHTTPHeaderField: "Range")
            }
            // Tell the screen a resumed attempt is under way before its first
            // byte lands, so the pause reads as "retrying" rather than "stuck".
            progress(RomMDownloadProgress(bytesReceived: offset, totalBytes: knownTotal.value, attempt: currentAttempt))

            let response: HTTPURLResponse
            let errorBody: Data?
            do {
                (response, errorBody) = try await transport.download(request, to: destination) { bytes, total in
                    if let total { knownTotal.value = total }
                    progress(RomMDownloadProgress(bytesReceived: bytes, totalBytes: total, attempt: currentAttempt))
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as RomMAPIError {
                throw error
            } catch {
                if Task.isCancelled { throw CancellationError() }
                lastFailure = error
                let progressed = Self.fileSize(at: destination) > offset
                consecutiveFailures = progressed ? 0 : consecutiveFailures + 1
                let budgetSpent = consecutiveFailures >= policy.attemptsWithoutProgress
                if budgetSpent || attempt >= policy.maximumAttempts {
                    throw RomMAPIError.network(error.localizedDescription)
                }
                try await sleep(policy.delay(afterConsecutiveFailures: consecutiveFailures))
                continue
            }

            if let errorBody {
                if response.statusCode == 416, offset > 0 {
                    try? FileManager.default.removeItem(at: destination)
                    knownTotal.value = nil
                    consecutiveFailures += 1
                    if consecutiveFailures >= policy.attemptsWithoutProgress {
                        throw apiError(response: response, data: errorBody)
                    }
                    continue
                }
                throw apiError(response: response, data: errorBody)
            }

            let size = Self.fileSize(at: destination)
            progress(RomMDownloadProgress(bytesReceived: size, totalBytes: size, attempt: currentAttempt))
            return
        }
        throw RomMAPIError.network(lastFailure?.localizedDescription ?? "The download stopped.")
    }

    private static func fileSize(at url: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? NSNumber)?.int64Value ?? 0
    }
}

/// A value the transport's progress callback can update from its own queue
/// while the retry loop reads it between attempts.
private final class LockedValue<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Value

    init(_ value: Value) {
        storage = value
    }

    var value: Value {
        get { lock.withLock { storage } }
        set { lock.withLock { storage = newValue } }
    }
}

extension RomMServerClient: RomMPlaySessionSyncing {
    public func uploadPlaySessions(
        origin: ServerOrigin,
        accessToken: String,
        deviceID: String,
        sessions: [RomMPlaySession]
    ) async throws {
        guard !sessions.isEmpty else { return }
        struct Payload: Encodable {
            let deviceID: String
            let sessions: [RomMPlaySession]
            enum CodingKeys: String, CodingKey { case deviceID = "device_id"; case sessions }
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let (data, response) = try await send(
            origin.apiURL(path: "play-sessions"),
            method: "POST",
            body: try encoder.encode(Payload(deviceID: deviceID, sessions: Array(sessions.prefix(100)))),
            accessToken: accessToken
        )
        guard response.statusCode == 201 else { throw apiError(response: response, data: data) }
    }
}

extension RomMServerClient: RomMDeviceSaveSyncing {
    public func negotiate(
        origin: ServerOrigin,
        accessToken: String,
        deviceID: String,
        saves: [RomMClientSaveState]
    ) async throws -> RomMSyncNegotiation {
        struct Payload: Encodable {
            let deviceID: String
            let saves: [RomMClientSaveState]
            enum CodingKeys: String, CodingKey { case deviceID = "device_id"; case saves }
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let (data, response) = try await send(
            origin.apiURL(path: "sync/negotiate"),
            method: "POST",
            body: try encoder.encode(Payload(deviceID: deviceID, saves: saves)),
            accessToken: accessToken
        )
        guard response.statusCode == 200 else { throw apiError(response: response, data: data) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = fractional.date(from: value) ?? ISO8601DateFormatter().date(from: value) { return date }
            throw DecodingError.dataCorruptedError(
                in: try decoder.singleValueContainer(),
                debugDescription: "Invalid RomM UTC timestamp"
            )
        }
        guard let negotiation = try? decoder.decode(RomMSyncNegotiation.self, from: data) else { throw RomMAPIError.invalidPayload }
        return negotiation
    }

    public func completeSync(origin: ServerOrigin, accessToken: String, sessionID: Int, completed: Int, failed: Int) async throws {
        let body = try JSONSerialization.data(withJSONObject: [
            "operations_completed": completed,
            "operations_failed": failed,
        ])
        let (data, response) = try await send(
            origin.apiURL(path: "sync/sessions/\(sessionID)/complete"),
            method: "POST",
            body: body,
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: data) }
    }

    public func confirmSaveDownload(origin: ServerOrigin, accessToken: String, saveID: Int, deviceID: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["device_id": deviceID])
        let (data, response) = try await send(
            origin.apiURL(path: "saves/\(saveID)/downloaded"),
            method: "POST",
            body: body,
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: data) }
    }
}

extension RomMServerClient: RomMSaveSyncing {
    public func listSaves(origin: ServerOrigin, accessToken: String, romID: Int) async throws -> [RomMSave] {
        try await authorizedJSON(
            [RomMSave].self,
            url: origin.apiURL(path: "saves", queryItems: [URLQueryItem(name: "rom_id", value: String(romID))]),
            accessToken: accessToken
        )
    }

    public func downloadSave(
        origin: ServerOrigin,
        accessToken: String,
        saveID: Int,
        deviceID: String?,
        sessionID: Int?
    ) async throws -> Data {
        var queryItems = [URLQueryItem(name: "optimistic", value: "false")]
        if let deviceID { queryItems.append(URLQueryItem(name: "device_id", value: deviceID)) }
        if let sessionID { queryItems.append(URLQueryItem(name: "session_id", value: String(sessionID))) }
        let (data, response) = try await send(
            origin.apiURL(path: "saves/\(saveID)/content", queryItems: queryItems),
            method: "GET",
            accessToken: accessToken
        )
        guard response.statusCode == 200 else { throw apiError(response: response, data: data) }
        return data
    }

    public func uploadSave(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        emulator: String?,
        fileName: String,
        data: Data,
        overwrite: Bool,
        slot: String?,
        deviceID: String?,
        sessionID: Int?,
        screenshot: Data?
    ) async throws -> RomMSave {
        // RomM takes rom_id/emulator/overwrite as query params; only the file
        // itself rides in the multipart body, under the field name `saveFile`.
        var queryItems = [
            URLQueryItem(name: "rom_id", value: String(romID)),
            URLQueryItem(name: "overwrite", value: String(overwrite)),
        ]
        if let emulator = emulator?.nilIfBlank {
            queryItems.append(URLQueryItem(name: "emulator", value: emulator))
        }
        if let slot = slot?.nilIfBlank { queryItems.append(URLQueryItem(name: "slot", value: slot)) }
        if let deviceID = deviceID?.nilIfBlank { queryItems.append(URLQueryItem(name: "device_id", value: deviceID)) }
        if let sessionID { queryItems.append(URLQueryItem(name: "session_id", value: String(sessionID))) }
        if slot != nil {
            queryItems.append(URLQueryItem(name: "autocleanup", value: "true"))
            queryItems.append(URLQueryItem(name: "autocleanup_limit", value: "10"))
        }
        let boundary = "channel3.\(UUID().uuidString)"
        let parts = [
            MultipartPart(fieldName: "saveFile", fileName: fileName, contentType: "application/octet-stream", data: data),
            screenshot.map { MultipartPart(fieldName: "screenshotFile", fileName: "\((fileName as NSString).deletingPathExtension).jpg", contentType: "image/jpeg", data: $0) },
        ].compactMap { $0 }
        let (responseData, response) = try await send(
            origin.apiURL(path: "saves", queryItems: queryItems),
            method: "POST",
            body: Self.multipartBody(boundary: boundary, parts: parts),
            contentType: "multipart/form-data; boundary=\(boundary)",
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: responseData) }
        guard let save = try? JSONDecoder().decode(RomMSave.self, from: responseData) else {
            throw RomMAPIError.invalidPayload
        }
        return save
    }

    /// Builds a single-file `multipart/form-data` body. The filename is quoted
    /// into the Content-Disposition header; RomM derives the stored save name
    /// from it, so it should be the ROM's base name plus the save extension.
    static func multipartBody(boundary: String, fieldName: String, fileName: String, fileData: Data) -> Data {
        multipartBody(
            boundary: boundary,
            parts: [MultipartPart(fieldName: fieldName, fileName: fileName, contentType: "application/octet-stream", data: fileData)]
        )
    }

    private static func multipartBody(boundary: String, parts: [MultipartPart]) -> Data {
        var body = Data()
        for part in parts {
            let escapedName = part.fileName.replacingOccurrences(of: "\"", with: "%22")
            body.appendString("--\(boundary)\r\n")
            body.appendString("Content-Disposition: form-data; name=\"\(part.fieldName)\"; filename=\"\(escapedName)\"\r\n")
            body.appendString("Content-Type: \(part.contentType)\r\n\r\n")
            body.append(part.data)
            body.appendString("\r\n")
        }
        body.appendString("--\(boundary)--\r\n")
        return body
    }
}

private struct MultipartPart {
    let fieldName: String
    let fileName: String
    let contentType: String
    let data: Data
}

extension RomMServerClient: RomMStateSyncing {
    public func listStates(origin: ServerOrigin, accessToken: String, romID: Int) async throws -> [RomMState] {
        try await authorizedJSON(
            [RomMState].self,
            url: origin.apiURL(path: "states", queryItems: [URLQueryItem(name: "rom_id", value: String(romID))]),
            accessToken: accessToken
        )
    }

    public func downloadState(origin: ServerOrigin, accessToken: String, stateID: Int) async throws -> Data {
        let (data, response) = try await send(
            origin.apiURL(path: "states/\(stateID)/content"),
            method: "GET",
            accessToken: accessToken
        )
        guard response.statusCode == 200 else { throw apiError(response: response, data: data) }
        return data
    }

    public func uploadState(
        origin: ServerOrigin,
        accessToken: String,
        romID: Int,
        emulator: String?,
        fileName: String,
        data: Data,
        screenshot: Data?
    ) async throws -> RomMState {
        // Mirrors uploadSave: rom_id/emulator ride as query params; the snapshot
        // rides the multipart body under `stateFile`. No overwrite — states pile up.
        var queryItems = [URLQueryItem(name: "rom_id", value: String(romID))]
        if let emulator = emulator?.nilIfBlank {
            queryItems.append(URLQueryItem(name: "emulator", value: emulator))
        }
        let boundary = "channel3.\(UUID().uuidString)"
        let parts = [
            MultipartPart(fieldName: "stateFile", fileName: fileName, contentType: "application/octet-stream", data: data),
            screenshot.map { MultipartPart(fieldName: "screenshotFile", fileName: "\((fileName as NSString).deletingPathExtension).jpg", contentType: "image/jpeg", data: $0) },
        ].compactMap { $0 }
        let (responseData, response) = try await send(
            origin.apiURL(path: "states", queryItems: queryItems),
            method: "POST",
            body: Self.multipartBody(boundary: boundary, parts: parts),
            contentType: "multipart/form-data; boundary=\(boundary)",
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: responseData) }
        guard let state = try? JSONDecoder().decode(RomMState.self, from: responseData) else {
            throw RomMAPIError.invalidPayload
        }
        return state
    }

    public func updateState(
        origin: ServerOrigin,
        accessToken: String,
        stateID: Int,
        data: Data,
        fileName: String,
        screenshot: Data?
    ) async throws -> RomMState {
        let boundary = "channel3.\(UUID().uuidString)"
        let parts = [
            MultipartPart(fieldName: "stateFile", fileName: fileName, contentType: "application/octet-stream", data: data),
            screenshot.map { MultipartPart(fieldName: "screenshotFile", fileName: "\((fileName as NSString).deletingPathExtension).jpg", contentType: "image/jpeg", data: $0) },
        ].compactMap { $0 }
        let (responseData, response) = try await send(
            origin.apiURL(path: "states/\(stateID)"),
            method: "PUT",
            body: Self.multipartBody(boundary: boundary, parts: parts),
            contentType: "multipart/form-data; boundary=\(boundary)",
            accessToken: accessToken
        )
        guard (200..<300).contains(response.statusCode) else { throw apiError(response: response, data: responseData) }
        guard let state = try? JSONDecoder().decode(RomMState.self, from: responseData) else {
            throw RomMAPIError.invalidPayload
        }
        return state
    }
}

/// How Channel 3 names and picks among a game's save states on RomM.
///
/// Every state is a "slot". One of them, named after the ROM with an `[Auto]`
/// tag, is the auto-save slot the app overwrites on exit; the rest are the
/// manual slots the pause menu creates and overwrites on request. Nothing is
/// stored client-side to tell them apart — the name is the marker — so RomM's
/// web player and other devices see plain states.
public enum SaveStateSlots {
    public static let autoTag = "[Auto]"

    /// `<rom base name> [Auto].state`.
    public static func autoFileName(romFileName: String) -> String {
        "\((romFileName as NSString).deletingPathExtension) \(autoTag).state"
    }

    public static func isAuto(_ state: RomMState) -> Bool {
        state.fileName.contains(autoTag)
    }

    /// This emulator's states first, each group newest first, so a state
    /// another core wrote — which this one cannot load — sits at the end.
    public static func ordered(_ states: [RomMState], emulatorTag: String) -> [RomMState] {
        states.sorted {
            let lhsMatches = $0.emulator == emulatorTag
            let rhsMatches = $1.emulator == emulatorTag
            if lhsMatches != rhsMatches { return lhsMatches }
            return $0.updatedAt > $1.updatedAt
        }
    }

    /// The auto-save slot for this emulator, if RomM holds one.
    public static func autoSlot(in states: [RomMState], emulatorTag: String) -> RomMState? {
        ordered(states, emulatorTag: emulatorTag).first { isAuto($0) && $0.emulator == emulatorTag }
    }
}

private extension Data {
    mutating func appendString(_ string: String) { append(Data(string.utf8)) }
}

private extension RomMServerClient {
    func authorizedJSON<Value: Decodable>(
        _ type: Value.Type,
        url: URL,
        accessToken: String
    ) async throws -> Value {
        let (data, response) = try await send(
            url,
            method: "GET",
            accessToken: accessToken
        )
        guard response.statusCode == 200 else { throw apiError(response: response, data: data) }
        guard let value = try? JSONDecoder().decode(type, from: data) else {
            throw RomMAPIError.invalidPayload
        }
        return value
    }

    func send(
        _ url: URL,
        method: String,
        body: Data? = nil,
        contentType: String? = nil,
        accessToken: String? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.timeoutInterval = requestTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let contentType {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        } else if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let accessToken { request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization") }
        do {
            return try await transport.data(for: request)
        } catch let error as RomMAPIError {
            throw error
        } catch {
            throw RomMAPIError.network(error.localizedDescription)
        }
    }

    func apiError(response: HTTPURLResponse, data: Data) -> RomMAPIError {
        let detail = (try? JSONDecoder().decode(APIErrorPayload.self, from: data))?.detail
        return .httpStatus(response.statusCode, detail)
    }
}

private struct DeviceAuthorizationInitPayload: Encodable {
    let clientDeviceIdentifier: String
    let name: String
    let client: String
    let platform: String
    let clientVersion: String
    let requestedScopes: [String]

    enum CodingKeys: String, CodingKey {
        case clientDeviceIdentifier = "client_device_identifier"
        case name, client, platform
        case clientVersion = "client_version"
        case requestedScopes = "requested_scopes"
    }
}

private struct DeviceAuthorizationInitResponse: Decodable {
    let deviceCode: String
    let userCode: String
    let verificationPath: String
    let verificationPathComplete: String
    let expiresIn: Int
    let interval: Int

    enum CodingKeys: String, CodingKey {
        case deviceCode = "device_code"
        case userCode = "user_code"
        case verificationPath = "verification_path"
        case verificationPathComplete = "verification_path_complete"
        case expiresIn = "expires_in"
        case interval
    }
}

private struct DeviceAuthorizationTokenPayload: Encodable {
    let deviceCode: String
    enum CodingKeys: String, CodingKey { case deviceCode = "device_code" }
}

private struct DeviceAuthorizationTokenResponse: Decodable {
    let accessToken: String
    let deviceID: String
    let scopes: [String]
    let expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case deviceID = "device_id"
        case scopes
        case expiresAt = "expires_at"
    }
}

private struct APIErrorPayload: Decodable { let detail: String }

private extension String {
    var nilIfBlank: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
