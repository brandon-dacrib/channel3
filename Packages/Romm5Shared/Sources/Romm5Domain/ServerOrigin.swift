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
        apiURL(path: "heartbeat")
    }

    public func apiURL(path: String, queryItems: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        let prefix = components.percentEncodedPath
        let suffix = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.percentEncodedPath = "\(prefix)/api/\(suffix)"
        components.queryItems = queryItems.isEmpty ? nil : queryItems
        // All API paths above are app-defined. Still, avoid turning an
        // unexpected URLComponents failure into a process-wide crash.
        return components.url ?? url
    }

    public func webURL(path: String) -> URL {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        let prefix = components.percentEncodedPath
        let pathComponents = path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let relativePath = String(pathComponents[0])
        let suffix = relativePath.hasPrefix("/") ? relativePath : "/\(relativePath)"
        components.percentEncodedPath = "\(prefix)\(suffix)"
        // `percentEncodedQuery` traps when a server-provided artwork path has
        // an unescaped character (for example a space). Decode what we can,
        // then let URLComponents safely encode the query representation.
        if pathComponents.count == 2 {
            let query = String(pathComponents[1])
            components.query = query.removingPercentEncoding ?? query
        } else {
            components.query = nil
        }
        // Artwork paths are supplied by the server, so treat an invalid path
        // as a failed request rather than force-unwrapping and terminating the
        // Apple TV app.
        return components.url ?? url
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
