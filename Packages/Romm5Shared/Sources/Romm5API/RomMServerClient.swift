import Foundation
import DNSResolverC
import Romm5Domain

public struct RomMHeartbeat: Equatable, Sendable {
    public let origin: ServerOrigin
    public let version: String
    public let setupRequired: Bool

    public init(origin: ServerOrigin, version: String, setupRequired: Bool) {
        self.origin = origin
        self.version = version
        self.setupRequired = setupRequired
    }
}

public protocol RomMServerValidating: Sendable {
    func validate(origin: ServerOrigin) async throws -> RomMHeartbeat
}

public protocol RomMServerDiscovering: Sendable {
    func discover() async -> RomMHeartbeat?
}

public protocol DNSSearchDomainProviding: Sendable {
    func searchDomains() -> [String]
}

public struct SystemDNSSearchDomainProvider: DNSSearchDomainProviding {
    public init() {}

    public func searchDomains() -> [String] {
        (0..<6).compactMap { index in
            var buffer = [CChar](repeating: 0, count: 256)
            let length = romm5_copy_dns_search_domain(index, &buffer, buffer.count)
            guard length > 0 else { return nil }
            let bytes = buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }
            return String(decoding: bytes, as: UTF8.self)
        }
    }
}

public protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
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
}

public struct RomMServerClient: RomMServerValidating, Sendable {
    private let transport: any HTTPTransport
    private let requestTimeout: TimeInterval

    public init(
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        requestTimeout: TimeInterval = 15
    ) {
        self.transport = transport
        self.requestTimeout = requestTimeout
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
            throw RomMServerError.network(error.localizedDescription)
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

        let version = try RomMVersion(payload.system.version)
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
    case network(String)
    case httpStatus(Int)
    case notRomM
    case invalidVersion(String)
    case unsupportedVersion(String)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: "The server returned an invalid response."
        case let .network(message): "Could not reach the server: \(message)"
        case let .httpStatus(code): "The server returned HTTP \(code) for /api/heartbeat."
        case .notRomM: "The response did not look like a RomM server."
        case let .invalidVersion(version): "RomM returned an invalid version: \(version)."
        case let .unsupportedVersion(version): "RomM \(version) is not supported. This app requires RomM 5.x."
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

private struct RomMVersion {
    let major: Int

    init(_ value: String) throws {
        let normalized = value.hasPrefix("v") ? String(value.dropFirst()) : value
        guard let first = normalized.split(separator: ".", maxSplits: 1).first,
              let major = Int(first) else {
            throw RomMServerError.invalidVersion(value)
        }
        self.major = major
    }
}
