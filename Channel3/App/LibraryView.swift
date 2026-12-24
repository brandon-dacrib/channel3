import AVFoundation
import Combine
import EmulatorKit
import Channel3API
import Channel3Domain
import OSLog
import SwiftUI

public enum LibraryBrowsePresentation: Equatable {
    case loading
    case games
    case empty
    case failed(String)
}

public func libraryBrowsePresentation(
    state: LibraryBrowseState,
    hasResults: Bool
) -> LibraryBrowsePresentation {
    switch state {
    case .idle, .loading: .loading
    case .loaded: hasResults ? .games : .empty
    case let .failed(message): .failed(message)
    }
}

/// How a platform or collection grid is ordered. Each case maps to a RomM
/// `order_by`; the choice is per browse and resets when a new one opens.
public enum LibrarySort: String, CaseIterable, Identifiable, Sendable {
    case name
    case newest
    case lastPlayed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .name: "A–Z"
        case .newest: "Newest"
        case .lastPlayed: "Last Played"
        }
    }

    public var orderBy: String {
        switch self {
        case .name: "name"
        case .newest: "id"
        case .lastPlayed: "last_played"
        }
    }

    public var orderDirection: String {
        self == .name ? "asc" : "desc"
    }
}

/// Server-side narrowing of a browse. Only filters RomM's ROM endpoint can
/// answer are offered, so paging and filtering never disagree.
public enum LibraryFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case favorites
    case played
    case hasSaveStates

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: "All"
        case .favorites: "Favorites"
        case .played: "Played"
        case .hasSaveStates: "With Saves"
        }
    }
}

/// When a browse should ask for another page.
public enum BrowsePaging {
    /// Whether more results may exist after a page. A short page is the
    /// authoritative end; a reported total is a second opinion, and is absent
    /// on servers asked to skip the count.
    public static func hasMore(received: Int, limit: Int, offset: Int, total: Int?) -> Bool {
        if received < limit { return false }
        if let total { return offset + received < total }
        return true
    }

    /// Whether the card at `index` of `count` is close enough to the end to
    /// fetch the next page, so the spinner is rarely seen.
    public static func shouldPrefetch(index: Int, count: Int, threshold: Int = 12) -> Bool {
        count > 0 && index >= count - threshold
    }
}

/// Pure bookkeeping for the library's Search screen.
///
/// The Apple TV keyboard reports one text change per key, so a naive screen
/// spends a round trip to RomM — and an empty grid — on every letter. This
/// planner answers as much of each keystroke as it can from results already on
/// screen: an exact repeat of a term typed earlier, or the results of a shorter
/// prefix of it narrowed locally. Only what it cannot answer becomes a request.
public struct LibrarySearchPlanner {
    public enum Plan: Equatable {
        /// The term is empty. Clear the grid and go back to the resting state.
        case clear
        /// Answered entirely from memory — no request, no spinner.
        case cached([RomMGame])
        /// The server has to be asked. `provisional` is what to show while the
        /// request is in flight: the closest cached prefix narrowed to the new
        /// term. It is exact whenever that prefix's page was not truncated, and
        /// it is replaced by the authoritative response either way.
        case fetch(term: String, provisional: [RomMGame])
    }

    private var cache: [String: [RomMGame]] = [:]
    /// Least-recently-used first, so eviction drops the oldest term.
    private var recency: [String] = []
    private let capacity: Int

    public init(capacity: Int = 32) {
        self.capacity = capacity
    }

    /// Terms are matched case- and whitespace-insensitively so "Zelda ",
    /// "zelda", and "ZELDA" share one cache entry and one request.
    public static func key(for term: String) -> String {
        term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    public mutating func plan(for term: String) -> Plan {
        let key = Self.key(for: term)
        guard !key.isEmpty else { return .clear }
        if let hit = cache[key] {
            touch(key)
            return .cached(hit)
        }
        return .fetch(term: key, provisional: narrowedFromPrefix(of: key))
    }

    public mutating func record(_ games: [RomMGame], for key: String) {
        guard !key.isEmpty else { return }
        cache[key] = games
        touch(key)
        while recency.count > capacity, let oldest = recency.first {
            recency.removeFirst()
            cache.removeValue(forKey: oldest)
        }
    }

    public mutating func reset() {
        cache.removeAll()
        recency.removeAll()
    }

    /// Every match for `key` is also a match for any prefix of it, so the
    /// longest cached prefix is the tightest local answer available.
    private func narrowedFromPrefix(of key: String) -> [RomMGame] {
        let prefix = cache.keys
            .filter { $0.count < key.count && key.hasPrefix($0) }
            .max { $0.count < $1.count }
        guard let prefix, let games = cache[prefix] else { return [] }
        return games.filter { Self.matches($0, key) }
    }

    /// Mirrors what RomM's `search_term` matches on: the game's name and the
    /// name of the file it came from.
    static func matches(_ game: RomMGame, _ key: String) -> Bool {
        game.displayName.lowercased().contains(key)
            || game.fileName.lowercased().contains(key)
    }

    private mutating func touch(_ key: String) {
        recency.removeAll { $0 == key }
        recency.append(key)
    }
}

/// The whole library's searchable metadata, held on the device.
///
/// A RomM library is a few thousand rows of text. Once it has been pulled
/// down, every keystroke can be answered out of memory in well under a frame,
/// which is the difference between search that feels like a filter and search
/// that feels like a web page. The index is built in the background after the
/// library loads; until it is ready the screen falls back to asking the server.
public struct LibrarySearchIndex: Sendable {
    /// Pre-lowercased haystacks. Folding case once per game at build time
    /// rather than once per game per keystroke is most of why this is fast.
    private struct Entry: Sendable {
        let game: RomMGame
        let name: String
        let file: String
    }

    private var entries: [Entry] = []
    public private(set) var isReady = false

    public init() {}

    public init(games: [RomMGame]) {
        entries = games.map {
            Entry(game: $0, name: $0.displayName.lowercased(), file: $0.fileName.lowercased())
        }
        isReady = true
    }

    public var count: Int { entries.count }

    /// Matches ranked so the title you are typing surfaces above the titles
    /// that merely contain those letters somewhere.
    public func results(for term: String, limit: Int) -> [RomMGame] {
        let key = LibrarySearchPlanner.key(for: term)
        guard !key.isEmpty else { return [] }
        return entries
            .compactMap { entry -> (rank: Int, entry: Entry)? in
                guard let rank = Self.rank(entry, key) else { return nil }
                return (rank, entry)
            }
            .sorted {
                $0.rank == $1.rank
                    ? $0.entry.name.localizedStandardCompare($1.entry.name) == .orderedAscending
                    : $0.rank < $1.rank
            }
            .prefix(limit)
            .map { $0.entry.game }
    }

    private static func rank(_ entry: Entry, _ key: String) -> Int? {
        if entry.name.hasPrefix(key) { return 0 }
        // A word inside the title starting with the term — "mario" finding
        // "Super Mario Bros." — beats an incidental mid-word hit.
        if entry.name.contains(" " + key) { return 1 }
        if entry.name.contains(key) { return 2 }
        if entry.file.contains(key) { return 3 }
        return nil
    }
}

public enum GameplayStartupPhase: Equatable {
    case preparing
    case awaitingResumeChoice
    case running

    public var acceptsGameplayInput: Bool { self == .running }
    public var advancesFrames: Bool { self == .running }
}

/// Pure pause bookkeeping for the gameplay surface. The Apple TV remote's Menu
/// press reaches the view on two independent paths — the microGamepad Menu
/// handler and SwiftUI's `onExitCommand` — which can both fire for one physical
/// press once the pause overlay re-enables focus routing. This type debounces so
/// one press yields exactly one pause/resume decision, and it owns the
/// paused flag so the view has a single source of truth to drive frame advance,
/// active-play timing, and focus from.
public struct GameplayPauseState: Equatable {
    public enum MenuOutcome: Equatable {
        case pause
        case resume
        case ignored
    }

    public private(set) var isPaused = false
    private var lastMenuHandledAt: Date?
    private let debounce: TimeInterval

    public init(debounce: TimeInterval = 0.3) {
        self.debounce = debounce
    }

    /// Decides what a Menu press means while the core is running. Presses within
    /// `debounce` of the last handled one are ignored (the double-path guard);
    /// otherwise it toggles between pause and resume based on the current state.
    /// The caller applies the outcome via `setPaused` so this type stays the one
    /// owner of the flag.
    public mutating func menuPress(at now: Date = Date()) -> MenuOutcome {
        if let lastMenuHandledAt, now.timeIntervalSince(lastMenuHandledAt) < debounce {
            return .ignored
        }
        lastMenuHandledAt = now
        return isPaused ? .resume : .pause
    }

    public mutating func setPaused(_ paused: Bool) {
        isPaused = paused
    }
}

/// What the app says when a game is running and no game controller is
/// connected. Games take input from a game controller only — the Siri Remote
/// pauses (Menu) and exits — so without one a title screen simply waits for a
/// Start press that can never come. App Review photographed exactly that and
/// called it a stuck loading bar; the notice exists so the next person sees
/// the cause instead.
struct ControllerRequirementNotice {
    static let title = "Connect a game controller to play"
    static let detail = "Pair an MFi, PlayStation, or Xbox controller in Settings › Remotes and Devices › Bluetooth. The Siri Remote only pauses (Menu) and exits."
    /// Shown on the detail screen beside Play.
    static let detailScreenCaption = "No game controller connected — one is required to play."

    /// The notice belongs on screen only while the core is running and the
    /// game is not paused: the pause menu already explains itself, and before
    /// the first frame the loading label is the message.
    static func isNeeded(connectedControllers: Int, isRunning: Bool, isPaused: Bool) -> Bool {
        connectedControllers == 0 && isRunning && !isPaused
    }
}

/// What the detail screen says about a transfer in flight. Pure state, so the
/// wording — and the rule for when a quiet connection counts as stalled — can
/// be tested without a network.
struct ROMDownloadStatus: Equatable {
    /// Seconds without a new byte before the label stops claiming progress.
    static let stallThreshold: TimeInterval = 5

    private(set) var progress: RomMDownloadProgress
    private(set) var lastByteChange: Date
    private(set) var isStalled = false

    init(progress: RomMDownloadProgress = RomMDownloadProgress(bytesReceived: 0, totalBytes: nil), at now: Date) {
        self.progress = progress
        self.lastByteChange = now
    }

    /// Folds in a report from the download. A changed byte count is activity;
    /// the same count again — including the "attempt N starting" report that
    /// precedes a resumed request's first byte — is not.
    mutating func observe(_ report: RomMDownloadProgress, at now: Date) {
        if report.bytesReceived != progress.bytesReceived {
            lastByteChange = now
            isStalled = false
        }
        progress = report
    }

    /// Re-evaluates the stall flag against the clock. Returns true when it changed.
    @discardableResult
    mutating func refreshStall(at now: Date) -> Bool {
        let stalled = now.timeIntervalSince(lastByteChange) >= Self.stallThreshold
        guard stalled != isStalled else { return false }
        isStalled = stalled
        return true
    }

    /// 0...1 while the total is known; nil draws an indeterminate bar.
    var fraction: Double? { progress.fraction }

    /// The bar's label. A quiet connection is named as such, and a resumed
    /// attempt says so, because a bar that only ever says "Downloading" cannot
    /// tell the user whether anything is happening.
    var title: String {
        if isStalled {
            return progress.isResumed
                ? "Connection dropped — retrying (attempt \(progress.attempt))…"
                : "Waiting for the server…"
        }
        return progress.isResumed ? "Downloading (resumed)" : "Downloading"
    }

    /// The bar's value label: "3.2 MB of 8.4 MB · 38%", or the bytes so far
    /// while the total is unknown.
    var detail: String {
        let received = Self.format(progress.bytesReceived)
        guard let total = progress.totalBytes, total > 0 else { return received }
        let percent = Int((min(1, Double(progress.bytesReceived) / Double(total)) * 100).rounded(.down))
        return "\(received) of \(Self.format(total)) · \(percent)%"
    }

    /// True when the words on screen would differ, so the view redraws only
    /// then — URLSession reports every chunk, far more often than a label needs.
    func differsVisibly(from other: ROMDownloadStatus) -> Bool {
        title != other.title || detail != other.detail
    }

    private static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

/// Drives one ROM acquisition for the detail screen: download, archive
/// expansion, and the failure/cancel paths around them.
///
/// This is a reference type rather than view state because the download reports
/// progress from a URLSession delegate off the main actor, and a `@State`
/// binding cannot be handed across actor boundaries safely.
@MainActor
final class ROMAcquisition: ObservableObject {
    enum Phase: Equatable {
        case idle
        case downloading(ROMDownloadStatus)
        /// Expanding an archive and choosing the entry to boot. No fraction is
        /// available and it is normally brief, so this shows an indeterminate
        /// spinner rather than a bar that would jump.
        case preparing
        case failed(String)

        var isBusy: Bool {
            switch self {
            case .downloading, .preparing: true
            case .idle, .failed: false
            }
        }
    }

    @Published private(set) var phase: Phase = .idle
    private var task: Task<Void, Never>?
    private var stallWatch: Task<Void, Never>?

