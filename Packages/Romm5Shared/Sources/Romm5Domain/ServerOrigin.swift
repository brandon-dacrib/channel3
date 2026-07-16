import Foundation

public struct ServerOrigin: Hashable, Sendable, Codable, CustomStringConvertible {
    public let url: URL

    public init(_ value: String) throws {
        var candidate = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else { throw ServerOriginError.empty }
        if !candidate.contains("://") {
            candidate = "https://\(candidate)"
        }

        guard var components = URLComponents(string: candidate) else {
            throw ServerOriginError.invalid
        }
        let scheme = components.scheme?.lowercased()
        guard scheme == "https" || scheme == "http" else {
            throw ServerOriginError.unsupportedScheme
        }
        guard let host = components.host, !host.isEmpty else {
            throw ServerOriginError.missingHost
        }
        guard components.user == nil, components.password == nil else {
            throw ServerOriginError.credentialsNotAllowed
        }
        guard components.query == nil, components.fragment == nil else {
            throw ServerOriginError.queryOrFragmentNotAllowed
        }

        components.scheme = scheme
        components.host = host.lowercased()
        var path = components.percentEncodedPath
        while path.count > 1, path.hasSuffix("/") { path.removeLast() }
        if path.lowercased().hasSuffix("/api") {
            path.removeLast(4)
        }
        components.percentEncodedPath = path == "/" ? "" : path

        guard let normalizedURL = components.url else {
            throw ServerOriginError.invalid
        }
        url = normalizedURL
    }

    public var heartbeatURL: URL {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        let prefix = components.percentEncodedPath
        components.percentEncodedPath = "\(prefix)/api/heartbeat"
        return components.url!
    }

    public var isSecure: Bool { url.scheme == "https" }
    public var description: String { url.absoluteString }
}

public enum ServerOriginError: Error, Equatable, LocalizedError {
    case empty
    case invalid
    case unsupportedScheme
    case missingHost
    case credentialsNotAllowed
    case queryOrFragmentNotAllowed

    public var errorDescription: String? {
        switch self {
        case .empty: "Enter your RomM server address."
        case .invalid: "That server address is not valid."
        case .unsupportedScheme: "Use an http:// or https:// server address."
        case .missingHost: "The server address needs a host name or IP address."
        case .credentialsNotAllowed: "Do not put a username or password in the server address."
        case .queryOrFragmentNotAllowed: "Enter the RomM server origin without a query or fragment."
        }
    }
}
