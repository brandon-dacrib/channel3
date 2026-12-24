import Combine
import EmulatorKit
import Foundation
import ImageIO
import Channel3API
import Channel3Domain
import Security
import UIKit

public enum LibraryBrowseState: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)
}

/// Keys for everything the app persists across launches: UserDefaults entries
/// and Keychain account names. Internal rather than private so
/// `BrandIdentityTests` can assert they never drift back to a former product
/// name — see `docs/legal/trademark.md`. These are storage addresses, not
/// cosmetic strings: renaming one orphans whatever is already stored under it.
enum StorageKey {
    static let serverOrigin = "channel3.server.origin"
    static let installIdentifier = "channel3.install.identifier"
    static let deviceCredentials = "channel3.device.credentials"
    static let queuedPlaySessions = "channel3.play-sessions.pending"
    /// Draw RomM's scraped bezel around the running game when it has one.
    static let showBezels = "channel3.artwork.game-frames"
    /// Play a title's scraped gameplay clip once its card has held focus.
    static let playVideoPreviews = "channel3.artwork.video-previews"
    /// Save a state on exit and resume from the newest one on launch, without
    /// asking. On by default; off means every launch starts fresh and slots
    /// are used by hand.
    static let autoSaveResume = "channel3.saves.auto-resume"

    static let all = [
        serverOrigin, installIdentifier, deviceCredentials, queuedPlaySessions,
        showBezels, playVideoPreviews, autoSaveResume,
    ]
}

@MainActor
final class ServerConnectionCoordinator: ObservableObject {
    enum State {
        case idle
        case discovering
        case checking
        case connected(RomMHeartbeat)
        case failed(String)
    }

    enum PairingState {
        case unavailable
        case ready
        case starting
        case waiting(RomMDeviceAuthorization, expiresAt: Date)
        case paired(SessionSnapshot)
        case failed(String)
    }

    enum LibraryState {
        case locked
        case loading
        case loaded
        case failed(String)
    }

    enum SearchState {
        case idle
        case searching
        case results
        case failed(String)
    }

    /// Progress of a "Surprise Me" pick. `failed` carries a message the Home
    /// screen shows in place of the button's subtitle, so a pick that cannot be
    /// made says why instead of doing nothing.
    enum RandomPickState: Equatable {
        case idle
        case picking
        case failed(String)

        var isPicking: Bool { self == .picking }
    }

    struct SessionSnapshot: Equatable {
        let deviceID: String
        let scopes: Set<String>
        let expiresAt: String?

        var canReadGames: Bool { scopes.contains("roms.read") }
        var canReadPlatforms: Bool { scopes.contains("platforms.read") }
        var canReadCollections: Bool { scopes.contains("collections.read") }
    }

    struct PreparedStateResume {
        enum Source {
            case local
            case remote
        }

        let data: Data
        let source: Source
    }

    @Published var serverAddress: String
    @Published private(set) var state: State = .idle
    @Published private(set) var pairingState: PairingState = .unavailable
    @Published private(set) var libraryState: LibraryState = .locked
    @Published private(set) var searchState: SearchState = .idle
    @Published private(set) var browseState: LibraryBrowseState = .idle
    @Published private(set) var hasAttemptedDiscovery = false
    @Published private(set) var platforms: [RomMPlatform] = []
    @Published private(set) var collections: [RomMCollection] = []
    @Published private(set) var recentlyAdded: [RomMGame] = []
    @Published private(set) var continuePlaying: [RomMGame] = []
    @Published private(set) var favorites: [RomMGame] = []
    /// The Now Playing and Backlog flags are per-user properties RomM's ROM
    /// endpoint cannot filter on, so these shelves come from the library
    /// index the search screen already pulls down, and refresh with it.
    @Published private(set) var nowPlaying: [RomMGame] = []
    @Published private(set) var backlog: [RomMGame] = []
    @Published private(set) var searchResults: [RomMGame] = []
    @Published private(set) var browseResults: [RomMGame] = []
    @Published private(set) var browseHero: RomMGame?
    @Published private(set) var browseTitle = ""
    /// Whether the server may hold more results past what `browseResults`
    /// shows; `loadMoreBrowseResults()` fetches the next page.
    @Published private(set) var browseHasMore = false
    @Published private(set) var browseIsLoadingMore = false
    private var browseQuery: RomMGameQuery?
    private var browseLoadMoreTask: Task<Void, Never>?
    /// Grid pages: enough for several screens, small enough that the first
    /// page of a big platform lands quickly.
    static let browsePageSize = 60
    @Published private(set) var randomPickState: RandomPickState = .idle