    func start(
        game: RomMGame,
        file: RomMGameFile,
        core: BundledLibretroCore,
        connection: ServerConnectionCoordinator,
        onReady: @escaping (URL) -> Void
    ) {
        task?.cancel()
        phase = .downloading(ROMDownloadStatus(at: .now))
        watchForStall()
        task = Task { [weak self] in
            defer { self?.stallWatch?.cancel() }
            do {
                let romURL = try await connection.romURL(
                    for: game,
                    file: file,
                    core: core,
                    progress: { [weak self] report in self?.report(report) }
                )
                guard !Task.isCancelled else { return }
                self?.phase = .idle
                onReady(romURL)
            } catch is CancellationError {
                self?.phase = .idle
            } catch {
                guard !Task.isCancelled else { return }
                Analytics.shared.trackCoreError(.romUnavailable, core: core)
                self?.phase = .failed(error.localizedDescription)
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        stallWatch?.cancel()
        stallWatch = nil
        phase = .idle
    }

    #if DEBUG
    /// Puts the detail screen in a phase a UI test cannot reach without a
    /// server to download from (`ROMDetailFixture.phaseKey`).
    func setPhaseForUITesting(_ name: String) {
        switch name {
        case "downloading": phase = .downloading(ROMDownloadStatus(at: .now))
        case "preparing": phase = .preparing
        case "failed":
            phase = .failed(
                "The server did not answer. Check that RomM is running and that this Apple TV is on the same network, then try again."
            )
        default: break
        }
    }
    #endif

    /// Called from the download's reporting queue.
    private nonisolated func report(_ report: RomMDownloadProgress) {
        Task { @MainActor [weak self] in
            guard let self, case var .downloading(status) = phase else { return }
            if report.isComplete {
                // The bytes are in; what remains is expansion.
                stallWatch?.cancel()
                phase = .preparing
                return
            }
            let before = status
            status.observe(report, at: .now)
            guard status.differsVisibly(from: before) else { return }
            phase = .downloading(status)
        }
    }

    /// Once a second, decides whether the bar should stop claiming progress. A
    /// relay that has gone quiet looks identical to a slow server until the
    /// label says which it is.
    private func watchForStall() {
        stallWatch?.cancel()
        stallWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, case var .downloading(status) = self.phase else { return }
                if status.refreshStall(at: .now) {
                    self.phase = .downloading(status)
                }
            }
        }
    }
}

/// Where a launch with nothing set up begins.
///
/// With no server saved there is exactly one useful thing to do, so the app
/// opens the connection screen instead of waiting on Home for the "Connect to
/// RomM" card to be found — a step App Review's notes had to spell out
/// (December 2026). Back still leads to Home. UI tests choose their own
/// starting screen through `CHANNEL3_UI_TEST_*`, so any of those switches
/// turns this off.
enum FirstLaunchRouting {
    static func opensConnectionScreen(
        environment: [String: String],
        savedServerAddress: String,
        isPaired: Bool
    ) -> Bool {
        guard !environment.keys.contains(where: { $0.hasPrefix("CHANNEL3_UI_TEST_") }) else { return false }
        return !isPaired && savedServerAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct LibraryView: View {
    private struct GameLaunch: Identifiable {
        let id = UUID()
        let game: RomMGame
        let core: BundledLibretroCore
        let romURL: URL
        /// A RomM save state the user picked on the detail screen, or nil for
        /// the usual newest-state prompt.
        let resumeState: RomMState?
    }

    private enum Destination: String, CaseIterable, Identifiable {
        case home = "Home"
        case platforms = "Platforms"
        case collections = "Collections"
        case search = "Search"
        case settings = "Settings"

        var id: String { rawValue }
        var icon: String {
            switch self {
            case .home: "house.fill"
            case .platforms: "square.grid.2x2.fill"
            case .collections: "rectangle.stack.fill"
            case .search: "magnifyingglass"
            case .settings: "gearshape.fill"
            }
        }
    }

    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @State private var destination: Destination = .home
    @State private var showingControllerSettings = false
    @State private var showingLegal = false
    @State private var showingVideoSettings = false
    @State private var showingServerConnection: Bool
    @State private var checkedFirstLaunch = false
    @State private var searchTerm = ""
    @FocusState private var searchFieldFocused: Bool
    @State private var selectedPlatform: RomMPlatform?
    @State private var selectedCollection: RomMCollection?
    @State private var activeGame: GameLaunch?
    @State private var detailGame: RomMGame?
    @State private var browseSort: LibrarySort = .name
    @State private var browseFilter: LibraryFilter = .all
    @AppStorage(StorageKey.autoSaveResume) private var autoSaveResume = true
    @AppStorage(StorageKey.showBezels) private var showBezels = true
    @AppStorage(StorageKey.playVideoPreviews) private var playVideoPreviews = true

    init() {
        _showingServerConnection = State(
            initialValue: ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] == "1"
        )
        _showingControllerSettings = State(
            initialValue: ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_SHOW_CONTROLLER_SETTINGS"] == "1"
        )
        #if DEBUG
        if let probe = ProcessInfo.processInfo.environment["CHANNEL3_UI_TEST_GAMEPLAY_PROBE"],
           let launch = Self.uiTestGameplayProbe(probe) {
            _activeGame = State(initialValue: launch)
        }
        if let spec = ProcessInfo.processInfo.environment[ROMDetailFixture.environmentKey],
           let game = ROMDetailFixture.game(spec) {
            _detailGame = State(initialValue: game)
        }
        #endif
    }

    #if DEBUG
    /// Starts straight into gameplay for the UI tests, with no server and no
    /// ROM: `core:extension:bytes` (for example `stella2014:a26:4096`) names
    /// a bundled core and the size of the zero-filled, content-free file to
    /// hand it — the same probe the core smoke tests use. Nothing here ships:
    /// the file is written under Caches and the game record never reaches a
    /// server because none is paired.
    private static func uiTestGameplayProbe(_ spec: String) -> GameLaunch? {
        let parts = spec.split(separator: ":").map(String.init)
        guard parts.count == 3, let core = BundledLibretroCore(rawValue: parts[0]), let bytes = Int(parts[2]), bytes > 0 else {
            return nil
        }
        let directory = LibraryGameView.emulatorStorageDirectory(named: "UITestProbes")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let romURL = directory.appending(path: "probe.\(parts[1])", directoryHint: .notDirectory)
        do {
            try Data(repeating: 0, count: bytes).write(to: romURL, options: .atomic)
        } catch {
            return nil
        }
        let json = """
        {"id": 424242, "name": "Probe Cartridge", "fs_name_no_tags": "probe.\(parts[1])",
         "platform_display_name": "Probe Platform", "platform_slug": "ui-test-probe", "created_at": "", "files": []}
        """
        guard let game = try? JSONDecoder().decode(RomMGame.self, from: Data(json.utf8)) else { return nil }
        return GameLaunch(game: game, core: core, romURL: romURL, resumeState: nil)
    }
    #endif

    var body: some View {
        ZStack {
            NavigationStack {
                ZStack {
                    libraryBackground
                    HStack(spacing: 0) {
                        sidebar
                        Divider().opacity(0.28)
                        content
                    }
                }
                .ignoresSafeArea(edges: .bottom)
                .navigationDestination(isPresented: $showingControllerSettings) {
                    ControllerSettingsView()
                }
                .navigationDestination(isPresented: $showingLegal) {
                    LegalView()
                }
                .navigationDestination(isPresented: $showingVideoSettings) {
                    VideoSettingsView()
                }
                .navigationDestination(isPresented: $showingServerConnection) {
                    ServerConnectionView()
                }
                // `navigationDestination(item:)` pops back to the exact card the
                // user came from, so grid position and focus survive the round
                // trip into details and back.
                .navigationDestination(item: $detailGame) { game in
                    ROMDetailView(
                        game: game,
                        support: support(for: game)
                    ) { core, romURL, resumeState in
                        activeGame = GameLaunch(game: game, core: core, romURL: romURL, resumeState: resumeState)
                    }
                }
            }
            // The library stays in the hierarchy under a running game so the
            // round trip back lands on the same card, but it must not take
            // focus: the pause menu's pages have an edge the focus engine would
            // otherwise step past, straight into the hidden sidebar.
            .disabled(activeGame != nil)
            .accessibilityHidden(activeGame != nil)

            // Keep gameplay inside the root GCEventViewController's hosted
            // hierarchy. A SwiftUI fullScreenCover creates another hosting
            // controller, so tvOS routes controller presses back through UIKit
            // instead of updating the low-level GCExtendedGamepad profile.
            if let launch = activeGame {
                LibraryGameView(
                    game: launch.game,
                    core: launch.core,
                    romURL: launch.romURL,
                    resumeState: launch.resumeState,
                    onDismiss: { activeGame = nil }
                )
                .zIndex(1)
            }
        }
        .overlay(alignment: .top) { batterySyncBanner }
        .animation(.easeInOut(duration: 0.25), value: connection.assetSyncStatus)
        .task {
            if !checkedFirstLaunch {
                checkedFirstLaunch = true
                if activeGame == nil, FirstLaunchRouting.opensConnectionScreen(
                    environment: ProcessInfo.processInfo.environment,
                    savedServerAddress: connection.serverAddress,
                    isPaired: connection.isPaired
                ) {
                    showingServerConnection = true
                }
            }
            await connection.discoverIfNeeded()
        }
    }

    /// Transient battery-save durability banner. Only shown in the library
    /// (not over gameplay), so returning from a game surfaces the sync result.
    @ViewBuilder private var batterySyncBanner: some View {
        if activeGame == nil, let status = connection.assetSyncStatus {
            HStack(spacing: 14) {
                if status.isSyncing {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: status.isPending ? "exclamationmark.icloud.fill" : "checkmark.icloud.fill")
                        .foregroundStyle(status.isPending ? .yellow : .green)
                }
                Text(status.message)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
            .background(.black.opacity(0.82), in: Capsule())
            .padding(.top, 48)
            .transition(.move(edge: .top).combined(with: .opacity))
            .zIndex(2)
        }
    }

    private var libraryBackground: some View {
        ZStack {
            BrandPalette.background
            RadialGradient(
                colors: [BrandPalette.glow.opacity(0.25), .clear],
                center: .topLeading,
                startRadius: 40,
                endRadius: 900
            )
        }
        .ignoresSafeArea()
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Image("Channel3Mark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 58, height: 58)
                Text("Channel 3")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
            }
            .padding(.bottom, 22)

            ForEach(Destination.allCases) { item in
                Button {
                    destination = item
                    selectedPlatform = nil
                    selectedCollection = nil
                    connection.clearBrowse()
                } label: {
                    HStack(spacing: 18) {
                        Image(systemName: item.icon)
                            .frame(width: 32)
                        Text(item.rawValue)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer()
                    }
                    .font(.system(size: 30, weight: destination == item ? .bold : .medium))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .foregroundStyle(destination == item ? .white : .secondary)
                    .background(
                        destination == item ? BrandPalette.accentDeep.opacity(0.65) : .clear,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("nav-\(item.rawValue.lowercased())")
            }

            Spacer()

            Button {
                showingServerConnection = true
            } label: {
                HStack(spacing: 14) {
                    Circle()
                        .fill(connection.isPaired ? .green : .orange)
                        .frame(width: 12, height: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(connection.isPaired ? "Library connected" : "Pair with RomM")
                            .font(.system(size: 23, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(connection.connectedHeartbeat?.origin.url.host ?? "Set up your server")
                            .font(.system(size: 16))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                }
                .padding(16)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("connect-romm-server")
        }
        .padding(.leading, 48)
        .padding(.trailing, 28)
        .padding(.vertical, 48)
        .frame(width: 410)
    }

    @ViewBuilder
    private var content: some View {
        switch destination {
        case .home: homeView
        case .platforms: platformsView
        case .collections: collectionsView
        case .search: searchView
        case .settings: settingsView
        }
    }

    private var homeView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 42) {
                sectionHeader("Home", subtitle: "Your RomM library, made for the big screen")

                if !connection.isPaired {
                    onboardingHero
                } else {
                    libraryStatus
                    if let featured = playable(connection.continuePlaying).first
                        ?? playable(connection.recentlyAdded).first {
                        featuredHero(featured)
                    }
                    surpriseMeButton
                    gameShelf("Continue Playing", games: playable(connection.continuePlaying))
                    gameShelf("Recently Added", games: playable(connection.recentlyAdded))
                    gameShelf("Favorites", games: playable(connection.favorites))
                    gameShelf("Now Playing", games: playable(connection.nowPlaying))
                    gameShelf("Backlog", games: playable(connection.backlog))
                    platformShelf
                    collectionShelf
                }
            }
            .padding(.horizontal, 58)
            .padding(.vertical, 50)
        }
    }

    /// Random-pick entry point, shown only against RomM 5.2 and newer.
    ///
    /// The capability is settled before the library ever renders — it comes
    /// from the heartbeat that pairing already required — so the row does not
    /// appear or disappear next to a control the user is focused on. The
    /// spinner's space is reserved rather than inserted for the same reason.
    @ViewBuilder private var surpriseMeButton: some View {
        if connection.supports(.randomGame) {
            Button {
                Task {
                    if let game = await connection.pickRandomGame() { detailGame = game }
                }
            } label: {
                HStack(spacing: 22) {
                    Image(systemName: "dice.fill")
                        .font(.system(size: 40, weight: .semibold))
                        .frame(width: 56)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Surprise Me")
                            .font(.title2.bold())
                        Text(surpriseMeSubtitle)
                            .font(.callout)
                            .foregroundStyle(surpriseMeSubtitleColor)
                            // Reserved rather than measured: a two-line failure
                            // message must not grow the row the user is focused
                            // on when a pick fails.
                            .lineLimit(2, reservesSpace: true)
                    }
                    Spacer()
                    ProgressView()
                        .opacity(connection.randomPickState.isPicking ? 1 : 0)
                }
                .padding(.horizontal, 30)
                .padding(.vertical, 24)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .focusRing(cornerRadius: 26)
            }
            .buttonStyle(CardFocusStyle(scale: 1.02))
            .raisedWhenFocused()
            .accessibilityIdentifier("home-surprise-me")
        }
    }

    private var surpriseMeSubtitle: String {
        switch connection.randomPickState {
        case .idle: "Pick a game at random from your whole library"
        case .picking: "Picking a game…"
        case let .failed(message): message
        }
    }

    private var surpriseMeSubtitleColor: Color {
        if case .failed = connection.randomPickState { return .orange }
        return .secondary
    }

    private var onboardingHero: some View {
        Button {
            showingServerConnection = true
        } label: {
            HStack(spacing: 42) {
                ZStack {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .fill(BrandPalette.accentGradient)
                    Image(systemName: connection.connectedHeartbeat == nil ? "server.rack" : "qrcode")
                        .font(.system(size: 100, weight: .semibold))
                }
                .frame(width: 270, height: 270)

                VStack(alignment: .leading, spacing: 15) {
                    Text(connection.connectedHeartbeat == nil ? "Bring your RomM library to Apple TV" : "One scan away from your library")
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.leading)
                    Text(connection.connectedHeartbeat == nil
                         ? "Connect to your RomM 5 server, then approve this Apple TV without typing a password."
                         : "Your server is verified. Display a QR code and approve this Apple TV from RomM on another device.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                    Label(connection.connectedHeartbeat == nil ? "Connect to RomM" : "Start secure pairing", systemImage: "arrow.right.circle.fill")
                        .font(.title2.bold())
                        .padding(.top, 8)
                }
                Spacer()
            }
            .padding(34)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 34, style: .continuous))
            .focusRing(cornerRadius: 34)
        }
        .buttonStyle(CardFocusStyle(scale: 1.02))
        .raisedWhenFocused()
        .accessibilityIdentifier("home-pair-romm")
    }

    @ViewBuilder
    private var libraryStatus: some View {
        switch connection.libraryState {
        case .locked:
            EmptyView()
        case .loading:
            HStack(spacing: 18) {
                ProgressView()
                Text("Loading your library…").font(.title3)
            }
        case .loaded:
            EmptyView()
        case let .failed(message):
            Button { connection.refreshLibrary() } label: {
                Label("\(message)  Try Again", systemImage: "arrow.clockwise")
                    .foregroundStyle(.orange)
            }
        }
    }

    private func featuredHero(_ game: RomMGame) -> some View {
        let support = support(for: game)
        return Button { detailGame = game } label: {
            ZStack(alignment: .bottomLeading) {
                // The backdrop is the cover blurred into a wash of its own
                // colours, so a portrait box is never stretched into a banner
                // and the inset cover sits on something that matches it. (A
                // blurred title screen was tried first; most 8-bit title
                // screens are black, and the banner went with them.)
                RomMArtwork(
                    path: game.coverPath ?? game.media.stillPath,
                    cornerRadius: 0,
                    maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize,
                    placeholderSeed: game.platformSlug
                )
                    .frame(maxWidth: .infinity)
                    .frame(height: 360)
                    // Grown before blurring so the softened edge falls outside
                    // the clip instead of fading to the background inside it.
                    .scaleEffect(1.15)
                    .blur(radius: 26)
                    .overlay(.black.opacity(0.28))
                    .overlay {
                        if support.isPlayable {
                            FocusVideoPreview(path: game.media.videoPath, cornerRadius: 32)
                        }
                    }
                    .unplayableShading(support.isPlayable)
                    .overlay {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.85)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                HStack(alignment: .bottom, spacing: 30) {
                    RomMArtwork(
                        path: game.coverPath,
                        cornerRadius: 16,
                        maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize,
                        placeholderTitle: game.displayName,
                        placeholderSubtitle: game.platformName,
                        placeholderSeed: game.platformSlug
                    )
                    .frame(width: 210, height: 280)
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(game.platformName.uppercased())
                            .font(.caption.bold())
                            .tracking(2)
                            .foregroundStyle(.white.opacity(0.82))
                        Text(game.displayName)
                            .font(.system(size: 42, weight: .bold, design: .rounded))
                            .lineLimit(2)
                        if let reason = support.shortReason {
                            Label(reason, systemImage: "slash.circle")
                                .font(.headline)
                                .foregroundStyle(.orange)
                        } else {
                            Label("View Game", systemImage: "play.circle.fill")
                                .font(.headline)
                        }
                    }
                    .padding(.bottom, 6)
                }
                .foregroundStyle(.white)
                .padding(34)
            }
            .frame(height: 360)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .focusRing(cornerRadius: 32)
        }
        .buttonStyle(CardFocusStyle(scale: 1.02))
        .raisedWhenFocused()
        .disabled(!support.isPlayable)
        .contextMenu { if support.isPlayable { GameActionMenu(game: game) } }
    }

    @ViewBuilder
    private func gameShelf(_ title: String, games: [RomMGame]) -> some View {
        if !games.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                Text(title).font(.title2.bold())
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 24) {
                        ForEach(games) { game in
                            GameCard(
                                game: game,
                                support: support(for: game)
                            ) { detailGame = game }
                                .frame(width: 235)
                        }
                    }
                    .padding(.vertical, 16)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    /// Only platforms this build can play; see `playablePlatforms(_:)`.
    private var visiblePlatforms: [RomMPlatform] {
        playablePlatforms(connection.platforms)
    }

    /// Only games this build can play, judged with the server's platform list
    /// so firmware uploaded to RomM counts; see `playableGames(_:platforms:)`.
    private func playable(_ games: [RomMGame]) -> [RomMGame] {
        playableGames(games, platforms: connection.platforms)
    }

    private func support(for game: RomMGame) -> PlatformSupport {
        platformSupport(forGame: game, platforms: connection.platforms)
    }

    @ViewBuilder
    private var platformShelf: some View {
        if !visiblePlatforms.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                Text("Platforms").font(.title2.bold())
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 22) {
                        ForEach(visiblePlatforms.prefix(12)) { platform in
                            PlatformCard(
                                platform: platform,
                                support: platformSupport(for: platform)
                            ) {
                                destination = .platforms
                                openPlatform(platform)
                            }
                            .frame(width: 280)
                        }
                    }
                    .padding(.vertical, 14)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    @ViewBuilder
    private var collectionShelf: some View {
        if !connection.collections.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                Text("Collections").font(.title2.bold())
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 22) {
                        ForEach(connection.collections.prefix(12)) { collection in
                            CollectionCard(collection: collection) {
                                destination = .collections
                                openCollection(collection)
                            }
                            .frame(width: 300)
                        }
                    }
                    .padding(.vertical, 14)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var platformsView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 32) {
                if let platform = selectedPlatform {
                    detailHeader(title: platform.displayName, subtitle: gameCountLabel(platform.romCount)) {
                        selectedPlatform = nil
                        connection.clearBrowse()
                    }
                    browseControls { connection.browse(platform: platform, sort: browseSort, filter: browseFilter) }
                    browseContent(
                        hero: connection.browseHero,
                        retry: { connection.browse(platform: platform, sort: browseSort, filter: browseFilter) }
                    )
                } else {
                    sectionHeader("Platforms", subtitle: "Browse your library by system")
                    if visiblePlatforms.isEmpty {
                        librarySectionPlaceholder(section: "platforms")
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 26)], spacing: 26) {
                            ForEach(visiblePlatforms) { platform in
                                PlatformCard(
                                    platform: platform,
                                    support: platformSupport(for: platform)
                                ) {
                                    openPlatform(platform)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 58)
            .padding(.vertical, 50)
        }
    }

    private var collectionsView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 32) {
                if let collection = selectedCollection {
                    detailHeader(title: collection.name, subtitle: gameCountLabel(collection.romCount)) {
                        selectedCollection = nil
                        connection.clearBrowse()
                    }
                    browseControls { connection.browse(collection: collection, sort: browseSort, filter: browseFilter) }
                    browseContent(retry: { connection.browse(collection: collection, sort: browseSort, filter: browseFilter) })
                } else {
                    sectionHeader("Collections", subtitle: "Your hand-picked groups and playlists")
                    if connection.collections.isEmpty {
                        librarySectionPlaceholder(section: "collections")
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 26)], spacing: 26) {
                            ForEach(connection.collections) { collection in
                                CollectionCard(collection: collection) {
                                    openCollection(collection)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 58)
            .padding(.vertical, 50)
        }
    }

    /// The search field lives outside the scrolling results deliberately. When
    /// it sat inside the same lazy stack, every arriving result relaid out and
    /// re-identified the field underneath the tvOS keyboard, which dropped
    /// focus and dismissed the keyboard after the first letter or two.
    private var searchView: some View {
        VStack(alignment: .leading, spacing: 28) {
            sectionHeader("Search", subtitle: "Find any game in your RomM library")
            searchField
            searchResultsArea
        }
        .padding(.horizontal, 58)
        .padding(.vertical, 50)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: searchTerm) { _, value in connection.search(value) }
    }

    private var searchField: some View {
        HStack(spacing: 20) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(.secondary)
            TextField("Game title", text: $searchTerm)
                .font(.title2)
                .focused($searchFieldFocused)
                .onSubmit { connection.search(searchTerm, immediate: true) }
                .accessibilityIdentifier("library-search-field")
            // Held in the layout at a fixed width rather than inserted and
            // removed, so the field beside it never moves mid-keystroke.
            ProgressView()
                .opacity(connection.isSearching ? 1 : 0)
                .frame(width: 44)
        }
        .padding(20)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onAppear { searchFieldFocused = true }
    }

    private var visibleSearchResults: [RomMGame] {
        playable(connection.searchResults)
    }

    private var searchResultsArea: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                if visibleSearchResults.isEmpty {
                    searchPlaceholder
                } else {
                    Text(searchResultSummary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    gameGrid(visibleSearchResults)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var searchResultSummary: String {
        gameCountLabel(visibleSearchResults.count)
    }

    @ViewBuilder private var searchPlaceholder: some View {
        switch connection.searchState {
        case .idle:
            ContentUnavailableView("Search your games", systemImage: "magnifyingglass", description: Text("Enter a title to begin."))
        case .searching:
            // Never "no results" while a request is still out: the answer is
            // not in yet, and saying otherwise flickers on every keystroke.
            HStack(spacing: 18) {
                ProgressView()
                Text("Searching…").foregroundStyle(.secondary)
            }
            .padding(.vertical, 40)
        case .results:
            ContentUnavailableView.search(text: searchTerm)
        case let .failed(message):
            ContentUnavailableView("Search unavailable", systemImage: "exclamationmark.triangle", description: Text(message))
        }
    }

    private var settingsView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 34) {
                sectionHeader("Settings", subtitle: "Server, controller, and video settings")

                SettingsRow(
                    icon: "server.rack",
                    color: BrandPalette.accent,
                    title: connection.isPaired ? "RomM library connected" : "Connect and pair RomM",
                    subtitle: connection.connectedHeartbeat?.origin.description ?? "Add your RomM 5 server"
                ) { showingServerConnection = true }
                .accessibilityIdentifier("settings-romm-server")

                SettingsRow(
                    icon: "gamecontroller.fill",
                    color: BrandPalette.accent,
                    title: "Controller Mapping",
                    subtitle: "Configure Start, Select, and inspect controller input"
                ) { showingControllerSettings = true }
                .accessibilityIdentifier("controller-mapping")

                SettingsRow(
                    icon: "aspectratio.fill",
                    color: .teal,
                    title: "Video",
                    subtitle: "Aspect ratio, integer scaling, and smoothing, with per-platform overrides"
                ) { showingVideoSettings = true }
                .accessibilityIdentifier("settings-video")

                SettingsRow(
                    icon: "hand.raised.fill",
                    color: .green,
                    title: "Privacy & Legal",
                    subtitle: "Usage sharing, privacy, licenses, and source code"
                ) { showingLegal = true }
                .accessibilityIdentifier("settings-privacy-legal")

                Text("Gameplay")
                    .font(.title2.bold())
                    .padding(.top, 10)

                SettingsToggleRow(
                    icon: "arrow.clockwise.circle.fill",
                    color: BrandPalette.accent,
                    title: "Auto save & resume",
                    subtitle: "Saves your place when you leave a game and picks it back up next time. Off: every launch starts fresh and save slots are used by hand.",
                    isOn: $autoSaveResume
                )
                .accessibilityIdentifier("settings-auto-save-resume")

                SettingsToggleRow(
                    icon: "tv.fill",
                    color: .orange,
                    title: "Show bezels during play",
                    subtitle: "Frames the game with the system's scraped bezel instead of black bars.",
                    isOn: $showBezels
                )

                SettingsToggleRow(
                    icon: "play.rectangle.fill",
                    color: .pink,
                    title: "Play video previews",
                    subtitle: "Plays a muted gameplay clip over a game's cover after it has been highlighted for a second.",
                    isOn: $playVideoPreviews
                )

                Text("Independent RomM client • AGPL-3.0-only")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 18)
            }
            .padding(.horizontal, 58)
            .padding(.vertical, 50)
        }
    }

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 48, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }

    private func detailHeader(title: String, subtitle: String, back: @escaping () -> Void) -> some View {
        HStack(spacing: 24) {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.title2.bold())
                    .frame(width: 52, height: 52)
                    .background(.white.opacity(0.1), in: Circle())
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 42, weight: .bold, design: .rounded))
                Text(subtitle).foregroundStyle(.secondary)
            }
        }
    }

    private func openPlatform(_ platform: RomMPlatform) {
        browseSort = .name
        browseFilter = .all
        selectedPlatform = platform
        connection.browse(platform: platform)
    }

    private func openCollection(_ collection: RomMCollection) {
        browseSort = .name
        browseFilter = .all
        selectedCollection = collection
        connection.browse(collection: collection)
    }

    /// Sort and filter chips for a platform or collection. The row is always
    /// present at a fixed height, so changing a chip never moves the grid —
    /// or the chip under focus.
    private func browseControls(reload: @escaping () -> Void) -> some View {
        HStack(spacing: 14) {
            ForEach(LibrarySort.allCases) { sort in
                BrowseChip(title: sort.title, icon: nil, isSelected: browseSort == sort) {
                    guard browseSort != sort else { return }
                    browseSort = sort
                    reload()
                }
                .accessibilityIdentifier("browse-sort-\(sort.rawValue)")
            }
            Image(systemName: "line.3.horizontal.decrease")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
            ForEach(LibraryFilter.allCases) { filter in
                BrowseChip(title: filter.title, icon: nil, isSelected: browseFilter == filter) {
                    guard browseFilter != filter else { return }
                    browseFilter = filter
                    reload()
                }
                .accessibilityIdentifier("browse-filter-\(filter.rawValue)")
            }
            Spacer()
        }
        .frame(height: 64)
    }

    private func gameGrid(_ games: [RomMGame], pagesBrowse: Bool = false) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 26)], spacing: 32) {
            ForEach(Array(games.enumerated()), id: \.element.id) { index, game in
                GameCard(
                    game: game,
                    support: support(for: game)
                ) { detailGame = game }
                .onAppear {
                    // Ask for the next page a screen or so before the end,
                    // so a long platform scrolls without a visible stop.
                    if pagesBrowse, BrowsePaging.shouldPrefetch(index: index, count: games.count) {
                        connection.loadMoreBrowseResults()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func browseContent(hero: RomMGame? = nil, retry: @escaping () -> Void) -> some View {
        let results = playable(connection.browseResults)
        let hero = hero.flatMap { playable([$0]).first }
        switch libraryBrowsePresentation(
            state: connection.browseState,
            hasResults: !results.isEmpty
        ) {
        case .loading:
            HStack(spacing: 18) {
                ProgressView()
                Text("Loading games…").font(.title3)
            }
            .accessibilityIdentifier("browse-loading")
        case .games:
            if let hero {
                featuredHero(hero)
            }
            gameGrid(results, pagesBrowse: true)
            // Reserved rather than inserted, so the last row never shifts
            // under focus when a page arrives.
            HStack(spacing: 14) {
                ProgressView()
                Text("Loading more…").foregroundStyle(.secondary)
            }
            .opacity(connection.browseIsLoadingMore ? 1 : 0)
            .frame(height: 40)
            .accessibilityIdentifier("browse-loading-more")
        case .empty:
            ContentUnavailableView(
                "No games found",
                systemImage: "gamecontroller",
                description: Text("RomM did not return any games for this selection.")
            )
        case let .failed(message):
            Button(action: retry) {
                Label("\(message)  Try Again", systemImage: "arrow.clockwise")
                    .foregroundStyle(.orange)
            }
            .accessibilityIdentifier("browse-retry")
        }
    }

    @ViewBuilder
    private func librarySectionPlaceholder(section: String) -> some View {
        switch connection.libraryState {
        case .loading:
            HStack(spacing: 18) {
                ProgressView()
                Text("Loading \(section)…").font(.title3)
            }
            .accessibilityIdentifier("\(section)-loading")
        case let .failed(message):
            Button { connection.refreshLibrary() } label: {
                Label("\(message)  Try Again", systemImage: "arrow.clockwise")
                    .foregroundStyle(.orange)
            }
        case .loaded:
            ContentUnavailableView(
                "No \(section) available",
                systemImage: "rectangle.stack.badge.minus",
                description: Text("This can be an empty library or a permission your RomM account did not approve.")
            )
        case .locked:
            ContentUnavailableView(
                "Pair with RomM first",
                systemImage: "lock.fill",
                description: Text("Open Home to connect this Apple TV to your library.")
            )
        }
    }

}

/// Whether this build can actually play a RomM platform, and why not when it
/// cannot.
///
/// Since build 43 the library shows only what this build can play: platforms
/// and games whose support is not `.supported` are filtered out of every shelf,
/// grid, hero, and search result by `playablePlatforms(_:)` /
/// `playableGames(_:)`. Builds 32–42 showed them shaded and unfocusable with
/// the reason on the card; the maintainer reversed that on September 16, 2026,
/// so a system Channel 3 cannot run is simply absent. The unplayable cases and
/// their explanations remain for the ROM detail screen and the launch guard,
/// which can still be reached with a game the filter never saw (a deep link,
/// a stale navigation state, a server that changed under the app).
public enum PlatformSupport: Equatable {
    /// A qualified core for this platform ships in this build.
    case supported(BundledLibretroCore)
    /// RomM's EmulatorJS catalogue names a core for this platform, but that core
    /// has not cleared the project's source, licensing, tvOS build, and runtime
    /// gates, so it is not in the bundle.
    case coreNotBundled(BundledLibretroCore)
    /// The core ships and loads, but cannot boot a game without firmware Channel 3
    /// does not distribute and gives the user no way to supply. Blocking here
    /// is the whole point: these cores accept the ROM and then render nothing,
    /// so without this case the platform looks playable and fails silently.
    case requiresBIOS(BundledLibretroCore)
    /// No core is mapped for the platform at all.
    case unmappedPlatform

    public var core: BundledLibretroCore? {
        switch self {
        case let .supported(core), let .coreNotBundled(core), let .requiresBIOS(core): core
        case .unmappedPlatform: nil
        }
    }

    public var isPlayable: Bool {
        if case .supported = self { return true }
        return false
    }

    /// Terse caption for a shaded card, where there is room for a few words.
    public var shortReason: String? {
        switch self {
        case .supported: nil
        case .coreNotBundled: "Core not in this build"
        case .requiresBIOS: "Needs BIOS files"
        case .unmappedPlatform: "No bundled core"
        }
    }

    /// Full explanation for the detail screen and the launch-guard alert.
    public func explanation(platformName: String) -> String? {
        switch self {
        case .supported:
            nil
        case let .coreNotBundled(core) where core.requiresHardwareRenderer:
            "\(core.displayName) supports \(platformName) in RomM's EmulatorJS catalogue, but its renderer needs graphics support Channel 3 does not have on Apple TV yet."
        case let .coreNotBundled(core):
            "\(core.displayName) supports \(platformName) in RomM's EmulatorJS catalogue, but that tvOS core is not bundled in this build yet."
        case let .requiresBIOS(core):
            """
            \(core.displayName) cannot start \(platformName) without console \
            firmware (\(core.requiredBIOSFileNames.joined(separator: " or "))). \
            Channel 3 does not distribute BIOS files, so this platform cannot be \
            played in this build.
            """
        case .unmappedPlatform:
            "No bundled Libretro core is available for \(platformName)."
        }
    }
}

public func platformSupport(
    forRomMPlatformSlug platformSlug: String,
    in bundle: Bundle = .main
) -> PlatformSupport {
    guard let core = bundledCore(forRomMPlatformSlug: platformSlug) else { return .unmappedPlatform }
    guard core.isAvailable(in: bundle) else { return .coreNotBundled(core) }
    // A hardware-rendered core can be in the bundle for qualification before
    // the host can drive its renderer; to the player it is still not there.
    guard !core.requiresHardwareRenderer else { return .coreNotBundled(core) }
    // Firmware is checked after availability: "the core is missing" is the more
    // basic fact, and a core that is not in the build cannot want a BIOS.
    return core.requiresExternalBIOS ? .requiresBIOS(core) : .supported(core)
}

/// RomM reports a platform's API slug and its filesystem slug, and installs vary
/// in which one matches the catalogue. Try the API slug first, then fall back to
/// the filesystem slug so a library organised by folder name is not written off
/// as unsupported.
public func platformSupport(
    for platform: RomMPlatform,
    in bundle: Bundle = .main
) -> PlatformSupport {
    let bySlug = platformSupport(forRomMPlatformSlug: platform.slug, in: bundle)
    var resolved = bySlug
    if bySlug.core == nil, let fsSlug = platform.fsSlug, !fsSlug.isEmpty {
        let byFileSystemSlug = platformSupport(forRomMPlatformSlug: fsSlug, in: bundle)
        if byFileSystemSlug.core != nil { resolved = byFileSystemSlug }
    }
    // A BIOS-dependent core is playable when the user has uploaded the
    // firmware to RomM: the platform payload lists it, and the launch path
    // stages it into the core's system directory (build 44). "Working in
    // RomM" is exactly the condition, since RomM's own player reads the same
    // files.
    if case let .requiresBIOS(core) = resolved,
       !platform.firmware(matching: core.requiredBIOSFileNames).isEmpty {
        return .supported(core)
    }
    return resolved
}

/// Support for a game, which RomM describes only by platform slug. The
/// platform list carries what the slug alone cannot: the firmware uploaded
/// to RomM. Falls back to the slug when the platforms have not loaded yet, so
/// a BIOS-dependent game is hidden rather than shown until they do.
public func platformSupport(
    forGame game: RomMGame,
    platforms: [RomMPlatform],
    in bundle: Bundle = .main
) -> PlatformSupport {
    if let platform = platforms.first(where: { $0.slug == game.platformSlug })
        ?? platforms.first(where: { $0.fsSlug == game.platformSlug }) {
        return platformSupport(for: platform, in: bundle)
    }
    return platformSupport(forRomMPlatformSlug: game.platformSlug, in: bundle)
}

/// The platforms the library shows: only those a bundled, licensed core can
/// play in this build. Anything else — a core deliberately not bundled, a core
/// that needs firmware Channel 3 does not ship, or a platform RomM's catalogue
/// has no core for — is left out entirely rather than shown shaded.
public func playablePlatforms(_ platforms: [RomMPlatform], in bundle: Bundle = .main) -> [RomMPlatform] {
    platforms.filter { platformSupport(for: $0, in: bundle).isPlayable }
}

/// The games the library shows, by the same rule as `playablePlatforms(_:)`.
/// Support is resolved once per distinct slug: `isAvailable(in:)` is a file
/// stat, and a browse page can hold hundreds of games from one platform.
public func playableGames(
    _ games: [RomMGame],
    platforms: [RomMPlatform] = [],
    in bundle: Bundle = .main
) -> [RomMGame] {
    var playableBySlug: [String: Bool] = [:]
    return games.filter { game in
        if let known = playableBySlug[game.platformSlug] { return known }
        let playable = platformSupport(forGame: game, platforms: platforms, in: bundle).isPlayable
        playableBySlug[game.platformSlug] = playable
        return playable
    }
}

/// Orders a RomM entry's files by how likely each is to be the one to boot,
/// best first, and drops the files that never hold content.
///
/// A RomM entry is whatever was uploaded: a multi-disc set, a ROM beside its
/// manual and cover scan, or a single file. The previous launch path took
/// `files.first(where: \.isTopLevel) ?? files.first` and gave no way to correct
/// it, so a two-disc game booted whichever disc RomM happened to list first.
/// Ranking mirrors `ROMArchive.playableEntry` so an archive's contents and a
/// server-side file list are judged by the same rules.
public func rankedLaunchFiles(
    _ files: [RomMGameFile],
    core: BundledLibretroCore
) -> [RomMGameFile] {
    let preferred = Set(core.contentExtensions.map { $0.lowercased() })
    let candidates = files.filter { !ROMArchive.ignoredExtensions.contains($0.launchExtension) }
    // Everything looked like a manual — rank the raw list rather than telling
    // the user the entry has no files at all.
    let ranked = candidates.isEmpty ? files : candidates

    return ranked.sorted { lhs, rhs in
        let lhsRank = launchRank(lhs, preferred: preferred)
        let rhsRank = launchRank(rhs, preferred: preferred)
        if lhsRank != rhsRank { return lhsRank < rhsRank }
        if lhs.isTopLevel != rhs.isTopLevel { return lhs.isTopLevel }
        return lhs.fileName.localizedStandardCompare(rhs.fileName) == .orderedAscending
    }
}

/// Lower sorts first: a descriptor the core declares, then a core-declared
/// extension, then any other descriptor, then anything else.
private func launchRank(_ file: RomMGameFile, preferred: Set<String>) -> Int {
    let ext = file.launchExtension
    if preferred.contains(ext), ROMArchive.descriptorExtensions.contains(ext) { return 0 }
    if preferred.contains(ext) { return 1 }
    if ROMArchive.descriptorExtensions.contains(ext) { return 2 }
    return 3
}

extension RomMGameFile {
    var launchExtension: String {
        (fileName as NSString).pathExtension.lowercased()
    }
}

/// Resolves a RomM platform to the libretro core Channel 3 would run it with.
///
/// RomM's EmulatorJS catalogue (`frontend/src/utils/index.ts`, `_EJS_CORES_MAP`)
/// is the source of truth for both the slugs and the default core. RomM's
/// slugs are IGDB's: short and mostly unhyphenated (`atari7800`, `jaguar`,
/// `virtualboy`), with hyphenated hardware-revision variants alongside
/// (`game-boy-pocket`, `sega-nomad`). Build 27 learned this the hard way for
/// `atari2600`/`gamegear`/`sms`, and the same miss then hid ProSystem,
/// Atari800 (5200), Virtual Jaguar, Handy, and Beetle VB behind "No bundled
/// core" until build 42. The older hyphenated spellings are kept as aliases
/// so a library organised by folder name still resolves through `fs_slug`.
///
/// Cores that are *not* in the bundle (Opera, MAME 2003-Plus, FinalBurn Neo,
/// PicoDrive, Mupen64Plus-Next, PPSSPP) stay mapped on purpose: the library
/// then names the missing core instead of the generic "no core" caption. The
/// full support matrix, with the reason each unsupported platform is
/// unsupported, lives in `docs/platform-support.md`.
///
/// Deliberately unmapped despite an EmulatorJS entry, because the mapped core
/// would need firmware Channel 3 does not ship and the BIOS gate is per core,
/// not per platform: `fds` (FCEUmm needs `disksys.rom`), `turbografx-cd`
/// (`syscard3.pce`), `amiga-cd32` (the CD32 extended ROM; AROS does not cover
/// it), `nintendo-dsi`/`nintendo-dsi-xl` (melonDS FreeBIOS has no DSi mode).
public func bundledCore(forRomMPlatformSlug platformSlug: String) -> BundledLibretroCore? {
    switch platformSlug.lowercased().replacingOccurrences(of: "_", with: "-") {
    // Nintendo handhelds. Gambatte is the selected GB/GBC core; mGBA is
    // reserved for Game Boy Advance.
    case "gb", "gbc", "gameboy", "game-boy", "gameboy-color", "game-boy-color",
         "game-boy-pocket", "game-boy-light": .gambatte
    case "gba", "game-boy-advance", "game-boy-adavance-sp", "game-boy-micro": .mgba
    case "nds", "nintendo-ds", "nintendo-ds-lite": .melonds
    case "virtualboy", "virtual-boy": .mednafenVb
    // Nintendo consoles.
    case "nes", "nintendo-entertainment-system", "famicom", "game-televisison",
         "new-style-nes": .fceumm
    case "snes", "sfam", "super-nintendo", "super-nintendo-entertainment-system",
         "super-famicom", "super-nintendo-original-european-version",
         "super-famicom-shvc-001", "super-famicom-jr-model-shvc-101",
         "new-style-super-nes-model-sns-101": .bsnes
    case "nintendo-64", "n64", "ique-player": .mupen64plusNext
    // Sega.
    case "genesis", "mega-drive", "megadrive", "sega-mega-drive", "sega-genesis",
         "sega-mega-drive-2-slash-genesis", "sega-mega-jet", "mega-pc", "tera-drive",
         "sega-nomad": .blastem
    case "sms", "master-system", "sega-master-system", "sega-mark-iii",
         "sega-master-system-ii", "master-system-super-compact", "master-system-girl",
         "gamegear", "game-gear", "sega-game-gear", "sega-game-box-9",
         "sg1000", "sg-1000": .gearsystem
    case "sega32", "sega-32x", "segacd", "sega-cd", "mega-cd": .picodrive
    case "saturn", "sega-saturn": .mednafenSaturn
    // Atari.
    case "atari2600", "atari-2600", "atari-2600-plus": .stella2014
    case "atari5200", "atari-5200", "atari800", "atari8bit", "atari-800",
         "atari-800xl": .atari800
    case "atari7800", "atari-7800": .prosystem
    case "jaguar", "atari-jaguar": .virtualJaguar
    case "lynx", "atari-lynx", "atari-lynx-mkii": .handy
    // NEC.
    case "tg16", "turbografx16--1", "pc-engine", "pcengine", "turbografx-16",
         "turbo-grafx-16", "supergrafx": .mednafenPceFast
    case "pc-fx", "pcfx": .mednafenPcfx
    // Sony.
    case "psx", "ps", "ps1", "playstation": .pcsxRearmed
    case "psp", "playstation-portable": .ppsspp
    // SNK and Bandai.
    case "neo-geo-pocket", "neo-geo-pocket-color", "ngp", "ngpc": .mednafenNgp
    case "neogeoaes", "neogeomvs": .fbneo
    case "wonderswan", "wonderswan-color", "swancrystal": .mednafenWswan
    // Computers and the rest.
    case "amiga": .puae
    case "c64", "commodore-64", "commodore-64c": .viceX64sc
    case "colecovision": .gearColeco
    case "dos", "ms-dos": .dosboxPure
    case "doom": .prboom
    case "3do": .opera
    case "arcade", "mame", "mame-2003", "mame2003": .mame2003Plus
    default: nil
    }
}

private struct LibraryGameView: View {
    /// Focus stops of the in-game menu (the pause overlay).
    private enum PauseAction: Hashable {
        case resume
        case slotPrevious
        case slotNext
        case save
        case load
        case slots
        case reset
        case coreOptions
        case controller
        case video
        case exit
    }

    let game: RomMGame
    let core: BundledLibretroCore
    let romURL: URL
    /// A state chosen on the detail screen. When set, the launch resumes
    /// from it without the newest-state prompt.
    var resumeState: RomMState?
    let onDismiss: () -> Void

    @EnvironmentObject private var controllerRouting: ControllerRoutingCoordinator
    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: LibretroSession?
    @State private var batteryPlan: ServerConnectionCoordinator.PreparedBatterySave?
    @State private var displayedFrame: CGImage?
    @State private var errorMessage: String?
    @State private var shortcutStatus: String?
    @State private var shortcutStatusID = UUID()
    @State private var startupPhase: GameplayStartupPhase = .preparing
    @State private var playStartedAt: Date?
    @State private var lastActiveTick: Date?
    @State private var activeDuration: TimeInterval = 0
    @State private var hasEndedSession = false
    @State private var hasReportedFirstFrame = false
    @State private var pauseState = GameplayPauseState()
    @State private var showingResetConfirmation = false
    /// Whether a local save point exists, read when the pause menu opens so
    /// Load is offered only when it can do something.
    @State private var hasSavePoint = false
    /// RomM's slots for this game, fetched when the pause menu opens.
    @State private var remoteStates: [RomMState] = []
    /// Which page of the in-game menu is up and which slot Save/Load use.
    @State private var overlay = GameplayOverlayState()
    @State private var slotPickerBusy = false
    @AppStorage(StorageKey.autoSaveResume) private var autoSaveResume = true
    /// RomM's scraped bezel for this title, decoded once at screen width.
    /// Nil when the server has none or the user turned bezels off.
    @State private var bezel: UIImage?
    /// The transparent window found in `bezel`, or nil when there is no bezel
    /// or none could be found — in which case the frame is laid out exactly
    /// as it is without a bezel.
    @State private var bezelWindow: BezelWindow?
    @AppStorage(StorageKey.showBezels) private var showBezels = true
    /// The video settings this game plays with: the global defaults with the
    /// platform's override on top, read at launch and again whenever the
    /// in-game menu's Video page changes the override.
    @State private var video = VideoSettings.default
    @FocusState private var gameIsFocused: Bool
    @FocusState private var pauseFocus: PauseAction?
    private let clock = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
    /// Runs the core at its own declared rate off the 60 Hz clock: a 59.94 Hz
    /// console or a 50 Hz PAL disc stepped once per tick overproduces audio and
    /// the backlog becomes seconds of lag (issue #2).
    @State private var pacer = FramePacer()

    var body: some View {
        ZStack {
            Color.black
            if let displayedFrame {
                // The picture's shape is the user's Video setting resolved
                // against what the core declares (`VideoFrameLayout`): by
                // default the core-reported aspect, so PlayStation's 640×240
                // and NES's 256×240 both draw 4:3 instead of their pixel
                // grid. Build 52 aspect-fitted the raw `CGImage` here, which
                // is the sideways stretch the tester saw on PS1.
                GeometryReader { proxy in
                    let frameSize = CGSize(width: displayedFrame.width, height: displayedFrame.height)
                    let bezelRect: CGRect? = showBezels
                        ? bezel.map { Self.fittedRect(aspect: $0.size.width / max($0.size.height, 1), in: proxy.size) }
                        : nil
                    let pictureRect: CGRect = if let bezelRect, let bezelWindow {
                        // The bezel's window is a CRT shape (4:3 with rounded
                        // corners for consoles, 10:9 for Game Boy) that no
                        // emulated frame matches, so a full-height fit leaves
                        // a hard rectangle floating inside the curve, or runs
                        // under the pillars. Lay the picture out to the window
                        // found in the bezel's own alpha instead: it reaches
                        // the window's edges and the bezel's opaque corners
                        // round it off.
                        VideoFrameLayout.rect(
                            settings: video,
                            coreAspect: session?.displayAspectRatio,
                            frameSize: frameSize,
                            bezelWindow: bezelWindow,
                            bezelDrawnAt: bezelRect,
                            tolerance: core.bezelStretchTolerance
                        )
                    } else {
                        // No bezel, bezels off, or a bezel with no findable
                        // window: the picture is fitted and centred on the
                        // whole screen, the same placement RomM's web player
                        // uses.
                        VideoFrameLayout.rect(
                            mode: video.aspectMode,
                            coreAspect: session?.displayAspectRatio,
                            frameSize: frameSize,
                            containerSize: proxy.size,
                            integerScaling: video.integerScaling
                        )
                    }
                    Image(decorative: displayedFrame, scale: 1)
                        .interpolation(video.smoothing ? .medium : .none)
                        .resizable()
                        .frame(width: pictureRect.width, height: pictureRect.height)
                        .position(x: pictureRect.midX, y: pictureRect.midY)
                    if let bezel, let bezelRect {
                        Image(uiImage: bezel)
                            .resizable()
                            .frame(width: bezelRect.width, height: bezelRect.height)
                            .position(x: bezelRect.midX, y: bezelRect.midY)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            } else if let errorMessage {
                ContentUnavailableView(
                    "Could not start \(game.displayName)",
                    systemImage: "exclamationmark.triangle",
                    description: Text(errorMessage)
                )
                .padding(80)
            } else {
                ProgressView("Loading \(game.displayName)…")
            }

            if let shortcutStatus {
                VStack {
                    Text(shortcutStatus)
                        .font(.title3.bold())
                        .padding(.horizontal, 26)
                        .padding(.vertical, 16)
                        .background(.black.opacity(0.78), in: Capsule())
                    Spacer()
                }
                .padding(.top, 54)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-surface")
        // "running" once the core is stepping: the UI tests wait for it before
        // pressing Menu, which before that point backs out to the library.
        .accessibilityValue(startupPhase == .running ? "running" : "starting")
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .focusable(startupPhase.acceptsGameplayInput && !pauseState.isPaused)
        .focusEffectDisabled()
        .focused($gameIsFocused)
        .onAppear {
            video = VideoPreferenceStore().resolved(forPlatform: videoPlatformKey)
            load()
        }
        .task(id: showBezels) {
            // Fetched beside the ROM rather than ahead of it: a missing or slow
            // bezel must never delay the first frame, and a game without one
            // simply plays on black as before.
            guard showBezels else { bezel = nil; bezelWindow = nil; return }
            let image = await connection.artwork(
                path: game.media.bezelPath,
                maxPixelSize: ServerConnectionCoordinator.bezelArtworkPixelSize
            )
            // Scan the window off the main actor; the bezel is a full-screen
            // image and gameplay is already running.
            let window: BezelWindow? = if let cgImage = image?.cgImage {
                await Task.detached(priority: .userInitiated) { BezelWindow.detect(in: cgImage) }.value
            } else {
                nil
            }
            bezelWindow = window
            bezel = image
        }
        .onDisappear {
            if startupPhase.acceptsGameplayInput { controllerRouting.endGameplay() }
            if !hasEndedSession { endSession() }
        }
        .onReceive(clock) { _ in
            recordActiveTick()
            guard startupPhase.advancesFrames else { return }
            if pauseState.isPaused {
                // The chord that opened the menu also backs out of it, one
                // page at a time, through the same debounce as the remote's
                // Menu press. Other chords are dropped on resume.
                controllerInput.poll()
                if controllerInput.consumePendingShortcutActions().contains(.openOverlay) {
                    handleMenuPress()
                }
                return
            }
            if handleShortcutActions(controllerInput.consumePendingShortcutActions()) { return }
            let frames = pacer.framesToRun(
                at: ProcessInfo.processInfo.systemUptime,
                framesPerSecond: session?.framesPerSecond ?? 0
            )
            guard frames > 0 else { return }
            let inputs = controllerInput.inputsForNextFrame()
            for _ in 0..<frames { refreshDisplay(inputs) }
        }
        .onMoveCommand(perform: handleMove)
        .onPlayPauseCommand { step(start: true) }
        .onTapGesture { step(primary: true) }
        .onChange(of: controllerRouting.remoteBackCount) { _, _ in handleMenuPress() }
        .onExitCommand {
            if !controllerInput.isSystemBackControlPressed() {
                handleMenuPress()
            }
        }
        .overlay(alignment: .center) {
            if pauseState.isPaused {
                switch overlay.section {
                case .menu:
                    pauseOverlay
                case .slots:
                    slotPickerOverlay
                case .coreOptions:
                    if let session {
                        CoreOptionsOverlayPanel(session: session, coreName: core.displayName, onBack: backToMenu)
                    }
                case .controller:
                    controllerOverlay
                case .video:
                    VideoOverlayPanel(
                        platformKey: videoPlatformKey,
                        platformName: game.platformName,
                        onChange: { video = VideoPreferenceStore().resolved(forPlatform: videoPlatformKey) },
                        onBack: backToMenu
                    )
                }
            }
        }
        .overlay(alignment: .bottom) {
            if ControllerRequirementNotice.isNeeded(
                connectedControllers: controllerInput.controllerNames.count,
                isRunning: startupPhase == .running,
                isPaused: pauseState.isPaused
            ) {
                controllerRequiredNotice
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving for the Home screen or another app: keep the place, the
            // way exiting does, and stop the core until the user comes back.
            guard phase != .active, startupPhase == .running, !pauseState.isPaused else { return }
            autoSaveIfEnabled()
            pauseGameplay()
        }
    }

    /// The free-form tag stored alongside the save in RomM. It keys the save
    /// per-core; for cross-device round-trips with RomM's web player this would
    /// ideally match RomM's EmulatorJS core name (a later refinement).
    private var emulatorTag: String { core.rawValue }

    /// The name RomM stores the uploaded save under: the ROM's base name with
    /// the conventional battery-save extension.
    private var batterySaveFileName: String {
        (game.fileName as NSString).deletingPathExtension + ".srm"
    }

    private func load() {
        let defaultSystemDirectory = Self.emulatorStorageDirectory(named: "EmulatorSystem")
        try? FileManager.default.createDirectory(at: defaultSystemDirectory, withIntermediateDirectories: true)
        // Resolve battery and state choices before creating the core. Controller
        // routing remains with SwiftUI while the resume prompt is visible, and
        // no audio/video frame can run behind that prompt.
        Task {
            // A BIOS-dependent core reads its firmware from the system
            // directory, so the files the user uploaded to RomM are staged
            // there first. Cores that need none keep the shared directory.
            let systemDirectory: URL
            do {
                systemDirectory = try await connection.stagedFirmwareDirectory(for: core, game: game)
                    ?? defaultSystemDirectory
            } catch {
                Analytics.shared.trackCoreError(.requiresBIOS, core: core, platformSlug: game.platformSlug)
                errorMessage = error.localizedDescription
                return
            }
            connection.recordLaunch(of: game)
            let plan = await connection.prepareBatterySave(forRomID: game.id, emulatorTag: emulatorTag)
            if let resumeState {
                if let data = await connection.stateData(id: resumeState.id) {
                    batteryPlan = plan
                    startGameplay(systemDirectory: systemDirectory, batteryPlan: plan, stateData: data, stateSource: .remote)
                    return
                }
                showShortcutStatus("Couldn't fetch that save state — resuming normally")
            }
            // Auto-resume: the newest of the durable local save point and
            // RomM's latest state, applied without asking. The local copy wins
            // while its upload is pending or failed; a newer RomM state wins
            // for cross-device play. With auto-resume off every launch starts
            // fresh and slots are reached from the pause menu or the detail
            // screen's "Resume from" row.
            if autoSaveResume {
                let localStateData = try? Data(contentsOf: savePointURL)
                let localStateModifiedAt = try? savePointURL.resourceValues(forKeys: [.contentModificationDateKey])
                    .contentModificationDate
                if let preparedState = await connection.prepareStateResume(
                    forRomID: game.id,
                    emulatorTag: emulatorTag,
                    localData: localStateData,
                    localModifiedAt: localStateModifiedAt
                ) {
                    batteryPlan = plan
                    startGameplay(
                        systemDirectory: systemDirectory,
                        batteryPlan: plan,
                        stateData: preparedState.data,
                        stateSource: preparedState.source
                    )
                    return
                }
            }
            batteryPlan = plan
            startGameplay(systemDirectory: systemDirectory, batteryPlan: plan)
        }
    }

    private func startGameplay(
        systemDirectory: URL? = nil,
        batteryPlan plan: ServerConnectionCoordinator.PreparedBatterySave,
        stateData: Data? = nil,
        stateSource: ServerConnectionCoordinator.PreparedStateResume.Source? = nil
    ) {
        let directory = systemDirectory ?? Self.emulatorStorageDirectory(named: "EmulatorSystem")
        let created: LibretroSession
        do {
            created = try LibretroSession(core: core, romURL: romURL, systemDirectoryURL: directory)
        } catch {
            Analytics.shared.trackCoreError(.sessionStartFailed, core: core)
            errorMessage = error.localizedDescription
            return
        }
        if let staged = plan.stagedData {
            created.loadBatterySave(staged)
            showShortcutStatus(plan.stagedFromRemote ? "Save loaded from RomM" : "Restored unsynced save")
        }
        if let stateData {
            // Prime cores that allocate serialization state on their first frame.
            created.step()
            let rawState = RetroArchState.rawSerializedState(from: stateData)
            do {
                try created.loadState(rawState)
                showShortcutStatus(stateSource == .local ? "Resumed from local save point" : "Resumed from RomM")
            } catch {
                showShortcutStatus("Couldn't load save state (\(rawState.count) B) — starting fresh")
            }
        }

        // Resolve the controller profile for this launch — the game's own,
        // else its platform's, else the default — on the one provider the
        // app owns, and hand the session the stick/D-pad override.
        let profile = controllerInput.activate(platformSlug: game.platformSlug, romID: game.id)
        created.stickMode = profile.stickMode

        session = created
        startupPhase = .running
        Analytics.shared.trackCoreLaunched(core)
        beginPlayTiming()
        controllerInput.prepareForGameplay()
        controllerRouting.beginGameplay()
        gameIsFocused = true
        refreshDisplay()
    }

    /// Push-on-exit: capture the core's current SRAM and hand it to the
    /// coordinator to stage and sync, then dismiss. The bytes are copied out
    /// before teardown, so the upload survives the view going away.
    private func endSession() {
        guard !hasEndedSession else { return }
        hasEndedSession = true
        recordActiveTick()
        if !pauseState.isPaused { logAudioHealth("end") }
        autoSaveIfEnabled()
        // Settings edits the default profile; put it back once the game is
        // over so a per-game layout never leaks into the next screen.
        controllerInput.activateDefaultProfile()
        if let session, let plan = batteryPlan {
            connection.commitBatterySave(
                session.batterySave(),
                forRomID: game.id,
                gameName: game.displayName,
                fileName: batterySaveFileName,
                screenshot: frameScreenshotData,
                plan: plan
            )
        }
        if let playStartedAt {
            connection.recordPlaySession(
                romID: game.id,
                startedAt: playStartedAt,
                endedAt: Date(),
                activeDuration: activeDuration
            )
        }
        onDismiss()
    }

    private func beginPlayTiming() {
        guard playStartedAt == nil else { return }
        let now = Date()
        playStartedAt = now
        lastActiveTick = now
    }

    private func recordActiveTick() {
        let now = Date()
        defer { lastActiveTick = now }
        guard scenePhase == .active, startupPhase == .running, !pauseState.isPaused, session != nil,
              let lastActiveTick else { return }
        activeDuration += min(max(now.timeIntervalSince(lastActiveTick), 0), 0.25)
    }

    private var frameScreenshotData: Data? {
        guard let displayedFrame else { return nil }
        return UIImage(cgImage: displayedFrame).jpegData(compressionQuality: 0.82)
    }

    /// tvOS only permits persistent writes under `Library/Caches`; Application
    /// Support and Documents are read-only on device (they silently work on the
    /// simulator, which is why this only failed on real hardware). Cores are
    /// handed a system directory here and mednafen faults if it cannot open
    /// files in it, so the emulator scratch and save points must live in
    /// Caches. Note: Caches is purgeable under storage pressure — acceptable
    /// for the system dir and save-state convenience, but battery saves that
    /// have not synced to RomM must not be stored here.
    static func emulatorStorageDirectory(named name: String) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: name, directoryHint: .isDirectory)
    }

    private func step(up: Bool = false, down: Bool = false, left: Bool = false, right: Bool = false, primary: Bool = false, secondary: Bool = false, start: Bool = false, select: Bool = false) {
        var input = GameInput()
        input.up = up
        input.down = down
        input.left = left
        input.right = right
        input.primary = primary
        input.secondary = secondary
        input.start = start
        input.select = select
        refreshDisplay(input)
    }

    private func handleMove(_ direction: MoveCommandDirection) {
        switch direction {
        case .up: step(up: true)
        case .down: step(down: true)
        case .left: step(left: true)
        case .right: step(right: true)
        @unknown default: break
        }
    }

    private func refreshDisplay(_ input: GameInput = GameInput()) {
        session?.step(input)
        displayedFrame = session?.frame
        reportFirstFrameIfNeeded()
    }

    private func refreshDisplay(_ inputs: [GameInput]) {
        session?.step(inputs)
        displayedFrame = session?.frame
        reportFirstFrameIfNeeded()
    }

    /// Fires `gameplay_started` once the core has actually produced a frame.
    /// A core that crashes on launch never reaches this, so in aggregate its
    /// `core_launched` count without a matching `gameplay_started` flags the
    /// startup crash — the analytics counterpart to a device crash report.
    private func reportFirstFrameIfNeeded() {
        guard !hasReportedFirstFrame, (session?.framesRendered ?? 0) > 0 else { return }
        hasReportedFirstFrame = true
        Analytics.shared.trackGameplayStarted(core)
    }

    /// Returns true when the caller must not step another frame: gameplay
    /// ended, or the menu chord paused it.
    private func handleShortcutActions(_ actions: [ControllerShortcutAction]) -> Bool {
        for action in actions {
            switch action {
            case .openOverlay:
                // Through the same debounce as Menu, so a chord and a Menu
                // press landing together still make one decision.
                handleMenuPress()
                return true
            case .exitGame:
                endSession()
                return true
            case .saveState:
                createSavePoint()
            case .loadState:
                loadSavePoint()
            }
        }
        return false
    }

    /// The Apple TV remote's Menu button is the intended pause/back control
    /// during gameplay. It arrives on two paths — the microGamepad Menu handler
    /// (`remoteBackCount`) and SwiftUI's `onExitCommand` — which can both fire
    /// for a single press once the pause overlay re-enables focus routing.
    /// Debounce so one physical press is one toggle.
    private func handleMenuPress() {
        // Before the core is running (loading or the resume prompt), Menu backs
        // out to the library as it always has. Once running, Menu toggles pause.
        guard startupPhase == .running else {
            endSession()
            return
        }
        switch pauseState.menuPress() {
        case .pause:
            pauseGameplay()
        case .resume:
            // One level at a time: a confirmation or a page closes first,
            // and only a Menu press on the root menu resumes the game.
            if showingResetConfirmation {
                dismissResetConfirmation()
            } else if overlay.back() == .returnedToMenu {
                restoreMenuFocus(.resume)
            } else {
                resumeGameplay()
            }
        case .ignored:
            break
        }
    }

    private func pauseGameplay() {
        guard !pauseState.isPaused else { return }
        pauseState.setPaused(true)
        hasSavePoint = FileManager.default.fileExists(atPath: savePointURL.path)
        overlay.open()
        Task { remoteStates = await connection.states(forRomID: game.id) }
        recordActiveTick()
        logAudioHealth("pause")
        // Nothing queued should play over the overlay or after the app is
        // backgrounded, and nothing stale should play on resume.
        session?.suspendAudio()
        // Hand input back to the focus engine so the overlay is navigable by the
        // remote and any connected gamepad; emulation frames stop advancing.
        controllerRouting.endGameplay()
        Task { @MainActor in
            await Task.yield()
            pauseFocus = .resume
        }
    }

    /// One entry in the unified log (Console.app: subsystem is the app's
    /// bundle identifier, category `audio`) each time play stops. It is the
    /// only view of the audio queue in a real session on the television:
    /// whether it ran dry, and whether the governor discarded sound. Counters
    /// only — nothing about the game or the player.
    private func logAudioHealth(_ moment: String) {
        guard let session else { return }
        Self.audioLog.notice("\(moment, privacy: .public): \(session.audioHealthSummary, privacy: .public)")
    }

    private static let audioLog = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "games.channel3.atv", category: "audio"
    )

    private func resumeGameplay() {
        guard pauseState.isPaused else { return }
        showingResetConfirmation = false
        overlay.open()
        pauseState.setPaused(false)
        // The menu's Controller page edits the single provider's store; the
        // game's resolution may have changed scope (an override created or
        // removed), so resolve it again before the first resumed frame.
        let profile = controllerInput.activate(platformSlug: game.platformSlug, romID: game.id)
        session?.stickMode = profile.stickMode
        // Drop any input pressed while navigating the overlay so it does not
        // leak into the first resumed frame, then reclaim direct gamepad input.
        _ = controllerInput.consumePendingShortcutActions()
        controllerInput.prepareForGameplay()
        controllerRouting.beginGameplay()
        gameIsFocused = true
        session?.resumeAudio()
        // The paused interval is not owed to the core.
        pacer.reset()
        beginPlayTiming()
    }

    /// Swap the overlay to its destructive-reset confirmation, defaulting focus
    /// to the safe Cancel action once that button exists.
    private func presentResetConfirmation() {
        showingResetConfirmation = true
        Task { @MainActor in
            await Task.yield()
            pauseFocus = .resume
        }
    }

    private func dismissResetConfirmation() {
        showingResetConfirmation = false
        Task { @MainActor in
            await Task.yield()
            pauseFocus = .reset
        }
    }

    /// Opens a page of the in-game menu.
    private func showSection(_ section: GameplayOverlaySection) {
        overlay.show(section)
    }

    private func backToMenu() {
        _ = overlay.back()
        restoreMenuFocus(.resume)
    }

    /// Focus lands on `action` once the root menu's buttons exist again.
    private func restoreMenuFocus(_ action: PauseAction) {
        Task { @MainActor in
            await Task.yield()
            pauseFocus = action
        }
    }

    /// The slots Save and Load can target, in the order the picker shows
    /// them: this core's states first, newest first.
    private var orderedSlots: [RomMState] {
        SaveStateSlots.ordered(remoteStates, emulatorTag: emulatorTag)
    }

    private var currentSlot: RomMState? {
        guard let id = overlay.currentSlotID else { return nil }
        return orderedSlots.first { $0.id == id }
    }

    private func stepSlot(by offset: Int) {
        overlay.stepSlot(by: offset, among: orderedSlots.map(\.id))
    }

    /// What the slot indicator reads: the slot's position and when it was
    /// written, or the "New slot" position.
    private var currentSlotLabel: String {
        guard let slot = currentSlot, let number = overlay.slotNumber(among: orderedSlots.map(\.id)) else {
            return "New slot"
        }
        let when = ServerConnectionCoordinator.serverDate(slot.updatedAt)
            .map { $0.formatted(date: .abbreviated, time: .shortened) } ?? slot.fileName
        return SaveStateSlots.isAuto(slot) ? "Slot \(number) · Auto save · \(when)" : "Slot \(number) · \(when)"
    }

    private var currentSlotCaption: String {
        if currentSlot != nil {
            return "Save overwrites this slot. Load restores it."
        }
        return hasSavePoint
            ? "Save creates a new slot on RomM. Load restores this Apple TV's save point."
            : "Save creates a new slot on RomM."
    }

    private func saveToCurrentSlot() {
        saveToSlot(overwriting: currentSlot)
    }

    private func loadCurrentSlot() {
        if let slot = currentSlot {
            loadSlot(slot)
        } else if hasSavePoint {
            loadLocalSavePoint()
        }
    }

    private func performReset() {
        session?.reset()
        showingResetConfirmation = false
        refreshDisplay()
        resumeGameplay()
        showShortcutStatus("Game reset")
    }

    /// Writes the current moment into the auto-save slot: the local file the
    /// next launch resumes from, and RomM's `[Auto]` state for other devices.
    /// A no-op when auto save is off or nothing is running.
    private func autoSaveIfEnabled() {
        guard autoSaveResume, let session, startupPhase == .running else { return }
        guard let state = try? session.saveState(), !state.isEmpty else { return }
        writeLocalSavePoint(state)
        connection.commitAutoState(
            RetroArchState.container(wrappingSerializedState: state),
            forRomID: game.id,
            emulatorTag: emulatorTag,
            gameName: game.displayName,
            romFileName: game.fileName,
            screenshot: frameScreenshotData
        )
    }

    private func writeLocalSavePoint(_ state: Data) {
        let directory = savePointURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? state.write(to: savePointURL, options: .atomic)
    }

    /// Save into a slot from the picker: a new RomM state, or an existing one
    /// overwritten in place. Then resume, so the toast is seen over the game.
    private func saveToSlot(overwriting existing: RomMState?) {
        guard let session else { return }
        do {
            let state = try session.saveState()
            writeLocalSavePoint(state)
            connection.commitState(
                RetroArchState.container(wrappingSerializedState: state),
                forRomID: game.id,
                emulatorTag: emulatorTag,
                gameName: game.displayName,
                fileName: existing?.fileName ?? stateFileName,
                screenshot: frameScreenshotData,
                overwriting: existing?.id
            )
            overlay.currentSlotID = existing?.id
            showShortcutStatus(existing == nil ? "Saved to a new slot — syncing to RomM" : "Slot overwritten — syncing to RomM")
        } catch {
            showShortcutStatus(error.localizedDescription)
        }
        resumeGameplay()
    }

    /// Load a slot from the picker: RomM's bytes for that state, unwrapped
    /// from their RASTATE container. The overlay stays up while the download
    /// runs and the game resumes once the state is in.
    private func loadSlot(_ state: RomMState) {
        guard let session, !slotPickerBusy else { return }
        slotPickerBusy = true
        Task {
            defer { slotPickerBusy = false }
            guard let data = await connection.stateData(id: state.id) else {
                showShortcutStatus("Couldn't fetch that slot from RomM")
                return
            }
            do {
                try session.loadState(RetroArchState.rawSerializedState(from: data))
                overlay.currentSlotID = state.id
                refreshDisplay()
                showShortcutStatus("Loaded save slot")
            } catch {
                showShortcutStatus(error.localizedDescription)
            }
            resumeGameplay()
        }
    }

    private func loadLocalSavePoint() {
        loadSavePoint()
        resumeGameplay()
    }

    private func createSavePoint() {
        guard let session else { return }
        do {
            let state = try session.saveState()
            let directory = savePointURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try state.write(to: savePointURL, options: .atomic)
            // Sync the snapshot to RomM so it resumes on other devices and the
            // web player. Wrap it in a RASTATE container so EmulatorJS can load
            // it. The local file just written is the retry artifact.
            connection.commitState(
                RetroArchState.container(wrappingSerializedState: state),
                forRomID: game.id,
                emulatorTag: emulatorTag,
                gameName: game.displayName,
                fileName: stateFileName,
                screenshot: frameScreenshotData
            )
            showShortcutStatus("Save point created — syncing to RomM")
        } catch {
            showShortcutStatus(error.localizedDescription)
        }
    }

    /// The name RomM stores an uploaded state under: the ROM's base name plus a
    /// timestamp, matching RomM's own `<name> [<timestamp>].state` convention.
    private var stateFileName: String {
        let base = (game.fileName as NSString).deletingPathExtension
        return "\(base) [\(Self.stateTimestampFormatter.string(from: Date()))].state"
    }

    private static let stateTimestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH-mm-ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    private func loadSavePoint() {
        guard let session else { return }
        do {
            guard FileManager.default.fileExists(atPath: savePointURL.path) else {
                showShortcutStatus("No save point exists for this game")
                return
            }
            try session.loadState(Data(contentsOf: savePointURL))
            refreshDisplay()
            showShortcutStatus("Save point loaded")
        } catch {
            showShortcutStatus(error.localizedDescription)
        }
    }

    private var savePointURL: URL {
        Self.emulatorStorageDirectory(named: "SavePoints")
            .appending(path: "\(core.rawValue)-romm-\(game.id).state", directoryHint: .notDirectory)
    }

    private func showShortcutStatus(_ message: String) {
        let statusID = UUID()
        shortcutStatusID = statusID
        shortcutStatus = message
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if shortcutStatusID == statusID { shortcutStatus = nil }
        }
    }

    /// The pause menu: the game's cover beside its actions. Save Point and
    /// Load Save Point live here as well as on the controller shortcuts, so a
    /// Siri Remote can reach them.
    /// Over the game, low and out of the picture's way, until a controller
    /// connects. It takes no focus and no input, so Menu still pauses.
    private var controllerRequiredNotice: some View {
        HStack(alignment: .top, spacing: 22) {
            Image(systemName: "gamecontroller")
                .font(.system(size: 44, weight: .semibold))
            VStack(alignment: .leading, spacing: 6) {
                Text(ControllerRequirementNotice.title)
                    .font(.title3.bold())
                Text(ControllerRequirementNotice.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 900, alignment: .leading)
        .padding(.horizontal, 32)
        .padding(.vertical, 22)
        .background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.bottom, 70)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gameplay-controller-required")
    }

    @ViewBuilder private var pauseOverlay: some View {
        HStack(alignment: .center, spacing: 30) {
            RomMArtwork(
                path: game.coverPath,
                cornerRadius: 14,
                maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize,
                placeholderTitle: game.displayName,
                placeholderSubtitle: game.platformName,
                placeholderSeed: game.platformSlug
            )
            .frame(width: 180, height: 240)
            .shadow(color: .black.opacity(0.5), radius: 16, y: 8)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 16) {
                Text(showingResetConfirmation ? "Reset Game?" : "Paused")
                    .font(.title2.bold())
                if showingResetConfirmation {
                    Text("This restarts \(game.displayName) from the beginning. Unsaved progress is lost.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 14) {
                        Button("Reset", role: .destructive) { performReset() }
                            .focused($pauseFocus, equals: .reset)
                        Button("Cancel") { dismissResetConfirmation() }
                            .focused($pauseFocus, equals: .resume)
                    }
                    .padding(.top, 8)
                } else {
                    Text(game.displayName)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            resumeGameplay()
                        } label: {
                            Label("Resume", systemImage: "play.fill")
                        }
                        .focused($pauseFocus, equals: .resume)
                        .accessibilityIdentifier("gameplay-pause-resume")

                        // The slot Save and Load act on, stepped with the
                        // arrows; the full list is one press away.
                        HStack(spacing: 12) {
                            Button {
                                stepSlot(by: -1)
                            } label: {
                                Image(systemName: "chevron.left")
                            }
                            .focused($pauseFocus, equals: .slotPrevious)
                            .accessibilityIdentifier("gameplay-slot-previous")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(currentSlotLabel)
                                    .font(.headline)
                                    .lineLimit(1)
                                    .accessibilityIdentifier("gameplay-slot-current")
                                Text(currentSlotCaption)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                stepSlot(by: 1)
                            } label: {
                                Image(systemName: "chevron.right")
                            }
                            .focused($pauseFocus, equals: .slotNext)
                            .accessibilityIdentifier("gameplay-slot-next")
                        }
                        .disabled(orderedSlots.isEmpty)
                        .padding(.vertical, 4)

                        HStack(spacing: 12) {
                            Button {
                                saveToCurrentSlot()
                            } label: {
                                Label("Save", systemImage: "square.and.arrow.down")
                            }
                            .focused($pauseFocus, equals: .save)
                            .accessibilityIdentifier("gameplay-pause-save-point")
                            Button {
                                loadCurrentSlot()
                            } label: {
                                Label("Load", systemImage: "square.and.arrow.up")
                            }
                            .disabled(currentSlot == nil && !hasSavePoint)
                            .focused($pauseFocus, equals: .load)
                            .accessibilityIdentifier("gameplay-pause-load-save-point")
                            Button {
                                showSection(.slots)
                            } label: {
                                Label("All slots", systemImage: "square.grid.2x2")
                            }
                            .focused($pauseFocus, equals: .slots)
                            .accessibilityIdentifier("gameplay-pause-slots")
                        }
                        Button {
                            presentResetConfirmation()
                        } label: {
                            Label("Restart", systemImage: "arrow.counterclockwise")
                        }
                        .focused($pauseFocus, equals: .reset)
                        .accessibilityIdentifier("gameplay-pause-reset")
                        Button {
                            showSection(.coreOptions)
                        } label: {
                            Label("Core options", systemImage: "slider.horizontal.3")
                        }
                        .focused($pauseFocus, equals: .coreOptions)
                        .accessibilityIdentifier("gameplay-pause-core-options")
                        Button {
                            showSection(.controller)
                        } label: {
                            Label("Controller", systemImage: "gamecontroller")
                        }
                        .focused($pauseFocus, equals: .controller)
                        .accessibilityIdentifier("gameplay-pause-controller")
                        Button {
                            showSection(.video)
                        } label: {
                            Label("Video", systemImage: "tv")
                        }
                        .focused($pauseFocus, equals: .video)
                        .accessibilityIdentifier("gameplay-pause-video")
                        Button(role: .destructive) {
                            endSession()
                        } label: {
                            Label("Exit", systemImage: "xmark")
                        }
                        .focused($pauseFocus, equals: .exit)
                        .accessibilityIdentifier("gameplay-pause-exit")
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(32)
        .frame(maxWidth: 900)
        .background(.black.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-pause-overlay")
    }

    /// The Controller page: the per-game profile editor from issue #4,
    /// hosted inside the menu rather than pushed, because the gameplay view
    /// is not on the library's navigation stack and a push would cover it
    /// (and `onDisappear` would end the session). It edits the one
    /// provider's store; `resumeGameplay` resolves the result.
    private var controllerOverlay: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button("Back", action: backToMenu)
                    .accessibilityIdentifier("gameplay-controller-back")
                Spacer()
                Text("Changes apply when the game resumes.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 32)
            .padding(.top, 24)
            ControllerProfileEditorView(
                store: controllerInput.profileStore,
                scope: .game(romID: game.id),
                title: game.displayName,
                platformSlug: game.platformSlug,
                platformName: game.platformName
            )
        }
        .frame(maxWidth: 1600, maxHeight: 960)
        .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-controller")
    }

    /// The full slot list, in place of the menu: a row of slot cards, "New
    /// slot" first. A card becomes the current slot — the one the menu's
    /// Save and Load act on — and the menu returns.
    @ViewBuilder private var slotPickerOverlay: some View {
        let slots = orderedSlots
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Choose a slot")
                    .font(.title2.bold())
                Spacer()
                ProgressView().opacity(slotPickerBusy ? 1 : 0)
            }
            Text("A slot is a save state on RomM. Pick one for Save and Load, newest first; New slot makes Save create one.")
                .font(.callout)
                .foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                HStack(spacing: 16) {
                    SaveSlotCard(kind: .newSlot, coverPath: game.coverPath, seed: game.platformSlug, isSelected: overlay.currentSlotID == nil) {
                        overlay.currentSlotID = nil
                        backToMenu()
                    }
                    .focused($pauseFocus, equals: .slots)
                    ForEach(slots) { state in
                        SaveSlotCard(kind: .state(state), coverPath: game.coverPath, seed: game.platformSlug, isSelected: overlay.currentSlotID == state.id) {
                            overlay.currentSlotID = state.id
                            backToMenu()
                        }
                    }
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 6)
            }
            .scrollIndicators(.hidden)
            Button("Back", action: backToMenu)
                .focused($pauseFocus, equals: .resume)
                .accessibilityIdentifier("gameplay-slot-picker-back")
        }
        .padding(32)
        .frame(maxWidth: 1400)
        .background(.black.opacity(0.9), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .disabled(slotPickerBusy)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameplay-slot-picker")
    }
}

/// Sizes for the ROM detail screen's showcase, kept apart from the view so the
/// shapes that broke it can be pinned in a unit test.
///
/// The cover and the featured still each used to sit in one fixed box: a
/// 3:4 slot the cover was cropped to, and a 5:3 panel the still was
/// letterboxed in. Box art is as often landscape or square as it is portrait
/// (a North American Nintendo 64 box lost the first half of its title), and
/// a 4:3 title screen left a dark bar on each side. Both now take the shape of
/// their own image, fitted inside a bounding box.
enum ROMDetailLayout {
    /// The cover is fitted inside this box; a 3:4 cover fills its height.
    static let coverBounds = CGSize(width: 420, height: 360)
    /// The featured clip or still is fitted inside this box.
    static let mediaBounds = CGSize(width: 600, height: 360)
    /// The shape assumed until the image has loaded, chosen as the most
    /// common one so most titles do not move when their art arrives.
    static let defaultCoverAspect: CGFloat = 3.0 / 4.0
    static let defaultMediaAspect: CGFloat = 4.0 / 3.0
    /// Shapes outside these are treated as the nearest limit, so a
    /// front-and-back sleeve scan or a banner cannot become a sliver. The
    /// cover is then cropped to the limit and the still letterboxed in it.
    static let coverAspects: ClosedRange<CGFloat> = 0.6...1.5
    static let mediaAspects: ClosedRange<CGFloat> = 0.6...1.8

    /// Width over height, or nil for an image with no usable size.
    static func aspect(of size: CGSize) -> CGFloat? {
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }
        return size.width / size.height
    }

    static func coverSize(aspect: CGFloat?) -> CGSize {
        fittedSize(aspect: aspect ?? defaultCoverAspect, limits: coverAspects, in: coverBounds)
    }

    static func mediaSize(aspect: CGFloat?) -> CGSize {
        fittedSize(aspect: aspect ?? defaultMediaAspect, limits: mediaAspects, in: mediaBounds)
    }

    /// The largest size of the given shape that fits `bounds`, in whole points.
    static func fittedSize(aspect: CGFloat, limits: ClosedRange<CGFloat>, in bounds: CGSize) -> CGSize {
        let shape = min(max(aspect, limits.lowerBound), limits.upperBound)
        if shape >= bounds.width / bounds.height {
            return CGSize(width: bounds.width, height: (bounds.width / shape).rounded())
        }
        return CGSize(width: (bounds.height * shape).rounded(), height: bounds.height)
    }

    /// Every button in the action row draws its label at this height, so Play
    /// and the smaller actions beside it are one row and not four sizes.
    static let actionLabelHeight: CGFloat = 54
    /// The column beside the actions, holding About and the leftover screens.
    /// The actions need the rest: four titled buttons do not fit otherwise.
    static let aboutColumnWidth: CGFloat = 640
}

/// The ten-foot ROM detail screen: what the game is, which core will run it,
/// which file will boot, and Play.
///
/// Play is the default-focused control so the common case is still one press
/// from the card. Everything else on the screen exists because the previous
/// straight-to-gameplay path had nowhere to put it: the file choice was silent,
/// the download was a bare spinner, and the summary RomM already sends was
/// decoded and dropped.
struct ROMDetailView: View {
    let game: RomMGame
    let support: PlatformSupport
    let onReady: (BundledLibretroCore, URL, RomMState?) -> Void

    @EnvironmentObject private var controllerInput: ControllerInputProvider
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @StateObject private var acquisition = ROMAcquisition()
    @State private var selectedFile: RomMGameFile?
    /// RomM's save states for this game, newest first, once fetched.
    @State private var states: [RomMState] = []
    /// A state the user pinned the launch to; nil means the usual prompt for
    /// the newest one.
    @State private var selectedState: RomMState?
    @Namespace private var detailScope

    /// Files worth offering, best guess first. Falls back to the raw list when
    /// no core is resolved, so an unplayable platform still shows what is there.
    private var candidates: [RomMGameFile] {
        guard let core = support.core else { return game.files }
        return rankedLaunchFiles(game.files, core: core)
    }

    private var launchFile: RomMGameFile? { selectedFile ?? candidates.first }

    /// What the showcase panel features beside the cover: the gameplay clip
    /// when RomM has one and previews are on, else the title screen or first
    /// screenshot, else nothing — the text then takes the room.
    private enum FeaturedMedia: Equatable {
        case video(path: String, poster: String?)
        case still(path: String)
        case none
    }

    @AppStorage(StorageKey.playVideoPreviews) private var playVideoPreviews = true
    @AppStorage(StorageKey.autoSaveResume) private var autoSaveResume = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// One player feeds both the crisp panel and the blurred backdrop, so the
    /// clip streams and decodes once.
    @StateObject private var clip = ClipPlayback()
    @State private var backdropClipReady = false
    @State private var panelClipReady = false
    /// Width over height of the cover and of the featured still, once each
    /// has loaded; the showcase sizes their slots from these.
    @State private var coverAspect: CGFloat?
    @State private var mediaAspect: CGFloat?

    private var featuredMedia: FeaturedMedia {
        let still = game.media.stillPath
        if playVideoPreviews, !reduceMotion, let video = game.media.videoPath,
           connection.resourceURL(path: video) != nil {
            return .video(path: video, poster: still)
        }
        if let still { return .still(path: still) }
        return .none
    }

    var body: some View {
        // Everything is budgeted to fit one 1080p screen. tvOS scrolls a
        // focused control toward the centre, so a page taller than the
        // screen slid the showcase off the top the moment Play took focus —
        // on the one screen whose point is the showcase. About and the
        // screens sit beside Play rather than below it for that reason.
        ZStack {
            BrandPageBackground()
            ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                showcase
                HStack(alignment: .top, spacing: 48) {
                    VStack(alignment: .leading, spacing: 22) {
                        HStack(alignment: .center, spacing: 16) {
                            playArea
                            actions
                        }
                        controllerNotice
                        statePicker
                        filePicker
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if hasSummary || !remainingScreenPaths.isEmpty {
                        VStack(alignment: .leading, spacing: 18) {
                            summary
                            screens
                        }
                        .frame(width: ROMDetailLayout.aboutColumnWidth, alignment: .leading)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 58)
            .padding(.top, 40)
            .padding(.bottom, 30)
            }
        }
        .focusScope(detailScope)
        .task {
            if support.isPlayable { states = await connection.states(forRomID: game.id) }
            #if DEBUG
            let environment = ProcessInfo.processInfo.environment
            if let count = environment[ROMDetailFixture.statesKey].flatMap(Int.init) {
                states = ROMDetailFixture.states(count: count, romID: game.id)
            }
            if let phase = environment[ROMDetailFixture.phaseKey] {
                acquisition.setPhaseForUITesting(phase)
            }
            #endif
        }
        .task(id: featuredMedia) {
            backdropClipReady = false
            panelClipReady = false
            if case let .video(path, _) = featuredMedia, let url = connection.resourceURL(path: path) {
                clip.start(url)
            } else {
                clip.stop()
            }
        }
        .onDisappear { clip.stop() }
        .task {
            // Recorded once per detail view rather than once per card render:
            // a shaded card in a grid is not an attempt to play, but opening
            // the detail screen for it is a real encounter with a gap.
            switch support {
            case .supported:
                break
            case let .coreNotBundled(core):
                Analytics.shared.trackCoreError(
                    .coreNotBundled,
                    core: core,
                    platformSlug: game.platformSlug
                )
            case let .requiresBIOS(core):
                Analytics.shared.trackCoreError(
                    .requiresBIOS,
                    core: core,
                    platformSlug: game.platformSlug
                )
            case .unmappedPlatform:
                Analytics.shared.trackCoreError(
                    .unsupportedPlatform,
                    platformSlug: game.platformSlug
                )
            }
        }
    }

    /// The top of the screen: cover, title block, and — when RomM has media
    /// for the title — the gameplay clip or a still, all on a wash of the
    /// cover's own colours. The three columns collapse to two when there is
    /// no media, so a title with only a cover still fills the panel.
    private var showcase: some View {
        ZStack {
            RomMArtwork(
                path: game.coverPath ?? game.media.stillPath,
                cornerRadius: 0,
                maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize,
                placeholderSeed: game.platformSlug
            )
            .scaleEffect(1.15)
            .blur(radius: 30)
            .overlay(.black.opacity(0.42))

            // The clip also drives the backdrop: the same frames, filled and
            // blurred behind the cover and title, so the whole panel moves
            // with the game. It fades in over the cover wash once the first
            // frame is ready, and the wash stays for titles without a clip.
            if let player = clip.player {
                PlayerLayerView(player: player, gravity: .resizeAspectFill) { ready in
                    if ready { backdropClipReady = true }
                }
                .scaleEffect(1.15)
                .blur(radius: 34)
                .overlay(.black.opacity(0.5))
                .opacity(backdropClipReady ? 1 : 0)
                .animation(.easeInOut(duration: 0.6), value: backdropClipReady)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }

            HStack(alignment: .center, spacing: 40) {
                RomMArtwork(
                    path: game.coverPath,
                    cornerRadius: 18,
                    maxPixelSize: ServerConnectionCoordinator.detailArtworkPixelSize,
                    placeholderTitle: game.displayName,
                    placeholderSubtitle: game.platformName,
                    placeholderSeed: game.platformSlug,
                    onImageSize: { coverAspect = ROMDetailLayout.aspect(of: $0) }
                )
                .frame(width: coverSize.width, height: coverSize.height)
                .accessibilityIdentifier("rom-detail-cover")
                .shadow(color: .black.opacity(0.5), radius: 20, y: 12)
                .unplayableShading(support.isPlayable)

                header
                    .frame(maxWidth: .infinity, alignment: .leading)

                featuredMediaPanel
            }
            .padding(40)
            // A slot changes shape once, when its image arrives and is not the
            // assumed shape; easing it keeps the title from jumping sideways.
            .animation(.easeOut(duration: 0.25), value: coverSize)
            .animation(.easeOut(duration: 0.25), value: mediaSize)
        }
        .frame(height: 440)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    /// The cover's slot. The card the user came from has usually decoded
    /// this cover already, so its shape is known before the detail-size
    /// image arrives and the slot opens at the right shape.
    private var coverSize: CGSize {
        ROMDetailLayout.coverSize(
            aspect: coverAspect ?? connection.cachedArtworkSize(path: game.coverPath).flatMap(ROMDetailLayout.aspect(of:))
        )
    }

    private var mediaSize: CGSize {
        ROMDetailLayout.mediaSize(aspect: mediaAspect)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(game.platformName.uppercased())
                .font(.caption.bold())
                .tracking(2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white.opacity(0.8))

            // The title is the largest text in the panel. The core line under
            // it was set a size larger and wrapped to two lines, so the name
            // of the emulator outweighed the name of the game.
            Text(game.displayName)
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("rom-detail-title")

            if case let .supported(core) = support {
                Label("Plays with \(core.displayName)", systemImage: "cpu")
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(.white.opacity(0.75))
                    .accessibilityIdentifier("rom-detail-core")
            }

            chips
        }
        .foregroundStyle(.white)
    }

    /// What RomM knows about this user and this game, as small capsules:
    /// when it was last played, the rating and status set in RomM, and the
    /// Now Playing / Backlog flags the context menu toggles.
    @ViewBuilder private var chips: some View {
        let properties = game.userProperties
        let items: [(String, String)] = [
            Self.lastPlayedDescription(game.lastPlayed).map { ("clock", $0) },
            (properties.rating ?? 0) > 0 ? ("star.fill", "\(properties.rating ?? 0)/10") : nil,
            properties.status.map { ("flag.fill", $0.displayName) },
            properties.nowPlaying == true ? ("play.rectangle", "Now Playing") : nil,
            properties.backlogged == true ? ("text.badge.plus", "Backlog") : nil,
        ].compactMap { $0 }
        if !items.isEmpty {
            HStack(spacing: 10) {
                ForEach(items, id: \.1) { icon, text in
                    Label(text, systemImage: icon)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.14), in: Capsule())
                }
            }
            .padding(.top, 4)
        }
    }

    /// The clip plays as soon as the screen opens — this is the one place a
    /// user has asked to look at a single game — over its title screen as a
    /// poster, so nothing is black while the stream starts. Both are fitted,
    /// not filled: a 4:3 clip cropped to a wide panel loses its HUD. The
    /// panel takes the still's own shape, so there is nothing to letterbox
    /// unless the clip and its poster disagree.
    @ViewBuilder private var featuredMediaPanel: some View {
        switch featuredMedia {
        case let .video(_, poster):
            ZStack {
                Color.black.opacity(0.55)
                if let poster {
                    RomMArtwork(
                        path: poster,
                        cornerRadius: 0,
                        maxPixelSize: ServerConnectionCoordinator.screenArtworkPixelSize,
                        contentMode: .fit,
                        onImageSize: { mediaAspect = ROMDetailLayout.aspect(of: $0) }
                    )
                }
                if let player = clip.player {
                    PlayerLayerView(player: player, gravity: .resizeAspect) { ready in
                        if ready { panelClipReady = true }
                    }
                    .opacity(panelClipReady ? 1 : 0)
                    .animation(.easeInOut(duration: 0.35), value: panelClipReady)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: mediaSize.width, height: mediaSize.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityHidden(true)
        case let .still(path):
            ZStack {
                Color.black.opacity(0.55)
                RomMArtwork(
                    path: path,
                    cornerRadius: 0,
                    maxPixelSize: ServerConnectionCoordinator.screenArtworkPixelSize,
                    contentMode: .fit,
                    onImageSize: { mediaAspect = ROMDetailLayout.aspect(of: $0) }
                )
            }
            .frame(width: mediaSize.width, height: mediaSize.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityHidden(true)
        case .none:
            EmptyView()
        }
    }

    @ViewBuilder private var playArea: some View {
        if case let .supported(core) = support {
            switch acquisition.phase {
            case .idle:
                Button {
                    guard let launchFile else { return }
                    acquisition.start(
                        game: game,
                        file: launchFile,
                        core: core,
                        connection: connection
                    ) { romURL in
                        onReady(core, romURL, selectedState)
                    }
                } label: {
                    Label("Play", systemImage: "play.fill")
                        .font(.title3.bold())
                        .actionRowLabel()
                        .padding(.horizontal, 22)
                }
                .disabled(launchFile == nil)
                .prefersDefaultFocus(in: detailScope)
                .accessibilityIdentifier("rom-detail-play")

            case let .downloading(status):
                VStack(alignment: .leading, spacing: 14) {
                    ProgressView(value: status.fraction) {
                        Text(status.title)
                    } currentValueLabel: {
                        Text(status.detail)
                    }
                    .frame(maxWidth: 520)
                    .accessibilityIdentifier("rom-detail-progress")

                    Button("Cancel") { acquisition.cancel() }
                }

            case .preparing:
                HStack(spacing: 14) {
                    ProgressView()
                    Text("Preparing…").font(.title3)
                }
                .accessibilityIdentifier("rom-detail-preparing")

            case let .failed(message):
                VStack(alignment: .leading, spacing: 14) {
                    Text(message)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 620, alignment: .leading)
                    Button {
                        guard let launchFile else { return }
                        acquisition.start(
                            game: game,
                            file: launchFile,
                            core: core,
                            connection: connection
                        ) { romURL in
                            onReady(core, romURL, selectedState)
                        }
                    } label: {
                        Label("Try Again", systemImage: "arrow.clockwise")
                    }
                    .prefersDefaultFocus(in: detailScope)
                }
            }
        } else {
            unsupportedNotice
        }
    }

    /// Sits under the action row, not inside it: as a second line of the Play
    /// column it was as wide as its sentence and left the other actions the
    /// remainder.
    @ViewBuilder private var controllerNotice: some View {
        if support.isPlayable, acquisition.phase == .idle, controllerInput.controllerNames.isEmpty {
            Label(ControllerRequirementNotice.detailScreenCaption, systemImage: "gamecontroller")
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("rom-detail-controller-required")
        }
    }

    private var unsupportedNotice: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: "slash.circle")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 8) {
                Text("Not playable on this Apple TV")
                    .font(.headline)
                Text(support.explanation(platformName: game.platformName) ?? "")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(24)
        .frame(maxWidth: 660, alignment: .leading)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityIdentifier("rom-detail-unsupported")
    }

    /// RomM's save slots for this game. The first card is what Play does on
    /// its own — continue from the newest slot with auto-resume on, or start
    /// fresh with it off — and any other card pins the launch to that slot.
    @ViewBuilder private var statePicker: some View {
        if !states.isEmpty, support.isPlayable, case let .supported(core) = support {
            VStack(alignment: .leading, spacing: 12) {
                Text("Resume from").font(.headline)
                ScrollView(.horizontal) {
                    HStack(spacing: 16) {
                        SaveSlotCard(
                            kind: .default(
                                title: autoSaveResume ? "Continue" : "Start fresh",
                                icon: autoSaveResume ? "arrow.clockwise" : "play"
                            ),
                            coverPath: game.coverPath,
                            seed: game.platformSlug,
                            isSelected: selectedState == nil
                        ) { selectedState = nil }
                        ForEach(SaveStateSlots.ordered(states, emulatorTag: core.rawValue)) { state in
                            SaveSlotCard(
                                kind: .state(state),
                                coverPath: game.coverPath,
                                seed: game.platformSlug,
                                isSelected: selectedState?.id == state.id
                            ) { selectedState = state }
                        }
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 4)
                }
                .scrollIndicators(.hidden)
            }
            .disabled(acquisition.phase.isBusy)
            .accessibilityIdentifier("rom-detail-states")
        }
    }

    /// "2 hours ago · gambatte": when the snapshot was taken and which
    /// emulator RomM recorded for it, since a state from another core will
    /// not load in this one.
    static func stateLabel(_ state: RomMState, now: Date = Date()) -> String {
        let when = lastPlayedDescription(state.updatedAt.isEmpty ? state.createdAt : state.updatedAt, now: now)?
            .replacingOccurrences(of: "Last played ", with: "") ?? state.fileName
        if let emulator = state.emulator?.trimmingCharacters(in: .whitespacesAndNewlines), !emulator.isEmpty {
            return "\(when) · \(emulator)"
        }
        return when
    }

    @ViewBuilder private var filePicker: some View {
        if candidates.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                Text("File").font(.headline)
                Text("RomM has \(candidates.count) files for this game. Choose which one to boot.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal) {
                    HStack(spacing: 14) {
                        ForEach(candidates) { candidate in
                            let isSelected = candidate.id == launchFile?.id
                            Button { selectedFile = candidate } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    Text(candidate.fileName).lineLimit(1)
                                }
                                .padding(.horizontal, 20)
                                .padding(.vertical, 13)
                                .background(
                                    .white.opacity(isSelected ? 0.20 : 0.06),
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)
            }
            // Changing the file mid-transfer would leave the download running
            // against the file the user just moved away from.
            .disabled(acquisition.phase.isBusy)
        }
    }

    private var summaryText: String {
        (game.summary ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasSummary: Bool { !summaryText.isEmpty }

    @ViewBuilder private var summary: some View {
        if hasSummary {
            VStack(alignment: .leading, spacing: 10) {
                Text("About").font(.headline)
                Text(summaryText)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// The title screen and in-game screenshots RomM scraped, as a strip of
    /// 4:3 stills. Decorative and unfocusable: the strip exists so the screen
    /// shows the game and not only its box, and it is simply absent for a
    /// title RomM has no screens for.
    /// Screens the showcase is not already featuring, at most two.
    private var remainingScreenPaths: [String] {
        let featured: String? = {
            switch featuredMedia {
            case let .video(_, poster): poster
            case let .still(path): path
            case .none: nil
            }
        }()
        return Array(game.media.screenPaths.filter { $0 != featured }.prefix(2))
    }

    @ViewBuilder private var screens: some View {
        let paths = remainingScreenPaths
        if !paths.isEmpty {
            HStack(spacing: 18) {
                ForEach(paths, id: \.self) { path in
                    RomMArtwork(
                        path: path,
                        cornerRadius: 14,
                        maxPixelSize: ServerConnectionCoordinator.screenArtworkPixelSize
                    )
                    .frame(width: 240, height: 180)
                }
            }
            .accessibilityHidden(true)
        }
    }

    /// The actions beside Play, in the order they are reached for: the
    /// favourite toggle, this game's controller layout, then everything else.
    ///
    /// Each label is one line at its own width. Squeezed into what Play left
    /// them, the titles used to break mid-word ("Add Fa-vorite",
    /// "Con-trolle-r") and the row came out four different heights. The
    /// favourite toggle fills its heart instead of changing its words, so
    /// pressing it moves nothing under the focus, and More is the bare
    /// ellipsis tvOS uses for it — together that is what lets four buttons
    /// fit beside About. The row is shown beside Play and the brief
    /// Preparing spinner only: a download's progress bar and a failure's
    /// message need the width for themselves.
    @ViewBuilder private var actions: some View {
        if support.isPlayable, showsActions {
            let isFavorite = connection.isFavorite(game)
            let hasControllerProfile = controllerInput.profileStore.profiles.hasOverride(for: .game(romID: game.id))
            HStack(spacing: 16) {
                Button {
                    connection.toggleFavorite(game)
                } label: {
                    Label("Favorite", systemImage: isFavorite ? "heart.fill" : "heart")
                        .actionRowLabel()
                }
                .accessibilityLabel(isFavorite ? "Remove Favorite" : "Add Favorite")
                .accessibilityIdentifier("rom-detail-favorite")

                // Per-game controller profile (issue #4). The editor edits
                // the single provider's store; the launch path resolves it.
                NavigationLink {
                    ControllerProfileEditorView(
                        store: controllerInput.profileStore,
                        scope: .game(romID: game.id),
                        title: game.displayName,
                        platformSlug: game.platformSlug,
                        platformName: game.platformName
                    )
                } label: {
                    Label(hasControllerProfile ? "Controller ✓" : "Controller", systemImage: "gamecontroller")
                        .actionRowLabel()
                }
                .accessibilityIdentifier("rom-detail-controller-profile")

                Menu {
                    GameActionMenu(game: game)
                } label: {
                    Label("More", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                        .actionRowLabel()
                }
                .accessibilityLabel("More")
                .accessibilityIdentifier("rom-detail-more")
            }
        }
    }

    private var showsActions: Bool {
        switch acquisition.phase {
        case .idle, .preparing: true
        case .downloading, .failed: false
        }
    }

    /// RomM sends an ISO-8601 timestamp; the shelf only needs how long ago.
    static func lastPlayedDescription(
        _ raw: String?,
        now: Date = Date()
    ) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = parser.date(from: raw) ?? {
            let fallback = ISO8601DateFormatter()
            fallback.formatOptions = [.withInternetDateTime]
            return fallback.date(from: raw)
        }()
        guard let date else { return nil }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Last played \(formatter.localizedString(for: date, relativeTo: now))"
    }
}

/// Shading applied to a card whose platform this build cannot play. Desaturating
/// as well as dimming matters on a ten-foot display: cover art is colourful
/// enough that opacity alone still reads as "available, just further away".
private struct UnplayableShading: ViewModifier {
    let isPlayable: Bool

    func body(content: Content) -> some View {
        content
            .saturation(isPlayable ? 1 : 0)
            .opacity(isPlayable ? 1 : 0.32)
    }
}

private extension View {
    func unplayableShading(_ isPlayable: Bool) -> some View {
        modifier(UnplayableShading(isPlayable: isPlayable))
    }

    /// One line, never narrower than its text, at the action row's height.
    func actionRowLabel() -> some View {
        lineLimit(1)
            .fixedSize()
            .frame(height: ROMDetailLayout.actionLabelHeight)
    }
}

private struct GameCard: View {
    let game: RomMGame
    let support: PlatformSupport
    let action: () -> Void
    @EnvironmentObject private var connection: ServerConnectionCoordinator

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 11) {
                RomMArtwork(
                    path: game.coverPath,
                    cornerRadius: 18,
                    maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize,
                    placeholderTitle: game.displayName,
                    placeholderSubtitle: game.platformName,
                    placeholderSeed: game.platformSlug
                )
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .overlay {
                        if support.isPlayable {
                            FocusVideoPreview(path: game.media.videoPath, cornerRadius: 18)
                        }
                    }
                    .focusRing(cornerRadius: 18)
                    .overlay(alignment: .topTrailing) {
                        if connection.isFavorite(game), support.isPlayable {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(.white)
                                .padding(10)
                                .background(.pink, in: Circle())
                                .padding(10)
                        }
                    }
                    .unplayableShading(support.isPlayable)
                    .overlay {
                        if !support.isPlayable {
                            Image(systemName: "slash.circle")
                                .font(.system(size: 44))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }

                Text(game.displayName)
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(support.isPlayable ? 1 : 0.55)

                // The reason replaces the platform name rather than joining it:
                // a shaded card has one thing worth saying, and it stays at full
                // contrast so it is legible across the room.
                Text(support.shortReason ?? game.platformName)
                    .font(.subheadline)
                    .foregroundStyle(support.isPlayable ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange))
                    .lineLimit(1)
            }
        }
        .buttonStyle(CardFocusStyle())
        .raisedWhenFocused()
        .disabled(!support.isPlayable)
        .contextMenu { if support.isPlayable { GameActionMenu(game: game) } }
        .accessibilityLabel(
            support.isPlayable
                ? Text(game.displayName)
                : Text("\(game.displayName), unavailable. \(support.shortReason ?? "")")
        )
    }
}

private struct PlatformCard: View {
    let platform: RomMPlatform
    let support: PlatformSupport
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 14) {
                PlatformArtwork(platform: platform)
                    .frame(maxWidth: .infinity)
                    .frame(height: 118)
                    .unplayableShading(support.isPlayable)
                    .overlay {
                        if !support.isPlayable {
                            Image(systemName: "slash.circle")
                                .font(.system(size: 40))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }

                // Two reserved lines at one size: "DOS" and "Nintendo
                // Entertainment System" must read as the same kind of card,
                // not one huge and one shrunk to a caption.
                Text(platform.displayName)
                    .font(.system(size: 26, weight: .semibold))
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .opacity(support.isPlayable ? 1 : 0.55)

                if let reason = support.shortReason {
                    Text(reason)
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(gameCountLabel(platform.romCount))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 224)
            .background(
                .white.opacity(support.isPlayable ? 0.075 : 0.03),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .focusRing(cornerRadius: 24)
        }
        .buttonStyle(CardFocusStyle(scale: 1.06))
        .raisedWhenFocused()
        .disabled(!support.isPlayable)
        .accessibilityLabel(
            support.isPlayable
                ? Text("\(platform.displayName), \(gameCountLabel(platform.romCount))")
                : Text("\(platform.displayName), unavailable. \(support.shortReason ?? "")")
        )
    }
}

private struct PlatformArtwork: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    let platform: RomMPlatform
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
            } else {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 58))
                    .foregroundStyle(.white.opacity(0.28))
            }
        }
        .task(id: "\(platform.fsSlug ?? "")|\(platform.slug)|\(platform.logoPath ?? "")") {
            image = await connection.platformArtwork(for: platform)
        }
    }
}