    private let validator: any RomMServerValidating
    private let discoverer: any RomMServerDiscovering
    private let deviceAuthorizer: any RomMDeviceAuthorizing
    private let libraryService: any RomMLibraryServing
    private let saveService: any RomMSaveSyncing
    private let stateService: any RomMStateSyncing
    private let deviceSyncService: any RomMDeviceSaveSyncing
    private let playSessionService: any RomMPlaySessionSyncing
    private let defaults: UserDefaults
    private let credentialStore: KeychainCredentialStore
    private let automaticDiscoveryEnabled: Bool
    private let addressKey = StorageKey.serverOrigin
    private let installIdentifierKey = StorageKey.installIdentifier
    private let credentialsKey = StorageKey.deviceCredentials
    private let queuedPlaySessionsKey = StorageKey.queuedPlaySessions
    private var session: RomMAuthenticatedSession?
    private var sessionOrigin: ServerOrigin?
    private var pollingTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var browseTask: Task<Void, Never>?
    private var searchPlanner = LibrarySearchPlanner()
    private var searchIndex = LibrarySearchIndex()
    private var searchIndexTask: Task<Void, Never>?
    /// Page size for building the index. Large enough that a typical library
    /// arrives in a couple of requests, small enough that one slow response
    /// does not stall the whole build.
    private static let searchIndexPageSize = 500
    /// Ceiling on how much of a library is held in memory for instant search.
    /// Past this the screen keeps using server-side search, which paginates.
    ///
    /// Deliberately conservative: a RomM game carries its `summary` and file
    /// list, so the index is kilobytes per title, and this app already treats
    /// memory as scarce enough to bound its artwork cache. A few thousand
    /// titles covers a personal library while leaving that headroom intact.
    private static let searchIndexCapacity = 6_000
    /// The term the visible results belong to, so a slow response for an
    /// earlier keystroke cannot overwrite a newer one.
    private var activeSearchKey = ""
    /// Long enough that a fast typist issues one request rather than one per
    /// key, short enough that pausing on the keyboard feels like live results.
    private static let searchDebounce = Duration.milliseconds(180)
    private static let searchResultLimit = 60
    /// Shared by every artwork path so two cards asking for the same cover at
    /// once — or a card that scrolls away and back — cost one download.
    private var artworkTasks: [String: Task<UIImage?, Never>] = [:]
    private let artworkCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        // Covers are displayed small on tvOS. Keep their decoded footprint
        // bounded so loading shelves cannot trigger a memory termination.
        // The byte budget is the real bound; the count is only a backstop, set
        // high enough that a full page of search results stays resident rather
        // than being re-downloaded every time the grid scrolls.
        cache.totalCostLimit = 48 * 1024 * 1024
        cache.countLimit = 160
        return cache
    }()

    init(
        validator: any RomMServerValidating = RomMServerClient(),
        discoverer: any RomMServerDiscovering = RomMServerDiscovery(),
        deviceAuthorizer: any RomMDeviceAuthorizing = RomMServerClient(),
        libraryService: any RomMLibraryServing = RomMServerClient(),
        saveService: any RomMSaveSyncing = RomMServerClient(),
        stateService: any RomMStateSyncing = RomMServerClient(),
        deviceSyncService: any RomMDeviceSaveSyncing = RomMServerClient(),
        playSessionService: any RomMPlaySessionSyncing = RomMServerClient(),
        defaults: UserDefaults = .standard,
        credentialStore: KeychainCredentialStore = KeychainCredentialStore(),
        automaticDiscoveryEnabled: Bool = true
    ) {
        self.validator = validator
        self.discoverer = discoverer
        self.deviceAuthorizer = deviceAuthorizer
        self.libraryService = libraryService
        self.saveService = saveService
        self.stateService = stateService
        self.deviceSyncService = deviceSyncService
        self.playSessionService = playSessionService
        self.defaults = defaults
        self.credentialStore = credentialStore
        self.automaticDiscoveryEnabled = automaticDiscoveryEnabled
        serverAddress = defaults.string(forKey: addressKey) ?? ""
        restoreCredentials()
    }

    var connectedHeartbeat: RomMHeartbeat? {
        guard case let .connected(heartbeat) = state else { return nil }
        return heartbeat
    }

    var sessionSnapshot: SessionSnapshot? {
        session.map(Self.snapshot)
    }

    var isPaired: Bool { session != nil }

    /// Whether the paired server is new enough for an optional capability.
    ///
    /// Every 5.2-only path in the app is gated on this, so a 5.1 server keeps
    /// exactly the behaviour it had rather than being sent a request it cannot
    /// answer. Nothing here is required for the app to work.
    func supports(_ capability: RomMServerCapability) -> Bool {
        connectedHeartbeat?.supports(capability) ?? false
    }

    /// Picks one game at random from the library and returns it ready to launch.
    ///
    /// Two requests by necessity: `/roms/random` answers with RomM's light
    /// schema, which carries no file records, so the chosen id is re-read
    /// through `/roms/{id}` for the files the launch path needs. Returns nil —
    /// having published the reason — when the library is empty or the pick
    /// failed, and callers must leave the screen as it was in that case.
    func pickRandomGame() async -> RomMGame? {
        guard supports(.randomGame) else { return nil }
        // The button stays enabled while a pick is in flight — disabling a
        // focused control on tvOS throws focus elsewhere — so re-entrancy is
        // refused here instead.
        guard !randomPickState.isPicking else { return nil }
        guard let session, let origin = sessionOrigin, session.scopes.contains("roms.read") else {
            randomPickState = .failed("Pair this Apple TV to pick a game.")
            return nil
        }
        randomPickState = .picking
        do {
            // Restrict the draw to platforms this build can play, so the dice
            // never land on a system the library itself does not show. An empty
            // list means "any platform" to RomM, which is right while the
            // platform list has not loaded yet.
            guard let pick = try await libraryService.randomGame(
                origin: origin,
                accessToken: session.accessToken,
                platformIDs: playablePlatforms(platforms).map(\.id),
                collectionID: nil
            ) else {
                randomPickState = .failed("There are no games in your library yet.")
                return nil
            }
            let game = try await libraryService.game(
                origin: origin,
                accessToken: session.accessToken,
                id: pick.id
            )
            randomPickState = .idle
            return game
        } catch {
            randomPickState = .failed(error.localizedDescription)
            return nil
        }
    }

    func discoverIfNeeded() async {
        guard !hasAttemptedDiscovery else { return }
        if !serverAddress.isEmpty {
            await connect()
        } else if automaticDiscoveryEnabled {
            await discover()
        }
    }

    func discover() async {
        guard !isBusy else { return }
        hasAttemptedDiscovery = true
        state = .discovering

        let heartbeat = await discoverer.discover()
        guard case .discovering = state else { return }
        Analytics.shared.trackDiscoveryOutcome(found: heartbeat != nil)
        if let heartbeat {
            save(heartbeat)
        } else {
            state = .idle
            pairingState = .unavailable
        }
    }

    func connect() async {
        // An address typed without a scheme is probed over both HTTP and
        // HTTPS rather than assumed to be TLS. `save` writes back the scheme
        // that actually answered, so this resolution happens once.
        let candidates: [ServerOrigin]
        do {
            candidates = try ServerOrigin.candidates(for: serverAddress)
        } catch {
            state = .failed(error.localizedDescription)
            pairingState = .unavailable
            return
        }

        state = .checking
        do {
            let heartbeat = try await validator.validate(candidates: candidates)
            save(heartbeat)
        } catch {
            state = .failed(error.localizedDescription)
            pairingState = .unavailable
        }
    }

    func beginPairing() {
        guard let heartbeat = connectedHeartbeat, !heartbeat.setupRequired else { return }
        pollingTask?.cancel()
        pairingState = .starting

        pollingTask = Task { [weak self] in
            guard let self else { return }
            do {
                let authorization = try await deviceAuthorizer.beginDeviceAuthorization(
                    origin: heartbeat.origin,
                    clientDeviceIdentifier: try installationIdentifier(),
                    name: "Channel 3 on Apple TV",
                    client: "Channel 3",
                    platform: "tvOS",
                    clientVersion: appVersion,
                    requestedScopes: RomMGameplayClientScopes.requested
                )
                let expiresAt = Date().addingTimeInterval(TimeInterval(authorization.expiresIn))
                pairingState = .waiting(authorization, expiresAt: expiresAt)
                await poll(authorization, origin: heartbeat.origin, expiresAt: expiresAt)
            } catch is CancellationError {
                return
            } catch {
                Analytics.shared.trackPairingOutcome(.failed)
                pairingState = .failed(error.localizedDescription)
            }
        }
    }

    func cancelPairing() {
        pollingTask?.cancel()
        pollingTask = nil
        pairingState = connectedHeartbeat == nil ? .unavailable : .ready
    }

    func disconnectDevice() {
        pollingTask?.cancel()
        searchTask?.cancel()
        credentialStore.delete(account: credentialsKey)
        session = nil
        sessionOrigin = nil
        pairingState = connectedHeartbeat == nil ? .unavailable : .ready
        libraryState = .locked
        platforms = []
        collections = []
        recentlyAdded = []
        continuePlaying = []
        favorites = []
        nowPlaying = []
        backlog = []
        searchResults = []
        searchPlanner.reset()
        searchIndexTask?.cancel()
        searchIndexTask = nil
        searchIndex = LibrarySearchIndex()
        activeSearchKey = ""
        searchState = .idle
        browseResults = []
        browseHero = nil
        browseState = .idle
        artworkTasks.values.forEach { $0.cancel() }
        artworkTasks.removeAll()
        artworkCache.removeAllObjects()
    }

    func forgetServer() {
        disconnectDevice()
        defaults.removeObject(forKey: addressKey)
        serverAddress = ""
        state = .idle
        pairingState = .unavailable
        hasAttemptedDiscovery = true
    }

    func refreshLibrary() {
        Task { await loadLibrary() }
    }

    /// Runs a library search for `term`.
    ///
    /// Called once per key from the Apple TV keyboard, so it does the least it
    /// can get away with: a term typed before is answered from memory with no
    /// request at all, and a term that extends one is shown narrowed locally
    /// while the authoritative request debounces. `immediate` skips the
    /// debounce for an explicit submit, where the user has stopped typing by
    /// definition.
    func search(_ term: String, immediate: Bool = false) {
        searchTask?.cancel()
        let key = LibrarySearchPlanner.key(for: term)
        activeSearchKey = key

        // The whole library is on the device once the index has been built, so
        // the keystroke is answered here: no debounce, no request, no spinner.
        if searchIndex.isReady {
            guard !key.isEmpty else {
                searchResults = []
                searchState = .idle
                return
            }
            searchResults = searchIndex.results(for: key, limit: Self.searchResultLimit)
            searchState = .results
            return
        }

        switch searchPlanner.plan(for: term) {
        case .clear:
            searchResults = []
            searchState = .idle
            return
        case let .cached(games):
            searchResults = games
            searchState = .results
            return
        case let .fetch(_, provisional):
            guard let session, let origin = sessionOrigin else {
                searchState = .failed("Pair this Apple TV to search your library.")
                return
            }
            // The grid keeps showing the local narrowing rather than emptying
            // out, so typing reads as a list closing in on the answer instead
            // of a screen that blanks on every letter.
            searchResults = provisional
            searchState = .searching
            searchTask = Task { [weak self] in
                guard let self else { return }
                do {
                    if !immediate {
                        try await Task.sleep(for: Self.searchDebounce)
                    }
                    let page = try await libraryService.games(
                        origin: origin,
                        accessToken: session.accessToken,
                        query: RomMGameQuery(searchTerm: key, limit: Self.searchResultLimit)
                    )
                    // A response for a term the user has already typed past
                    // must not replace the newer one's results.
                    guard !Task.isCancelled, activeSearchKey == key else { return }
                    searchPlanner.record(page.items, for: key)
                    searchResults = page.items
                    searchState = .results
                } catch is CancellationError {
                    return
                } catch {
                    guard !Task.isCancelled, activeSearchKey == key else { return }
                    searchState = .failed(error.localizedDescription)
                }
            }
        }
    }

    var isSearching: Bool {
        if case .searching = searchState { return true }
        return false
    }

    /// Pulls the library's searchable metadata onto the device in the
    /// background so search stops needing the network at all.
    ///
    /// Runs at low priority behind the shelves the user is already looking at,
    /// and swaps in only when complete — a half-built index would answer
    /// "no results" for games it simply had not reached yet.
    private func refreshSearchIndex() {
        searchIndexTask?.cancel()
        searchIndex = LibrarySearchIndex()
        guard let session, let origin = sessionOrigin, session.scopes.contains("roms.read") else {
            return
        }

        let service = libraryService
        let token = session.accessToken
        // This crawl walks the whole library, so the COUNT query behind every
        // page is pure overhead here: the loop stops on a short page. RomM 5.2
        // can skip it; older servers always answer with the count.
        let countedPages = !supports(.optionalRomTotal)
        searchIndexTask = Task(priority: .utility) { [weak self] in
            var collected: [RomMGame] = []
            while collected.count < Self.searchIndexCapacity {
                guard !Task.isCancelled else { return }
                guard let page = try? await service.games(
                    origin: origin,
                    accessToken: token,
                    query: RomMGameQuery(
                        limit: Self.searchIndexPageSize,
                        offset: collected.count,
                        includeTotal: countedPages
                    )
                ) else { return }
                collected.append(contentsOf: page.items)
                // A short page is the authoritative terminator and always has
                // been; the count is only a second opinion, and is absent
                // entirely when the server was asked to skip it.
                let reachedReportedTotal = page.total.map { collected.count >= $0 } ?? false
                if page.items.count < Self.searchIndexPageSize || reachedReportedTotal {
                    break
                }
            }
            // Case-folding a whole library is the one expensive step here, so
            // it happens off the actor that draws the shelves.
            let games = collected
            let built = await Task.detached(priority: .utility) {
                LibrarySearchIndex(games: games)
            }.value
            guard !Task.isCancelled, let self else { return }
            searchIndex = built
            nowPlaying = Self.shelf(from: games, where: { $0.userProperties.nowPlaying == true })
            backlog = Self.shelf(from: games, where: { $0.userProperties.backlogged == true })
            // Anything already on screen was answered by the server or by a
            // narrowed prefix; re-run it now that the better answer exists.
            if !activeSearchKey.isEmpty {
                search(activeSearchKey)
            }
        }
    }

    /// A shelf of at most 18 titles, by name, from the library index.
    private static func shelf(from games: [RomMGame], where include: (RomMGame) -> Bool) -> [RomMGame] {
        Array(
            games.filter(include)
                .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
                .prefix(18)
        )
    }

    func browse(platform: RomMPlatform, sort: LibrarySort = .name, filter: LibraryFilter = .all) {
        var query = RomMGameQuery(platformIDs: [platform.id], limit: Self.browsePageSize)
        Self.apply(sort: sort, filter: filter, to: &query)
        browse(
            title: platform.displayName,
            query: query,
            heroQuery: RomMGameQuery(
                platformIDs: [platform.id],
                lastPlayed: true,
                orderBy: "last_played",
                orderDirection: "desc",
                limit: 1
            )
        )
    }

    func browse(collection: RomMCollection, sort: LibrarySort = .name, filter: LibraryFilter = .all) {
        var query = RomMGameQuery(collectionID: collection.id, limit: Self.browsePageSize)
        Self.apply(sort: sort, filter: filter, to: &query)
        browse(title: collection.name, query: query)
    }

    private static func apply(sort: LibrarySort, filter: LibraryFilter, to query: inout RomMGameQuery) {
        query.orderBy = sort.orderBy
        query.orderDirection = sort.orderDirection
        switch filter {
        case .all: break
        case .favorites: query.favorite = true
        case .played: query.lastPlayed = true
        case .hasSaveStates: query.hasStates = true
        }
    }

    /// Appends the next page of the current browse. A no-op while the first
    /// page is still loading, when a page is already in flight, or once the
    /// server has been exhausted.
    func loadMoreBrowseResults() {
        guard browseState == .loaded, browseHasMore, !browseIsLoadingMore,
              var query = browseQuery, let session, let origin = sessionOrigin else { return }
        let generation = browseQuery
        query.offset = browseResults.count
        browseIsLoadingMore = true
        browseLoadMoreTask = Task { [weak self] in
            guard let self else { return }
            defer { browseIsLoadingMore = false }
            do {
                let page = try await libraryService.games(
                    origin: origin,
                    accessToken: session.accessToken,
                    query: query
                )
                // A different platform or sort may have replaced this browse
                // while the page was in flight; its results belong to it.
                guard !Task.isCancelled, browseQuery == generation else { return }
                let known = Set(browseResults.map(\.id))
                browseResults.append(contentsOf: page.items.filter { !known.contains($0.id) })
                browseHasMore = BrowsePaging.hasMore(
                    received: page.items.count,
                    limit: query.limit,
                    offset: query.offset,
                    total: page.total
                )
            } catch {
                // Leave what is on screen; the next scroll to the end retries.
            }
        }
    }

    func clearBrowse() {
        browseTask?.cancel()
        browseLoadMoreTask?.cancel()
        browseTitle = ""
        browseResults = []
        browseHero = nil
        browseState = .idle
        browseHasMore = false
        browseIsLoadingMore = false
        browseQuery = nil
    }

    /// The save states RomM holds for a game, newest first.
    func states(forRomID romID: Int) async -> [RomMState] {
        guard let session, let origin = sessionOrigin else { return [] }
        let states = (try? await stateService.listStates(
            origin: origin,
            accessToken: session.accessToken,
            romID: romID
        )) ?? []
        return states.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// The bytes of one state, for a launch the user pinned to it.
    func stateData(id: Int) async -> Data? {
        guard let session, let origin = sessionOrigin else { return nil }
        return try? await stateService.downloadState(origin: origin, accessToken: session.accessToken, stateID: id)
    }

    /// Records a successful emulator launch in RomM and immediately promotes
    /// it in this Apple TV's Home view. RomM stores `last_played` per user, so
    /// the same value also drives each platform's most-recent hero query.
    func recordLaunch(of game: RomMGame) {
        guard let session, let origin = sessionOrigin else { return }
        guard session.scopes.contains("roms.user.write") else {
            setAssetSyncStatus(.playHistoryPermissionRequired)
            return
        }

        continuePlaying.removeAll { $0.id == game.id }
        continuePlaying.insert(game, at: 0)
        if continuePlaying.count > 18 {
            continuePlaying.removeLast(continuePlaying.count - 18)
        }
        if browseResults.contains(where: { $0.id == game.id }) {
            browseHero = game
        }

        let service = libraryService
        let token = session.accessToken
        Task {
            try? await service.updateLastPlayed(
                origin: origin,
                accessToken: token,
                romID: game.id
            )
        }
    }

    func recordPlaySession(romID: Int, startedAt: Date, endedAt: Date, activeDuration: TimeInterval) {
        guard activeDuration > 0 else { return }
        let validEnd = max(endedAt, startedAt.addingTimeInterval(1))
        var queued = queuedPlaySessions()
        queued.append(RomMPlaySession(
            romID: romID,
            startTime: startedAt,
            endTime: validEnd,
            durationMS: Int((activeDuration * 1_000).rounded())
        ))
        storeQueuedPlaySessions(queued)
        Task { await flushPlaySessions() }
    }

    private func queuedPlaySessions() -> [RomMPlaySession] {
        guard let data = defaults.data(forKey: queuedPlaySessionsKey) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([RomMPlaySession].self, from: data)) ?? []
    }

    private func storeQueuedPlaySessions(_ sessions: [RomMPlaySession]) {
        if sessions.isEmpty {
            defaults.removeObject(forKey: queuedPlaySessionsKey)
            return
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(sessions) { defaults.set(data, forKey: queuedPlaySessionsKey) }
    }

    private func flushPlaySessions() async {
        guard let session, let origin = sessionOrigin,
              session.scopes.contains("roms.user.write") else { return }
        let pending = queuedPlaySessions()
        guard !pending.isEmpty else { return }
        let batch = Array(pending.prefix(100))
        do {
            try await playSessionService.uploadPlaySessions(
                origin: origin, accessToken: session.accessToken,
                deviceID: session.deviceID, sessions: batch
            )
            storeQueuedPlaySessions(Array(pending.dropFirst(batch.count)))
            if pending.count > batch.count { await flushPlaySessions() }
        } catch {
            // UserDefaults retains the idempotent payload for the next launch.
        }
    }

    func isFavorite(_ game: RomMGame) -> Bool {
        collections.first(where: \.isFavorite)?.romIDs.contains(game.id) == true
            || favorites.contains(where: { $0.id == game.id })
    }

    func toggleFavorite(_ game: RomMGame) {
        guard let session, let origin = sessionOrigin else { return }
        guard session.scopes.contains("collections.write") else {
            setAssetSyncStatus(.collectionPermissionRequired)
            return
        }
        let shouldRemove = isFavorite(game)
        let service = libraryService
        Task {
            do {
                var favoriteCollection = collections.first(where: \.isFavorite)
                if favoriteCollection == nil {
                    favoriteCollection = try await service.createFavoritesCollection(
                        origin: origin,
                        accessToken: session.accessToken
                    )
                }
                guard let favoriteCollection else { return }
                let updated = if shouldRemove {
                    try await service.removeROM(
                        origin: origin, accessToken: session.accessToken,
                        romID: game.id, fromCollectionID: favoriteCollection.id
                    )
                } else {
                    try await service.addROM(
                        origin: origin, accessToken: session.accessToken,
                        romID: game.id, toCollectionID: favoriteCollection.id
                    )
                }
                if let index = collections.firstIndex(where: { $0.id == updated.id }) {
                    collections[index] = updated
                } else {
                    collections.append(updated)
                }
                favorites.removeAll { $0.id == game.id }
                if !shouldRemove { favorites.insert(game, at: 0) }
                setAssetSyncStatus(.synced(shouldRemove ? "Favorite removed" : "Favorite added"))
            } catch {
                setAssetSyncStatus(.pending("Favorite change", error.localizedDescription))
            }
        }
    }

    func updateStatus(_ status: RomMGameStatus, for game: RomMGame) {
        updateProperties(.init(status: status), for: game, success: "Status updated")
    }

    func setNowPlaying(_ enabled: Bool, for game: RomMGame) {
        updateProperties(.init(nowPlaying: enabled), for: game, success: enabled ? "Added to Now Playing" : "Removed from Now Playing")
    }

    func setBacklogged(_ enabled: Bool, for game: RomMGame) {
        updateProperties(.init(backlogged: enabled), for: game, success: enabled ? "Added to Backlog" : "Removed from Backlog")
    }

    func removeFromContinuePlaying(_ game: RomMGame) {
        guard let session, let origin = sessionOrigin else { return }
        guard session.scopes.contains("roms.user.write") else {
            setAssetSyncStatus(.playHistoryPermissionRequired)
            return
        }
        continuePlaying.removeAll { $0.id == game.id }
        Task {
            do {
                try await libraryService.removeLastPlayed(origin: origin, accessToken: session.accessToken, romID: game.id)
                setAssetSyncStatus(.synced("Continue Playing updated"))
            } catch {
                setAssetSyncStatus(.pending("Continue Playing change", error.localizedDescription))
            }
        }
    }

    private func updateProperties(_ properties: RomMGameUserProperties, for game: RomMGame, success: String) {
        guard let session, let origin = sessionOrigin else { return }
        guard session.scopes.contains("roms.user.write") else {
            setAssetSyncStatus(.playHistoryPermissionRequired)
            return
        }
        Task {
            do {
                try await libraryService.updateUserProperties(
                    origin: origin, accessToken: session.accessToken,
                    romID: game.id, properties: properties
                )
                setAssetSyncStatus(.synced(success))
                await loadLibrary()
            } catch {
                setAssetSyncStatus(.pending("Game status", error.localizedDescription))
            }
        }
    }

    /// Loads cover art, decoded no larger than `maxPixelSize` on its long edge.
    ///
    /// Callers pass the size they actually draw at: a search grid of sixty
    /// cards decoded at detail-screen resolution costs several times the
    /// memory and CPU it can use, and evicts itself out of the cache while
    /// the user is still scrolling it.
    func artwork(
        path: String?,
        maxPixelSize: Int = ServerConnectionCoordinator.detailArtworkPixelSize
    ) async -> UIImage? {
        #if DEBUG
        if let path, let fixture = artworkForUITesting?(path) { return fixture }
        #endif
        guard let path, let session, let origin = sessionOrigin else { return nil }
        let key = "\(maxPixelSize)|\(path)"
        if let cached = artworkCache.object(forKey: key as NSString) { return cached }
        if let inFlight = artworkTasks[key] { return await inFlight.value }

        let service = libraryService
        let token = session.accessToken
        let task = Task<UIImage?, Never> {
            guard let data = try? await service.artwork(
                origin: origin,
                accessToken: token,
                path: path
            ) else { return nil }
            // ImageIO decoding is the expensive half and this type is main
            // actor isolated, so a shelf of covers would otherwise decode on
            // the thread that has to keep the focus engine responsive.
            return await Task.detached(priority: .userInitiated) {
                Self.coverImage(from: data, maxPixelSize: maxPixelSize)
            }.value
        }
        artworkTasks[key] = task
        let image = await task.value
        artworkTasks[key] = nil
        guard let image else { return nil }
        artworkCache.setObject(image, forKey: key as NSString, cost: Self.imageCost(image))
        return image
    }

    /// The size of this artwork as already decoded for any surface, without
    /// loading anything. A caller that only needs the image's shape — the
    /// detail screen sizing its cover slot — can usually get it from the copy
    /// the card it was opened from has cached.
    func cachedArtworkSize(path: String?) -> CGSize? {
        guard let path else { return nil }
        for pixelSize in [Self.detailArtworkPixelSize, Self.cardArtworkPixelSize, Self.screenArtworkPixelSize] {
            if let cached = artworkCache.object(forKey: "\(pixelSize)|\(path)" as NSString) { return cached.size }
        }
        return nil
    }

    /// The URL a scraped resource path resolves to on the paired server, for
    /// media that streams rather than downloads (the gameplay clip). RomM serves
    /// its resources tree without a token, so this is origin state only — the
    /// bearer token never leaves the coordinator.
    func resourceURL(path: String?) -> URL? {
        guard let path, let origin = sessionOrigin else { return nil }
        if let absolute = URL(string: path), absolute.scheme != nil { return absolute }
        return origin.webURL(path: path)
    }

    /// Loads the same built-in platform artwork used by RomM's platforms page.
    /// RomM's primary catalogue is SVG, which Image I/O cannot decode at runtime,
    /// so prefer the matching ICO variant before falling back to API logo metadata.
    func platformArtwork(for platform: RomMPlatform) async -> UIImage? {
        guard let session, let origin = sessionOrigin else { return nil }

        let slugs = [platform.fsSlug, platform.slug]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        let cataloguePaths = slugs.compactMap { slug -> String? in
            var allowed = CharacterSet.urlPathAllowed
            allowed.remove(charactersIn: "/")
            guard let component = slug.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
            return "/assets/platforms/\(component).ico"
        }
        let candidates = cataloguePaths + [platform.logoPath, "/assets/platforms/default.ico"].compactMap { $0 }

        for path in candidates where !path.isEmpty {
            if let cached = artworkCache.object(forKey: path as NSString) { return cached }
            guard let data = try? await libraryService.artwork(
                origin: origin,
                accessToken: session.accessToken,
                path: path
            ), let image = Self.coverImage(from: data) else { continue }
            artworkCache.setObject(image, forKey: path as NSString, cost: Self.imageCost(image))
            return image
        }
        return nil
    }

    /// Acquires `file` and returns something the core can actually open.
    ///
    /// `file` is supplied by the caller rather than inferred: a RomM entry can
    /// hold several files (multi-disc sets, a ROM shipped beside its manual),
    /// and which one to boot is a user-visible choice made on the ROM detail
    /// screen. `progress` reports the download as a 0...1 fraction and is called
    /// off the main actor.
    func romURL(
        for game: RomMGame,
        file: RomMGameFile,
        core: BundledLibretroCore,
        progress: @escaping @Sendable (RomMDownloadProgress) -> Void = { _ in }
    ) async throws -> URL {
        guard let session, let origin = sessionOrigin else {
            throw RomMAPIError.network("Pair this Apple TV to launch games.")
        }

        let cacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            // The original launch path keyed files by the parent ROM ID. RomM's
            // content endpoint uses a distinct ROM-file ID, so retain a separate
            // cache namespace to prevent any previously misaddressed download
            // from being reused after the corrected request.
            .appending(path: "ROMs-v2", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        let safeName = file.fileName.replacingOccurrences(of: "/", with: "-")
        let localURL = cacheDirectory.appending(path: "\(file.id)-\(safeName)", directoryHint: .notDirectory)
        if let size = (try? FileManager.default.attributesOfItem(atPath: localURL.path)[.size]) as? NSNumber {
            progress(RomMDownloadProgress(bytesReceived: size.int64Value, totalBytes: size.int64Value))
        } else {
            // Stream to a sibling and move it into place only once complete. A
            // cancelled or failed transfer must never leave a truncated file
            // that the existence check above would then treat as a cached ROM.
            let partialURL = cacheDirectory.appending(
                path: "\(file.id)-\(safeName).partial",
                directoryHint: .notDirectory
            )
            try? FileManager.default.removeItem(at: partialURL)
            do {
                try await libraryService.downloadROMFile(
                    origin: origin,
                    accessToken: session.accessToken,
                    file: file,
                    to: partialURL,
                    progress: progress
                )
            } catch {
                try? FileManager.default.removeItem(at: partialURL)
                throw error
            }
            try? FileManager.default.removeItem(at: localURL)
            try FileManager.default.moveItem(at: partialURL, to: localURL)
        }

        return try Self.playableURL(
            forDownloadAt: localURL,
            core: core,
            // Deliberately short. Some cores keep 256-byte path buffers
            // (PCSX-ReARMed's MAXPATHLEN) and silently truncate anything
            // longer, so every character spent here is a character a long game
            // name cannot have. `file.id` alone keeps it unique.
            stagingDirectory: cacheDirectory.appending(
                path: "\(file.id)-x",
                directoryHint: .isDirectory
            )
        )
    }

    /// Stages the firmware a BIOS-dependent core needs into a per-platform
    /// system directory, downloading it from RomM, and returns that directory;
    /// `nil` for cores that need no external firmware. RomM's platform payload
    /// names the uploaded files, so a system that works in RomM's own player
    /// has exactly what the core looks for (`requiredBIOSFileNames`).
    ///
    /// Files are kept under Caches like the ROM cache: the OS may purge them,
    /// and a missing file is simply downloaded again. Any one matching file is
    /// enough — Beetle Saturn accepts either regional BIOS, Gearcoleco either
    /// name — but every match RomM holds is staged so region selection stays
    /// with the core.
    func stagedFirmwareDirectory(for core: BundledLibretroCore, game: RomMGame) async throws -> URL? {
        guard core.requiresExternalBIOS else { return nil }
        guard let session, let origin = sessionOrigin else {
            throw RomMAPIError.network("Pair this Apple TV to launch games.")
        }
        guard let platform = platforms.first(where: { $0.slug == game.platformSlug })
            ?? platforms.first(where: { $0.fsSlug == game.platformSlug }) else {
            throw RomMAPIError.network("\(game.platformName) is not in the server's platform list yet.")
        }
        let firmware = platform.firmware(matching: core.requiredBIOSFileNames)
        guard !firmware.isEmpty else {
            throw RomMAPIError.network(
                "\(core.displayName) needs \(core.requiredBIOSFileNames.joined(separator: " or ")) " +
                "uploaded to RomM's firmware for \(platform.displayName)."
            )
        }

        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "Firmware", directoryHint: .isDirectory)
            .appending(path: "\(platform.id)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        for file in firmware {
            let safeName = file.fileName.replacingOccurrences(of: "/", with: "-")
            let localURL = directory.appending(path: safeName, directoryHint: .notDirectory)
            if let size = try? FileManager.default.attributesOfItem(atPath: localURL.path)[.size] as? Int,
               size == file.fileSizeBytes || file.fileSizeBytes == 0 {
                continue
            }
            let partialURL = directory.appending(path: "\(safeName).partial", directoryHint: .notDirectory)
            try? FileManager.default.removeItem(at: partialURL)
            do {
                try await libraryService.downloadFirmware(
                    origin: origin,
                    accessToken: session.accessToken,
                    firmware: file,
                    to: partialURL
                )
            } catch RomMAPIError.httpStatus(403, _) {
                try? FileManager.default.removeItem(at: partialURL)
                // Paired before `firmware.read` was requested; the token cannot
                // read firmware until the device is paired again.
                throw RomMAPIError.network(
                    "RomM refused the BIOS download. Pair this Apple TV again so it can read firmware from RomM."
                )
            } catch {
                try? FileManager.default.removeItem(at: partialURL)
                throw error
            }
            try? FileManager.default.removeItem(at: localURL)
            try FileManager.default.moveItem(at: partialURL, to: localURL)
        }
        return directory
    }

    /// RomM serves whatever was uploaded, so a "ROM" is often a ZIP. Cores load
    /// the bytes they are given and have no unarchiver, so an archive has to be
    /// expanded here — except for the cores whose content *is* an archive.
    static func playableURL(
        forDownloadAt downloadURL: URL,
        core: BundledLibretroCore,
        stagingDirectory: URL
    ) throws -> URL {
        guard !core.acceptsArchivedContent else { return downloadURL }

        switch ROMArchive.format(of: downloadURL) {
        case .zip:
            break
        case .sevenZip:
            throw ROMArchiveError.unsupportedFormat("7-Zip")
        case .rar:
            throw ROMArchiveError.unsupportedFormat("RAR")
        case .other:
            return try cueSheetURLIfNeeded(for: downloadURL, core: core, stagingDirectory: stagingDirectory)
                ?? downloadURL
        }

        let archive = try ROMArchive(fileURL: downloadURL)
        let entry = try archive.playableEntry(preferredExtensions: core.contentExtensions)
        let expectedURL = stagingDirectory.appending(path: entry.relativePath, directoryHint: .notDirectory)
        // A previous launch of the same archive already expanded it; only an
        // exact size match counts, so a truncated leftover is redone.
        if let size = try? FileManager.default.attributesOfItem(atPath: expectedURL.path)[.size] as? UInt64,
           size == entry.uncompressedSize {
            return expectedURL
        }
        let extracted = try archive.extractPlayableFile(
            preferredExtensions: core.contentExtensions,
            into: stagingDirectory
        )
        return try cueSheetURLIfNeeded(for: extracted, core: core, stagingDirectory: stagingDirectory)
            ?? extracted
    }

    /// Writes a cue sheet beside a bare disc image and returns it, or nil when
    /// the content does not need one.
    ///
    /// A CD core is handed a *cue sheet*, not a raw track: the cue describes the
    /// track layout and sector mode, and without it the core cannot interpret
    /// the bytes. RomM serves whatever was uploaded, and a PlayStation title
    /// stored as a lone `.bin` with no `.cue` beside it is common — the core
    /// then rejects it and the user sees "the bundled core rejected this ROM"
    /// (reported for Resident Evil - Survivor). Synthesising the missing sheet
    /// is exactly what a RetroArch user does by hand.
    ///
    /// Single-track only. A multi-track rip that lost its cue cannot have the
    /// original track boundaries recovered from the image, so the data track
    /// plays and CD audio does not — still far better than refusing to launch.
    static func cueSheetURLIfNeeded(
        for contentURL: URL,
        core: BundledLibretroCore,
        stagingDirectory: URL
    ) throws -> URL? {
        guard contentURL.pathExtension.lowercased() == "bin",
              core.contentExtensions.contains("cue") else { return nil }

        // A sibling cue means the upload was complete; use it as-is.
        let siblingCue = contentURL.deletingPathExtension().appendingPathExtension("cue")
        if FileManager.default.fileExists(atPath: siblingCue.path) { return siblingCue }

        guard let mode = discTrackMode(of: contentURL) else { return nil }

        try FileManager.default.createDirectory(at: stagingDirectory, withIntermediateDirectories: true)
        let base = shortenedBaseName(
            contentURL.deletingPathExtension().lastPathComponent,
            in: stagingDirectory
        )
        let cueURL = stagingDirectory
            .appending(path: base, directoryHint: .notDirectory)
            .appendingPathExtension("cue")
        // The cue references the image by name, so it must sit beside it.
        let imageURL = stagingDirectory
            .appending(path: base, directoryHint: .notDirectory)
            .appendingPathExtension("bin")
        if imageURL != contentURL, !FileManager.default.fileExists(atPath: imageURL.path) {
            try FileManager.default.copyItem(at: contentURL, to: imageURL)
        }

        let sheet = """
        FILE "\(imageURL.lastPathComponent)" BINARY
          TRACK 01 \(mode)/2352
            INDEX 01 00:00:00

        """
        try sheet.write(to: cueURL, atomically: true, encoding: .utf8)
        return cueURL
    }

    /// The longest absolute path a core is assumed to handle.
    ///
    /// libretro says nothing about path length, and cores disagree: PCSX-ReARMed
    /// defines `MAXPATHLEN 256` and `strncpy`s into it, so a longer path is
    /// silently truncated and the open fails with a file-not-found for a file
    /// that exists. That is what made Resident Evil - Survivor unplayable — the
    /// staging path reached exactly 255 characters and the core was handed a
    /// path chopped mid-UUID. Budget against the smallest known buffer.
    static let maximumCorePathLength = 255

    /// Trims a staged file's base name so the finished path fits
    /// `maximumCorePathLength`, keeping as much of the original as will fit.
    ///
    /// Only the *staged* copy is renamed. The library keeps the real name; this
    /// affects the disposable working file the core opens, and the cue points at
    /// whatever name is used.
    static func shortenedBaseName(_ base: String, in directory: URL) -> String {
        // The longest suffix appended to this base by callers (".cue"/".bin").
        let extensionBudget = 4
        let available = maximumCorePathLength - directory.path.count - 1 - extensionBudget
        guard available > 0, base.count > available else { return base }
        // A hash keeps two long names that share a prefix from colliding.
        let digest = String(format: "%08x", abs(base.hashValue))
        let keep = max(0, available - digest.count - 1)
        return String(base.prefix(keep)) + "-" + digest
    }

    /// Reads a raw 2352-byte disc image's first sector header and returns its
    /// track mode ("MODE1"/"MODE2"), or nil when the image is not raw sectors.
    ///
    /// A 2352-byte sector opens with the CD-ROM sync pattern
    /// `00 FF*10 00`, then a three-byte MSF address, then the mode byte. If the
    /// sync is absent the file is not a raw track (it may be ISO-2048 or not a
    /// disc image at all) and no cue should be invented for it.
    static func discTrackMode(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: 16), header.count == 16 else { return nil }

        let sync: [UInt8] = [0x00] + Array(repeating: 0xFF, count: 10) + [0x00]
        guard Array(header.prefix(12)) == sync else { return nil }

        switch header[15] {
        case 1: return "MODE1"
        case 2: return "MODE2"
        default: return nil
        }
    }

    /// The launch-time and exit-time state for one game's battery save. Carries
    /// the bytes staged into the core at launch (so exit can tell whether the
    /// save changed) and the local staging location used as the pending-retry
    /// artifact. The bearer token never leaves the coordinator.
    struct PreparedBatterySave: Sendable {
        var stagedData: Data?
        /// True when the staged bytes came from RomM; false when they came from
        /// an unsynced local copy (or nothing was staged). Drives the
        /// launch-time confirmation message.
        var stagedFromRemote: Bool
        /// True when a local artifact survived a previous failed upload and
        /// must be retried even if gameplay leaves its bytes unchanged.
        var hasPendingUpload: Bool
        var emulatorTag: String
        var localStagingURL: URL
    }

    /// User-visible save durability (battery saves and states), surfaced as a
    /// transient banner. The associated string is the subject, e.g.
    /// "Super Mario Bros. state" or "Zelda save".
    enum AssetSyncStatus: Equatable {
        case syncing(String)
        case synced(String)
        case pending(String, String)
        case permissionRequired(String)
        case playHistoryPermissionRequired
        case collectionPermissionRequired
        case saveConflictPreserved(String)

        var message: String {
            switch self {
            case let .syncing(subject): "Syncing \(subject)…"
            case let .synced(subject): "\(subject) synced to RomM"
            case let .pending(subject, detail): "\(subject) saved locally — \(detail)"
            case let .permissionRequired(subject): "\(subject) saved locally — pair again to grant RomM save access"
            case .playHistoryPermissionRequired: "Play history wasn't sent — pair again to grant RomM history access"
            case .collectionPermissionRequired: "Favorite wasn't changed — pair again to grant collection access"
            case let .saveConflictPreserved(subject): "\(subject) had changes on two devices — both copies were preserved"
            }
        }

        var isSyncing: Bool { if case .syncing = self { return true }; return false }
        var isPending: Bool {
            switch self {
            case .pending, .permissionRequired, .playHistoryPermissionRequired, .collectionPermissionRequired, .saveConflictPreserved: true
            case .syncing, .synced: false
            }
        }
    }

    @Published private(set) var assetSyncStatus: AssetSyncStatus?
    private var assetSyncStatusTask: Task<Void, Never>?

    /// Pull-before-play: pick and download the latest remote battery save for a
    /// ROM and decide which bytes to stage into the core. A local staging file
    /// left by a previous failed upload takes precedence (it is unsynced), and a
    /// differing local copy is preserved as a conflict backup so a pull can never
    /// discard unsynced progress. Never throws — a save is a convenience, not a
    /// launch precondition.
    func prepareBatterySave(forRomID romID: Int, emulatorTag: String) async -> PreparedBatterySave {
        let localURL = Self.batterySaveStagingURL(emulatorTag: emulatorTag, romID: romID)
        try? FileManager.default.createDirectory(at: localURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let localData = try? Data(contentsOf: localURL)

        guard let session, let origin = sessionOrigin else {
            return PreparedBatterySave(
                stagedData: localData,
                stagedFromRemote: false,
                hasPendingUpload: localData != nil,
                emulatorTag: emulatorTag,
                localStagingURL: localURL
            )
        }

        if session.scopes.contains("devices.read"), session.scopes.contains("devices.write") {
            let result = await reconcileBatterySave(
                localData: localData,
                localURL: localURL,
                romID: romID,
                emulatorTag: emulatorTag,
                fileName: localURL.lastPathComponent,
                screenshot: nil,
                session: session,
                origin: origin
            )
            if result.conflictPreserved {
                setAssetSyncStatus(.saveConflictPreserved("Battery save"))
            }
            return PreparedBatterySave(
                stagedData: result.data,
                stagedFromRemote: result.fromRemote,
                hasPendingUpload: result.pending,
                emulatorTag: emulatorTag,
                localStagingURL: localURL
            )
        }

        // Older pairings do not have device scopes. Retain the safe legacy pull
        // path and prompt for re-pairing only when a write is needed.
        let remoteSaves = (try? await saveService.listSaves(
            origin: origin,
            accessToken: session.accessToken,
            romID: romID
        )) ?? []
        var remoteData: Data?
        if let remote = BatterySaveSync.remoteToPull(from: remoteSaves, emulatorTag: emulatorTag) {
            remoteData = try? await saveService.downloadSave(
                origin: origin,
                accessToken: session.accessToken,
                saveID: remote.id
            )
        }

        if let localData, let remoteData, localData != remoteData {
            try? Self.preserveConflictBackup(localData, stagingURL: localURL)
        }

        let staged = BatterySaveSync.bytesToStage(localStaged: localData, remote: remoteData)
        let fromRemote = localData == nil && remoteData != nil
        return PreparedBatterySave(
            stagedData: staged,
            stagedFromRemote: fromRemote,
            hasPendingUpload: localData != nil,
            emulatorTag: emulatorTag,
            localStagingURL: localURL
        )
    }

    /// Push-on-exit: if the core's SRAM changed since launch, write it to the
    /// local staging path atomically first (the smallest safe retry artifact),
    /// then upload to RomM. Only on RomM's acceptance is the staging file
    /// removed; otherwise it stays for the next foreground retry. Fire-and-forget
    /// so gameplay teardown is not blocked — the coordinator outlives the view,
    /// so the upload survives dismissal.
    func commitBatterySave(
        _ current: Data?,
        forRomID romID: Int,
        gameName: String,
        fileName: String,
        screenshot: Data?,
        plan: PreparedBatterySave
    ) {
        guard BatterySaveSync.needsUpload(
            current: current,
            stagedAtLaunch: plan.stagedData,
            pendingAtLaunch: plan.hasPendingUpload
        ), let current else { return }

        let localURL = plan.localStagingURL
        try? FileManager.default.createDirectory(at: localURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? current.write(to: localURL, options: .atomic)

        guard let session, let origin = sessionOrigin else {
            setAssetSyncStatus(.pending("\(gameName) save", "RomM isn't paired; will retry"))
            return
        }
        guard session.scopes.contains("assets.write") else {
            setAssetSyncStatus(.permissionRequired("\(gameName) save"))
            return
        }
        setAssetSyncStatus(.syncing("\(gameName) save"))
        let service = saveService
        let token = session.accessToken
        let tag = plan.emulatorTag
        Task {
            if session.scopes.contains("devices.read"), session.scopes.contains("devices.write") {
                let result = await reconcileBatterySave(
                    localData: current, localURL: localURL, romID: romID,
                    emulatorTag: tag, fileName: fileName, screenshot: screenshot,
                    session: session, origin: origin
                )
                if result.pending {
                    setAssetSyncStatus(.pending("\(gameName) save", "will retry next time"))
                } else if result.conflictPreserved {
                    setAssetSyncStatus(.saveConflictPreserved("\(gameName) save"))
                } else {
                    setAssetSyncStatus(.synced("\(gameName) save"))
                }
            } else {
                do {
                    _ = try await service.uploadSave(
                        origin: origin, accessToken: token, romID: romID,
                        emulator: tag, fileName: fileName, data: current, overwrite: true
                    )
                    try? FileManager.default.removeItem(at: localURL)
                    setAssetSyncStatus(.synced("\(gameName) save"))
                } catch {
                    setAssetSyncStatus(.pending("\(gameName) save", error.localizedDescription))
                }
            }
        }
    }

    private struct BatteryReconciliation {
        let data: Data?
        let fromRemote: Bool
        let pending: Bool
        let conflictPreserved: Bool
    }

    private func reconcileBatterySave(
        localData: Data?,
        localURL: URL,
        romID: Int,
        emulatorTag: String,
        fileName: String,
        screenshot: Data?,
        session: RomMAuthenticatedSession,
        origin: ServerOrigin
    ) async -> BatteryReconciliation {
        do {
            let clientSaves = Self.localClientSaveStates(
                replacingRomID: romID,
                emulatorTag: emulatorTag,
                fileName: fileName,
                data: localData,
                url: localURL
            )
            let negotiation = try await deviceSyncService.negotiate(
                origin: origin, accessToken: session.accessToken,
                deviceID: session.deviceID, saves: clientSaves
            )
            var resolvedData = localData
            var fromRemote = false
            var conflict = false
            var completed = 0
            // Channel 3 owns the autosave slot. Report any other actionable slot
            // as unsupported instead of silently claiming a complete session.
            var failed = negotiation.operations.filter {
                $0.slot != "autosave" && $0.action != .noOp
            }.count
            var currentOperationFailed = false

            for operation in negotiation.operations where operation.slot == "autosave" {
                let isCurrent = operation.romID == romID
                let operationTag = isCurrent ? emulatorTag : (operation.emulator ?? "unknown")
                let operationURL = isCurrent
                    ? localURL
                    : Self.batterySaveStagingURL(emulatorTag: operationTag, romID: operation.romID)
                try? FileManager.default.createDirectory(
                    at: operationURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let operationData = isCurrent ? localData : (try? Data(contentsOf: operationURL))
                let operationModifiedAt = (try? operationURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let uploadName = isCurrent ? fileName : operation.fileName
                let operationScreenshot = isCurrent ? screenshot : nil

                do {
                    switch operation.action {
                    case .noOp:
                        break
                    case .upload:
                        guard let operationData else { throw RomMAPIError.invalidPayload }
                        _ = try await saveService.uploadSave(
                            origin: origin, accessToken: session.accessToken, romID: operation.romID,
                            emulator: operationTag, fileName: uploadName, data: operationData,
                            overwrite: false, slot: "autosave", deviceID: session.deviceID,
                            sessionID: negotiation.sessionID, screenshot: operationScreenshot
                        )
                    case .download:
                        guard let saveID = operation.saveID else { throw RomMAPIError.invalidPayload }
                        let remote = try await saveService.downloadSave(
                            origin: origin, accessToken: session.accessToken, saveID: saveID,
                            deviceID: session.deviceID, sessionID: negotiation.sessionID
                        )
                        if let operationData, operationData != remote {
                            try? Self.preserveConflictBackup(operationData, stagingURL: operationURL)
                        }
                        try remote.write(to: operationURL, options: .atomic)
                        if let serverUpdatedAt = operation.serverUpdatedAt {
                            try? FileManager.default.setAttributes([.modificationDate: serverUpdatedAt], ofItemAtPath: operationURL.path)
                        }
                        try await deviceSyncService.confirmSaveDownload(
                            origin: origin, accessToken: session.accessToken,
                            saveID: saveID, deviceID: session.deviceID
                        )
                        if isCurrent { resolvedData = remote; fromRemote = true }
                    case .conflict:
                        guard let operationData, let saveID = operation.saveID else { throw RomMAPIError.invalidPayload }
                        if isCurrent { conflict = true }
                        try? Self.preserveConflictBackup(operationData, stagingURL: operationURL)
                        // Archive the local branch first so both histories remain
                        // recoverable before resolving the shared autosave slot.
                        _ = try await saveService.uploadSave(
                            origin: origin, accessToken: session.accessToken, romID: operation.romID,
                            emulator: operationTag, fileName: uploadName, data: operationData,
                            overwrite: false, slot: nil, deviceID: session.deviceID,
                            sessionID: nil, screenshot: operationScreenshot
                        )
                        if operationModifiedAt >= (operation.serverUpdatedAt ?? .distantPast) {
                            _ = try await saveService.uploadSave(
                                origin: origin, accessToken: session.accessToken, romID: operation.romID,
                                emulator: operationTag, fileName: uploadName, data: operationData,
                                overwrite: true, slot: "autosave", deviceID: session.deviceID,
                                sessionID: negotiation.sessionID, screenshot: operationScreenshot
                            )
                        } else {
                            let remote = try await saveService.downloadSave(
                                origin: origin, accessToken: session.accessToken, saveID: saveID,
                                deviceID: session.deviceID, sessionID: negotiation.sessionID
                            )
                            try remote.write(to: operationURL, options: .atomic)
                            if let serverUpdatedAt = operation.serverUpdatedAt {
                                try? FileManager.default.setAttributes([.modificationDate: serverUpdatedAt], ofItemAtPath: operationURL.path)
                            }
                            try await deviceSyncService.confirmSaveDownload(
                                origin: origin, accessToken: session.accessToken,
                                saveID: saveID, deviceID: session.deviceID
                            )
                            if isCurrent { resolvedData = remote; fromRemote = true }
                        }
                    case .delete:
                        // RomM 5.4+: the save was deleted on the server after
                        // this device last wrote it, and RomM only says so when
                        // the local bytes are a version it already held. Honour
                        // the deletion — offering the copy back would undo it on
                        // the next sync — but keep the bytes as a backup beside
                        // the staging file rather than destroying them.
                        if let operationData {
                            try Self.preserveConflictBackup(operationData, stagingURL: operationURL)
                            try FileManager.default.removeItem(at: operationURL)
                        }
                        if isCurrent { resolvedData = nil }
                    case .unsupported:
                        // An action from a RomM newer than this build. Leave
                        // the local save exactly as it is and report the
                        // operation as not done.
                        throw RomMAPIError.invalidPayload
                    }
                    if operation.action != .noOp { completed += 1 }
                } catch {
                    failed += 1
                    if isCurrent { currentOperationFailed = true }
                }
            }
            try await deviceSyncService.completeSync(
                origin: origin, accessToken: session.accessToken,
                sessionID: negotiation.sessionID, completed: completed, failed: failed
            )

            // tvOS may purge Caches. An already-synced device can therefore
            // negotiate no operation even though RomM still has the autosave.
            // Recover that durable copy without presenting the missing cache as
            // an intentional deletion to the device-sync protocol.
            if resolvedData == nil {
                let remoteSaves = try await saveService.listSaves(
                    origin: origin, accessToken: session.accessToken, romID: romID
                )
                let autosaves = remoteSaves.filter { $0.slot == "autosave" }
                if let remote = BatterySaveSync.remoteToPull(from: autosaves, emulatorTag: emulatorTag) {
                    let bytes = try await saveService.downloadSave(
                        origin: origin, accessToken: session.accessToken,
                        saveID: remote.id, deviceID: nil, sessionID: nil
                    )
                    try bytes.write(to: localURL, options: .atomic)
                    if let updatedAt = Self.parseServerDate(remote.updatedAt) {
                        try? FileManager.default.setAttributes(
                            [.modificationDate: updatedAt], ofItemAtPath: localURL.path
                        )
                    }
                    resolvedData = bytes
                    fromRemote = true
                }
            }
            return BatteryReconciliation(
                data: resolvedData,
                fromRemote: fromRemote,
                pending: currentOperationFailed,
                conflictPreserved: conflict
            )
        } catch {
            return BatteryReconciliation(data: localData, fromRemote: false, pending: localData != nil, conflictPreserved: false)
        }
    }

    static func localClientSaveStates(
        replacingRomID romID: Int,
        emulatorTag: String,
        fileName: String,
        data: Data?,
        url: URL
    ) -> [RomMClientSaveState] {
        let directory = url.deletingLastPathComponent()
        var states: [RomMClientSaveState] = []
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        for candidate in urls where candidate.pathExtension == "srm" {
            guard let identity = batterySaveIdentity(from: candidate.lastPathComponent),
                  identity.romID != romID,
                  let bytes = try? Data(contentsOf: candidate) else { continue }
            let modified = (try? candidate.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
            states.append(.init(
                romID: identity.romID, fileName: candidate.lastPathComponent,
                slot: "autosave", emulator: identity.emulatorTag,
                data: bytes, updatedAt: modified
            ))
        }
        if let data {
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
            states.append(.init(
                romID: romID, fileName: fileName, slot: "autosave",
                emulator: emulatorTag, data: data, updatedAt: modified
            ))
        }
        return states
    }

    static func batterySaveIdentity(from fileName: String) -> (emulatorTag: String, romID: Int)? {
        guard fileName.hasSuffix(".srm"),
              let separator = fileName.range(of: "-romm-", options: .backwards) else { return nil }
        let tag = String(fileName[..<separator.lowerBound])
        let idStart = separator.upperBound
        let idEnd = fileName.index(fileName.endIndex, offsetBy: -4)
        guard !tag.isEmpty, let id = Int(fileName[idStart..<idEnd]) else { return nil }
        return (tag, id)
    }

    /// Resume-before-play for save STATES: compare the durable local save point
    /// with RomM's latest snapshot and return the newest one. The local copy wins
    /// while its asynchronous upload is pending or failed; a newer RomM state
    /// still wins for cross-device play.
    func prepareStateResume(
        forRomID romID: Int,
        emulatorTag: String,
        localData: Data?,
        localModifiedAt: Date?
    ) async -> PreparedStateResume? {
        let localResume = localData.map { PreparedStateResume(data: $0, source: .local) }
        guard let session, let origin = sessionOrigin else { return localResume }
        let states = (try? await stateService.listStates(
            origin: origin,
            accessToken: session.accessToken,
            romID: romID
        )) ?? []
        guard let latest = BatterySaveSync.remoteToPull(from: states, emulatorTag: emulatorTag) else {
            return localResume
        }
        let remoteUpdatedAt = Self.parseServerDate(latest.updatedAt)
        guard SaveStateResumeSync.choice(
            localModifiedAt: localModifiedAt,
            remoteUpdatedAt: remoteUpdatedAt
        ) == .remote else {
            return localResume
        }
        guard let remoteData = try? await stateService.downloadState(
            origin: origin,
            accessToken: session.accessToken,
            stateID: latest.id
        ) else {
            return localResume
        }
        return PreparedStateResume(data: remoteData, source: .remote)
    }

    /// RomM's ISO-8601 timestamps, with or without fractional seconds.
    static func serverDate(_ value: String) -> Date? { parseServerDate(value) }

    private static func parseServerDate(_ value: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: value) { return date }
        return ISO8601DateFormatter().date(from: value)
    }

    /// Uploads a save-state snapshot to RomM (each save point is a new state, so
    /// there is no overwrite). Fire-and-forget; the local save-point file already
    /// written by the caller remains the durable launch-time fallback if this
    /// fails or a relaunch races the upload.
    /// Sends a state to RomM: as a new record, or in place of `overwriting`
    /// when the user chose an existing slot. Fire-and-forget; the caller keeps
    /// the local copy as the retry artifact.
    func commitState(
        _ data: Data,
        forRomID romID: Int,
        emulatorTag: String,
        gameName: String,
        fileName: String,
        screenshot: Data?,
        overwriting stateID: Int? = nil
    ) {
        guard let session, let origin = sessionOrigin, !data.isEmpty else { return }
        guard session.scopes.contains("assets.write") else {
            setAssetSyncStatus(.permissionRequired("\(gameName) state"))
            return
        }
        setAssetSyncStatus(.syncing("\(gameName) state"))
        let service = stateService
        let token = session.accessToken
        Task {
            do {
                if let stateID {
                    _ = try await service.updateState(
                        origin: origin,
                        accessToken: token,
                        stateID: stateID,
                        data: data,
                        fileName: fileName,
                        screenshot: screenshot
                    )
                } else {
                    _ = try await service.uploadState(
                        origin: origin,
                        accessToken: token,
                        romID: romID,
                        emulator: emulatorTag,
                        fileName: fileName,
                        data: data,
                        screenshot: screenshot
                    )
                }
                setAssetSyncStatus(.synced("\(gameName) state"))
            } catch {
                setAssetSyncStatus(.pending("\(gameName) state", error.localizedDescription))
            }
        }
    }

    /// The auto-save slot: one RomM state per game and emulator, overwritten
    /// on every exit. Looks the existing slot up first so exits do not pile
    /// up records; creates it on the first exit.
    func commitAutoState(
        _ data: Data,
        forRomID romID: Int,
        emulatorTag: String,
        gameName: String,
        romFileName: String,
        screenshot: Data?
    ) {
        guard let session, let origin = sessionOrigin, !data.isEmpty else { return }
        guard session.scopes.contains("assets.write") else {
            setAssetSyncStatus(.permissionRequired("\(gameName) auto-save"))
            return
        }
        let fileName = SaveStateSlots.autoFileName(romFileName: romFileName)
        let service = stateService
        let token = session.accessToken
        Task {
            let existing = (try? await service.listStates(origin: origin, accessToken: token, romID: romID)) ?? []
            let slot = SaveStateSlots.autoSlot(in: existing, emulatorTag: emulatorTag)
            commitState(
                data,
                forRomID: romID,
                emulatorTag: emulatorTag,
                gameName: gameName,
                fileName: fileName,
                screenshot: screenshot,
                overwriting: slot?.id
            )
        }
    }

    /// Publishes a sync status and auto-clears terminal states after a few
    /// seconds. The in-progress `syncing` state persists until resolved.
    private func setAssetSyncStatus(_ status: AssetSyncStatus) {
        assetSyncStatus = status
        assetSyncStatusTask?.cancel()
        guard !status.isSyncing else { return }
        assetSyncStatusTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard let self, !Task.isCancelled else { return }
            if self.assetSyncStatus == status { self.assetSyncStatus = nil }
        }
    }

    static func batterySaveStagingURL(emulatorTag: String, romID: Int) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "BatterySaves", directoryHint: .isDirectory)
            // The tag can be another device's, as RomM relays it in a sync
            // negotiation; the name is built where it is reduced to a single
            // path component and tested.
            .appending(
                path: BatterySaveSync.stagingFileName(emulatorTag: emulatorTag, romID: romID),
                directoryHint: .notDirectory
            )
    }

    private static func preserveConflictBackup(_ data: Data, stagingURL: URL) throws {
        let backup = stagingURL.deletingPathExtension()
            .appendingPathExtension("conflict-\(Int(Date().timeIntervalSince1970))")
            .appendingPathExtension("srm")
        try FileManager.default.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: backup, options: .atomic)
    }

    #if DEBUG
    /// Stands in for the server's artwork when a UI test opens a screen with
    /// no server paired (`ROMDetailFixture`). Paths it does not answer fall
    /// through to the normal load.
    var artworkForUITesting: ((String) -> UIImage?)?

    /// Seeds the address field as though the user had typed it, so a UI test
    /// can exercise the typed-address path without driving the tvOS keyboard.
    func prefillAddressForUITesting(_ address: String) {
        serverAddress = address
        hasAttemptedDiscovery = true
    }

    func resetForUITesting() {
        defaults.removeObject(forKey: addressKey)
        credentialStore.delete(account: credentialsKey)
        serverAddress = ""
        state = .idle
        pairingState = .unavailable
        libraryState = .locked
        hasAttemptedDiscovery = false
        session = nil
        sessionOrigin = nil
    }
    #endif

    private var isBusy: Bool {
        switch state {
        case .discovering, .checking: true
        default: false
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func save(_ heartbeat: RomMHeartbeat) {
        serverAddress = heartbeat.origin.description
        defaults.set(heartbeat.origin.description, forKey: addressKey)
        state = .connected(heartbeat)

        if let session, sessionOrigin == heartbeat.origin {
            pairingState = .paired(Self.snapshot(session))
            Task { await loadLibrary() }
        } else {
            if session != nil { disconnectDevice() }
            pairingState = heartbeat.setupRequired ? .unavailable : .ready
        }
    }

    private func poll(
        _ authorization: RomMDeviceAuthorization,
        origin: ServerOrigin,
        expiresAt: Date
    ) async {
        var interval = max(1, authorization.interval)
        while Date() < expiresAt, !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(interval))
                switch try await deviceAuthorizer.pollDeviceAuthorization(
                    origin: origin,
                    deviceCode: authorization.deviceCode
                ) {
                case .pending:
                    continue
                case .slowDown:
                    interval += 5
                case let .approved(approvedSession):
                    try store(approvedSession, origin: origin)
                    session = approvedSession
                    sessionOrigin = origin
                    pairingState = .paired(Self.snapshot(approvedSession))
                    Analytics.shared.trackPairingOutcome(.approved)
                    await loadLibrary()
                    return
                case .denied:
                    Analytics.shared.trackPairingOutcome(.denied)
                    pairingState = .failed("Pairing was denied in RomM.")
                    return
                case .expired:
                    Analytics.shared.trackPairingOutcome(.expired)
                    pairingState = .failed("That pairing code expired. Start again for a new code.")
                    return
                }
            } catch is CancellationError {
                return
            } catch {
                Analytics.shared.trackPairingOutcome(.failed)
                pairingState = .failed(error.localizedDescription)
                return
            }
        }
        if !Task.isCancelled {
            Analytics.shared.trackPairingOutcome(.expired)
            pairingState = .failed("That pairing code expired. Start again for a new code.")
        }
    }

    private func loadLibrary() async {
        guard let session, let origin = sessionOrigin else {
            libraryState = .locked
            return
        }

        // A refresh is the point at which the library may have changed under
        // us, so remembered search results stop being safe to reuse.
        searchPlanner.reset()
        refreshSearchIndex()

        let snapshot = Self.snapshot(session)
        await flushPlaySessions()
        libraryState = .loading
        var successfulParts = 0
        var failures: [String] = []

        await withTaskGroup(of: LibraryPart.self) { group in
            if snapshot.canReadPlatforms {
                group.addTask { [libraryService] in
                    do { return .platforms(try await libraryService.platforms(origin: origin, accessToken: session.accessToken)) }
                    catch { return .failed(error.localizedDescription) }
                }
            }
            if snapshot.canReadCollections {
                group.addTask { [libraryService] in
                    do { return .collections(try await libraryService.collections(origin: origin, accessToken: session.accessToken)) }
                    catch { return .failed(error.localizedDescription) }
                }
            }
            if snapshot.canReadGames {
                group.addTask { [libraryService] in
                    do {
                        let query = RomMGameQuery(orderBy: "id", orderDirection: "desc", limit: 18)
                        return .recent(try await libraryService.games(origin: origin, accessToken: session.accessToken, query: query).items)
                    } catch { return .failed(error.localizedDescription) }
                }
                group.addTask { [libraryService] in
                    do {
                        let query = RomMGameQuery(lastPlayed: true, orderBy: "last_played", orderDirection: "desc", limit: 18)
                        return .continued(try await libraryService.games(origin: origin, accessToken: session.accessToken, query: query).items)
                    } catch { return .failed(error.localizedDescription) }
                }
                group.addTask { [libraryService] in
                    do {
                        let query = RomMGameQuery(favorite: true, orderBy: "name", limit: 18)
                        return .favorites(try await libraryService.games(origin: origin, accessToken: session.accessToken, query: query).items)
                    } catch { return .failed(error.localizedDescription) }
                }
            }

            for await part in group {
                switch part {
                case let .platforms(value): platforms = value; successfulParts += 1
                case let .collections(value): collections = value; successfulParts += 1
                case let .recent(value): recentlyAdded = value; successfulParts += 1
                case let .continued(value): continuePlaying = value; successfulParts += 1
                case let .favorites(value): favorites = value; successfulParts += 1
                case let .failed(message): failures.append(message)
                }
            }
        }

        if successfulParts > 0 {
            libraryState = .loaded
        } else if let message = failures.first {
            libraryState = .failed(message)
        } else {
            libraryState = .failed("The approved token cannot read this library.")
        }
    }

    private func browse(title: String, query: RomMGameQuery, heroQuery: RomMGameQuery? = nil) {
        browseTask?.cancel()
        browseLoadMoreTask?.cancel()
        browseTitle = title
        browseResults = []
        browseHero = nil
        browseQuery = query
        browseHasMore = false
        browseIsLoadingMore = false
        guard let session, let origin = sessionOrigin else {
            browseState = .failed("Pair this Apple TV to browse your library.")
            return
        }
        browseState = .loading
        browseTask = Task { [weak self] in
            guard let self else { return }
            do {
                async let resultsRequest = libraryService.games(
                    origin: origin,
                    accessToken: session.accessToken,
                    query: query
                )
                let hero: RomMGame?
                if let heroQuery {
                    hero = try? await libraryService.games(
                        origin: origin,
                        accessToken: session.accessToken,
                        query: heroQuery
                    ).items.first
                } else {
                    hero = nil
                }
                let page = try await resultsRequest
                guard !Task.isCancelled else { return }
                browseResults = page.items
                browseHero = hero
                browseHasMore = BrowsePaging.hasMore(
                    received: page.items.count,
                    limit: query.limit,
                    offset: query.offset,
                    total: page.total
                )
                browseState = .loaded
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                browseState = .failed(error.localizedDescription)
            }
        }
    }

    private func installationIdentifier() throws -> String {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_PAIRING_PENDING"] == "1" {
            return "channel3-ui-test-installation"
        }
        #endif
        if let data = credentialStore.data(account: installIdentifierKey),
           let value = String(data: data, encoding: .utf8), !value.isEmpty {
            return value
        }
        let value = UUID().uuidString.lowercased()
        try credentialStore.set(Data(value.utf8), account: installIdentifierKey)
        return value
    }

    private func store(_ session: RomMAuthenticatedSession, origin: ServerOrigin) throws {
        let value = StoredCredentials(origin: origin, session: session)
        try credentialStore.set(try JSONEncoder().encode(value), account: credentialsKey)
    }

    private func restoreCredentials() {
        guard let data = credentialStore.data(account: credentialsKey),
              let stored = try? JSONDecoder().decode(StoredCredentials.self, from: data) else { return }
        session = stored.session
        sessionOrigin = stored.origin
        if serverAddress.isEmpty {
            serverAddress = stored.origin.description
            defaults.set(stored.origin.description, forKey: addressKey)
        }
        pairingState = .paired(Self.snapshot(stored.session))
    }

    private static func snapshot(_ session: RomMAuthenticatedSession) -> SessionSnapshot {
        SessionSnapshot(
            deviceID: session.deviceID,
            scopes: Set(session.scopes),
            expiresAt: session.expiresAt
        )
    }

    /// Cover art as drawn on the largest surface that uses it — the ROM detail
    /// screen's 360×480pt art at 2x.
    nonisolated static let detailArtworkPixelSize = 720
    /// Cover art as drawn on a grid or shelf card, whose widest layout is
    /// roughly 210pt at 2x. Sized down from the detail figure so a full page of
    /// search results fits in the cache instead of evicting itself.
    nonisolated static let cardArtworkPixelSize = 440
    /// A ScreenScraper bezel is a 1920×1080 frame with a transparent window
    /// for the game. It is drawn across the whole screen, so it decodes at the
    /// display's native width: anything smaller blurs the frame's edge against
    /// the pixel-exact game underneath.
    nonisolated static let bezelArtworkPixelSize = 1920
    /// A title screen or screenshot on the detail screen's strip, drawn at
    /// roughly 300pt at 2x.
    nonisolated static let screenArtworkPixelSize = 640

    nonisolated private static func coverImage(
        from data: Data,
        maxPixelSize: Int = detailArtworkPixelSize
    ) -> UIImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        let thumbnailOptions: CFDictionary = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else { return nil }
        return UIImage(cgImage: image)
    }

    nonisolated private static func imageCost(_ image: UIImage) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        return cgImage.bytesPerRow * cgImage.height
    }
}

private enum LibraryPart: Sendable {
    case platforms([RomMPlatform])
    case collections([RomMCollection])
    case recent([RomMGame])
    case continued([RomMGame])
    case favorites([RomMGame])
    case failed(String)
}

private struct StoredCredentials: Codable {
    let origin: ServerOrigin
    let session: RomMAuthenticatedSession
}

final class KeychainCredentialStore: @unchecked Sendable {
    private let service = "games.channel3.atv"

    func data(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    func set(_ data: Data, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let attributes = [kSecValueData as String: data]
        let status: OSStatus
        if SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess {
            status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        } else {
            var item = query
            item[kSecValueData as String] = data
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

private struct KeychainError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? { "Could not store the RomM session in Keychain (\(status))." }
}