private struct GameActionMenu: View {
    let game: RomMGame
    @EnvironmentObject private var connection: ServerConnectionCoordinator

    var body: some View {
        Button {
            connection.toggleFavorite(game)
        } label: {
            Label(connection.isFavorite(game) ? "Remove Favorite" : "Add Favorite", systemImage: connection.isFavorite(game) ? "heart.slash" : "heart")
        }
        Button {
            connection.setNowPlaying(!(game.userProperties.nowPlaying ?? false), for: game)
        } label: {
            Label((game.userProperties.nowPlaying ?? false) ? "Remove from Now Playing" : "Add to Now Playing", systemImage: "play.rectangle")
        }
        Button {
            connection.setBacklogged(!(game.userProperties.backlogged ?? false), for: game)
        } label: {
            Label((game.userProperties.backlogged ?? false) ? "Remove from Backlog" : "Add to Backlog", systemImage: "text.badge.plus")
        }
        Menu("Set Game Status") {
            ForEach(RomMGameStatus.allCases, id: \.rawValue) { status in
                Button(status.displayName) { connection.updateStatus(status, for: game) }
            }
        }
        if game.lastPlayed != nil {
            Button(role: .destructive) {
                connection.removeFromContinuePlaying(game)
            } label: {
                Label("Remove from Continue Playing", systemImage: "clock.badge.xmark")
            }
        }
    }
}

private struct CollectionCard: View {
    let collection: RomMCollection
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                RomMArtwork(
                    path: collection.coverPath ?? collection.coverPaths.first,
                    cornerRadius: 24,
                    maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize,
                    placeholderSeed: collection.name
                )
                    .frame(height: 190)
                    .overlay {
                        LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                    }
                VStack(alignment: .leading, spacing: 4) {
                    Text(collection.name).font(.title3.bold()).lineLimit(1)
                    Text(gameCountLabel(collection.romCount)).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .focusRing(cornerRadius: 24)
        }
        .buttonStyle(CardFocusStyle(scale: 1.06))
        .raisedWhenFocused()
    }
}

/// A settings toggle drawn like the settings rows around it, so the page
/// reads as one list rather than cards followed by bare switches.
private struct SettingsToggleRow: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        // No tint and no extra plate: a tinted tvOS toggle paints its "on"
        // state solid colour and its label in the same colour, and the
        // toggle already draws a plate that inverts under focus.
        Toggle(isOn: $isOn) {
            HStack(spacing: 24) {
                Image(systemName: icon)
                    .font(.system(size: 34))
                    .frame(width: 72, height: 72)
                    .background(color.opacity(0.25), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold())
                    Text(subtitle)
                        .font(.subheadline)
                        .opacity(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 6)
        }
    }
}

/// One save slot — a RomM state, or a stand-in such as "New slot" — as a
/// card: the screenshot RomM keeps with the state, when it was written, and
/// which emulator wrote it. Shared by the pause menu's slot picker and the
/// detail screen's "Resume from" row so a slot looks the same everywhere.
struct SaveSlotCard: View {
    enum Kind {
        case state(RomMState)
        case newSlot
        case local(Date?)
        case `default`(title: String, icon: String)
    }

    let kind: Kind
    let coverPath: String?
    let seed: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    switch kind {
                    case let .state(state):
                        RomMArtwork(
                            path: state.screenshotPath ?? coverPath,
                            cornerRadius: 12,
                            maxPixelSize: ServerConnectionCoordinator.screenArtworkPixelSize,
                            placeholderSeed: seed
                        )
                        if SaveStateSlots.isAuto(state) {
                            badge("Auto")
                        }
                    case .local:
                        RomMArtwork(path: coverPath, cornerRadius: 12, maxPixelSize: ServerConnectionCoordinator.cardArtworkPixelSize, placeholderSeed: seed)
                        badge("This Apple TV")
                    case .newSlot:
                        glyph("plus")
                    case let .default(_, icon):
                        glyph(icon)
                    }
                }
                .frame(width: 236, height: 132)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .frame(width: 260)
            .background(
                isSelected ? AnyShapeStyle(BrandPalette.accentDeep.opacity(0.55)) : AnyShapeStyle(.white.opacity(0.07)),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .focusRing(cornerRadius: 18)
        }
        .buttonStyle(CardFocusStyle(scale: 1.06))
        .raisedWhenFocused()
        .accessibilityLabel(Text("\(title), \(subtitle)"))
    }

    private var title: String {
        switch kind {
        case let .state(state): SaveStateSlots.isAuto(state) ? "Auto save" : "Save slot"
        case .newSlot: "New slot"
        case .local: "Unsynced save"
        case let .default(title, _): title
        }
    }

    private var subtitle: String {
        switch kind {
        case let .state(state):
            return ROMDetailView.stateLabel(state)
        case .newSlot:
            return "Save here"
        case let .local(date):
            guard let date else { return "Not yet on RomM" }
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .full
            return formatter.localizedString(for: date, relativeTo: Date())
        case .default:
            return " "
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(.black.opacity(0.7), in: Capsule())
            .foregroundStyle(.white)
            .padding(8)
    }

    private func glyph(_ name: String) -> some View {
        ZStack {
            Color.white.opacity(0.06)
            Image(systemName: name)
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
        }
    }
}

/// A selectable capsule for sort, filter, and save-state rows.
private struct BrowseChip: View {
    let title: String
    let icon: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.subheadline) }
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                isSelected ? AnyShapeStyle(BrandPalette.accentDeep.opacity(0.85)) : AnyShapeStyle(.white.opacity(0.08)),
                in: Capsule()
            )
            .focusRing(cornerRadius: 22)
        }
        .buttonStyle(CardFocusStyle(scale: 1.06))
        .raisedWhenFocused()
    }
}

private struct SettingsRow: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: icon)
                    .font(.system(size: 38))
                    .frame(width: 72, height: 72)
                    .background(color.opacity(0.25), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold())
                    Text(subtitle).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(22)
            .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .focusRing(cornerRadius: 24)
        }
        .buttonStyle(CardFocusStyle(scale: 1.03))
        .raisedWhenFocused()
    }
}

private struct RomMArtwork: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    let path: String?
    let cornerRadius: CGFloat
    /// The resolution this instance is actually drawn at. Grid and shelf cards
    /// pass the card size so a page of them decodes and caches at a fraction of
    /// what the full-screen detail art needs.
    var maxPixelSize = ServerConnectionCoordinator.detailArtworkPixelSize
    /// When set, a title with no art gets a ``GeneratedCover`` carrying this
    /// text instead of the bare gradient and glyph.
    var placeholderTitle: String?
    var placeholderSubtitle: String?
    /// Tints the placeholder; the platform slug, so a system's unscraped
    /// titles share a colour. Also used when only the gradient is wanted.
    var placeholderSeed = ""
    /// `.fill` crops to the frame, which every card wants; `.fit` letterboxes
    /// inside it for a screenshot or title screen whose whole picture matters.
    var contentMode: ContentMode = .fill
    /// Told the decoded image's size when one loads, for a caller that
    /// shapes its frame to the art instead of cropping the art to a frame.
    var onImageSize: ((CGSize) -> Void)?
    @State private var image: UIImage?
    /// True once the load has answered, so the generated cover is shown for a
    /// title that has no art rather than flashed under one that is arriving.
    @State private var hasResolved = false

    private var hue: Double { PlaceholderTint.hue(for: placeholderSeed) }

    var body: some View {
        ZStack {
            if contentMode == .fit {
                // Takes the proposed size like the gradients do, so the clip
                // below still clips to the caller's frame; the letterbox
                // shows whatever the caller put behind.
                Color.clear
            } else if placeholderSeed.isEmpty {
                LinearGradient(
                    colors: [BrandPalette.accent.opacity(0.32), BrandPalette.accentDeep.opacity(0.12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(hue: hue, saturation: 0.55, brightness: 0.62),
                        Color(hue: hue, saturation: 0.65, brightness: 0.22),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            if image == nil, let placeholderTitle, path == nil || hasResolved {
                GeneratedCover(title: placeholderTitle, subtitle: placeholderSubtitle, seed: placeholderSeed)
            } else if image == nil, placeholderTitle == nil {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        // The art goes in an overlay, not the stack: a filled image reports
        // its own scaled size, and a stack grows to it, so a wide cover scan
        // would spill past the frame the caller asked for and only be clipped
        // at the spilled size. The gradient takes exactly the proposed size,
        // so clipping here clips to the caller's frame.
        .overlay {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            }
        }
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: path) {
            hasResolved = false
            image = await connection.artwork(path: path, maxPixelSize: maxPixelSize)
            hasResolved = true
            if let image { onImageSize?(image.size) }
        }
    }
}

/// Plays a title's scraped gameplay clip over its cover once the card has held
/// focus for a beat, and tears it down the moment focus moves on.
///
/// The delay is what keeps a shelf fast: a swipe across ten cards must not
/// open ten network streams, so nothing at all happens until focus has rested
/// on one card for ``focusDelay``. Only the focused card can be playing, so
/// at most one player exists at a time, and it is released — not paused — on
/// focus loss so a long browse never accumulates decoders. A card whose title
/// has no clip renders nothing, and the cover underneath is untouched.
private struct FocusVideoPreview: View {
    let path: String?
    let cornerRadius: CGFloat
    var gravity: AVLayerVideoGravity = .resizeAspectFill

    /// Long enough that scanning past a card never starts a stream, short
    /// enough that resting on one feels like the clip was waiting. Matches
    /// the hover delay RomM's own gallery uses.
    static let focusDelay: Duration = .seconds(1)

    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @Environment(\.isFocused) private var isFocused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(StorageKey.playVideoPreviews) private var playVideoPreviews = true
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    @State private var isPresenting = false

    private var isEnabled: Bool {
        playVideoPreviews && !reduceMotion && connection.resourceURL(path: path) != nil
    }

    var body: some View {
        ZStack {
            if let player {
                PlayerLayerView(player: player, gravity: gravity) { ready in
                    if ready { isPresenting = true }
                }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    // Fades in only once the first frame is ready, so the cover
                    // never gives way to a black rectangle while buffering.
                    .opacity(isPresenting ? 1 : 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.35), value: isPresenting)
        .task(id: isFocused && isEnabled) {
            guard isFocused, isEnabled, let url = connection.resourceURL(path: path) else {
                stop()
                return
            }
            try? await Task.sleep(for: Self.focusDelay)
            guard !Task.isCancelled else { return }
            start(url)
        }
        .onDisappear(perform: stop)
    }

    private func start(_ url: URL) {
        let queue = AVQueuePlayer()
        queue.isMuted = true
        queue.allowsExternalPlayback = false
        queue.preventsDisplaySleepDuringVideoPlayback = false
        let item = AVPlayerItem(url: url)
        // A few seconds is plenty for a preview and keeps the first frame quick
        // on a clip that is several megabytes.
        item.preferredForwardBufferDuration = 3
        looper = AVPlayerLooper(player: queue, templateItem: item)
        player = queue
        queue.play()
    }

    private func stop() {
        isPresenting = false
        player?.pause()
        looper = nil
        player = nil
    }
}

/// A muted, looping clip owned by a screen rather than a card. Several
/// `PlayerLayerView`s can show the one player — the detail screen draws it
/// crisp in its panel and blurred across its backdrop — so the clip is
/// fetched and decoded once however many places show it.
@MainActor
final class ClipPlayback: ObservableObject {
    @Published private(set) var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?

    func start(_ url: URL) {
        stop()
        let queue = AVQueuePlayer()
        queue.isMuted = true
        queue.allowsExternalPlayback = false
        queue.preventsDisplaySleepDuringVideoPlayback = false
        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 3
        looper = AVPlayerLooper(player: queue, templateItem: item)
        player = queue
        queue.play()
    }

    func stop() {
        player?.pause()
        looper = nil
        player = nil
    }
}

/// A bare `AVPlayerLayer` host. AVKit's `VideoPlayer` brings transport
/// controls and takes focus, neither of which belongs inside a library card.
///
/// `onReadyForDisplay` fires with the layer's own first-frame signal. That is
/// the one to trust: the looper plays copies of its template item, so an
/// item's `status` never reports for the copy on screen, and the player's
/// `timeControlStatus` turns to playing before a frame has been decoded.
private struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    var gravity: AVLayerVideoGravity = .resizeAspectFill
    let onReadyForDisplay: (Bool) -> Void

    func makeUIView(context: Context) -> PlayerLayerHostView {
        let view = PlayerLayerHostView()
        view.playerLayer.videoGravity = gravity
        view.playerLayer.player = player
        context.coordinator.observe(view.playerLayer)
        return view
    }

    func updateUIView(_ view: PlayerLayerHostView, context: Context) {
        context.coordinator.onReadyForDisplay = onReadyForDisplay
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }

    static func dismantleUIView(_ view: PlayerLayerHostView, coordinator: Coordinator) {
        coordinator.observation = nil
        view.playerLayer.player = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(onReadyForDisplay: onReadyForDisplay) }

    @MainActor
    final class Coordinator {
        var onReadyForDisplay: (Bool) -> Void
        var observation: NSKeyValueObservation?

        init(onReadyForDisplay: @escaping (Bool) -> Void) {
            self.onReadyForDisplay = onReadyForDisplay
        }

        func observe(_ layer: AVPlayerLayer) {
            // KVO delivers on the thread that changed the value, which for
            // AVFoundation is one of its own queues; forward the plain Bool
            // to the main actor rather than touching state from there.
            observation = layer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] layer, _ in
                let ready = layer.isReadyForDisplay
                Task { @MainActor in self?.onReadyForDisplay(ready) }
            }
        }
    }

    final class PlayerLayerHostView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

extension LibraryGameView {
    /// The slug the Video settings' per-platform override is keyed by. A
    /// game names its platform by one slug, which may be RomM's API slug or
    /// its folder slug; the override page lists platforms by API slug, so
    /// resolve through the platform list when it has loaded.
    var videoPlatformKey: String {
        if let platform = connection.platforms.first(where: {
            $0.slug == game.platformSlug || $0.fsSlug == game.platformSlug
        }) {
            return platform.slug
        }
        return game.platformSlug
    }

    /// The rect an image of `aspect` occupies when aspect-fitted and centred
    /// in `size` — the same placement `.aspectRatio(contentMode: .fit)` gives.
    static func fittedRect(aspect: CGFloat, in size: CGSize) -> CGRect {
        guard aspect > 0, size.width > 0, size.height > 0 else { return CGRect(origin: .zero, size: size) }
        var fitted = size
        if size.width / size.height > aspect {
            fitted.width = size.height * aspect
        } else {
            fitted.height = size.width / aspect
        }
        return CGRect(
            x: (size.width - fitted.width) / 2,
            y: (size.height - fitted.height) / 2,
            width: fitted.width,
            height: fitted.height
        )
    }
}

private extension BundledLibretroCore {
    /// How far a bezel's window may be from this core's picture and still be
    /// filled by it (`BezelWindow.stretchTolerance` for everyone else).
    ///
    /// Beetle PCE Fast declares 6/5 × 243/height: Mednafen's pixel-aspect
    /// answer for the PC Engine's 256-wide mode, 1.215 for a 240-line frame.
    /// That is 10% narrower than the 4:3 CRT window ScreenScraper cuts for the
    /// TurboGrafx-16, so the default rule letterboxed *1943 Kai* with 65 px of
    /// black inside the window on each side. The console filled a television
    /// like any other, so this one core gets a wider rule; every other bundled
    /// core's declaration (or pixels) already lands inside the default.
    var bezelStretchTolerance: CGFloat {
        self == .mednafenPceFast ? 0.12 : BezelWindow.stretchTolerance
    }
}
