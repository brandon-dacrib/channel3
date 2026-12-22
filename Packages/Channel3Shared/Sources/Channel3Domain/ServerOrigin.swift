import Foundation

public struct ServerOrigin: Hashable, Sendable, Codable, CustomStringConvertible {
    public let url: URL

    /// What the user typed with every whitespace character removed. No part
    /// of a server address may contain one, and dictation or a slip on the TV
    /// keyboard puts them in the middle ("review. channel3.games") as easily
    /// as at the ends.
    static func removingWhitespace(_ value: String) -> String {
        String(value.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) })
    }

    public init(_ value: String) throws {
        var candidate = Self.removingWhitespace(value)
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
        // "example.com." is the same host in DNS, but URLSession checks the
        // certificate against the name with its dot and fails the TLS
        // handshake — which the user sees as a server that refuses HTTPS.
        var normalizedHost = host.lowercased()
        while normalizedHost.hasSuffix(".") { normalizedHost.removeLast() }
        guard !normalizedHost.isEmpty else { throw ServerOriginError.missingHost }
        components.host = normalizedHost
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
        components.percentEncodedPath = "\(prefix)/api/\(Self.percentEncodedPath(suffix))"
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
        // `percentEncodedPath` traps — a fatal error, not a nil — on any
        // character that is not already valid in a URL path. These paths come
        // from the server's library metadata, where a scraped file name with a
        // space or an accent is ordinary, so they are escaped first.
        components.percentEncodedPath = "\(prefix)\(Self.percentEncodedPath(suffix))"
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

    /// Escapes whatever in `path` is not legal in a URL path, leaving `/` and
    /// every escape that is already well formed (`%20`, `%2F`) as it is.
    ///
    /// The result is always safe to assign to `URLComponents.percentEncodedPath`,
    /// whose setter ends the process on an invalid character. A `%` that does
    /// not begin an escape is itself escaped, as are `?` and `#`, which would
    /// otherwise end the path.
    static func percentEncodedPath(_ path: String) -> String {
        let bytes = Array(path.utf8)
        var encoded = [UInt8]()
        encoded.reserveCapacity(bytes.count)
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            if byte == UInt8(ascii: "%"), index + 2 < bytes.count,
               isHexDigit(bytes[index + 1]), isHexDigit(bytes[index + 2]) {
                encoded.append(contentsOf: bytes[index...(index + 2)])
                index += 3
                continue
            }
            if pathAllowedBytes.contains(byte) {
                encoded.append(byte)
            } else {
                encoded.append(UInt8(ascii: "%"))
                encoded.append(hexDigits[Int(byte >> 4)])
                encoded.append(hexDigits[Int(byte & 0x0F)])
            }
            index += 1
        }
        return String(decoding: encoded, as: UTF8.self)
    }

    private static let hexDigits = Array("0123456789ABCDEF".utf8)

    private static func isHexDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
            || (UInt8(ascii: "A")...UInt8(ascii: "F")).contains(byte)
            || (UInt8(ascii: "a")...UInt8(ascii: "f")).contains(byte)
    }

    /// RFC 3986 `pchar` without the percent sign, plus the segment separator.
    private static let pathAllowedBytes = Set(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$&'()*+,;=:@/".utf8
    )

    /// Whether `candidate` is on this origin: the same scheme, host and port,
    /// with an omitted port read as the scheme's default.
    ///
    /// This is the test for where the paired server's bearer token may be
    /// sent. RomM's metadata carries absolute URLs that point elsewhere — a
    /// platform logo on a metadata provider's image host, for one — and a
    /// request to such a URL must go without the token.
    public func isSameOrigin(as candidate: URL) -> Bool {
        guard let scheme = candidate.scheme?.lowercased(), scheme == url.scheme,
              var host = candidate.host()?.lowercased(), var ownHost = url.host()?.lowercased() else { return false }
        // A fully qualified name with its root dot is the same host.
        while host.hasSuffix(".") { host.removeLast() }
        while ownHost.hasSuffix(".") { ownHost.removeLast() }
        guard !host.isEmpty, host == ownHost else { return false }
        let defaultPort = scheme == "https" ? 443 : 80
        return (candidate.port ?? defaultPort) == (url.port ?? defaultPort)
    }

    public var isSecure: Bool { url.scheme == "https" }
    public var description: String { url.absoluteString }

    /// The address without its scheme — what the user typed, and what error
    /// messages should name back to them ("192.168.1.50:8090").
    public var displayAddress: String {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.scheme = nil
        let value = components?.string ?? url.absoluteString
        // Dropping the scheme leaves the authority prefix behind.
        return value.hasPrefix("//") ? String(value.dropFirst(2)) : value
    }

    /// Whether this address looks like a host on the user's own network: an IP
    /// literal, `localhost`, a single-label name, or one of the suffixes
    /// routers hand out. Such a host almost never has a publicly trusted
    /// certificate, so plain HTTP is the likelier of the two schemes.
    public var isLocalNetworkHost: Bool {
        guard let host = url.host()?.lowercased() else { return false }
        if host == "localhost" || host.hasSuffix(".localhost") { return true }
        // IPv6 literals arrive bracketed or with embedded colons; IPv4 literals
        // are all digits and dots.
        if host.contains(":") || host.hasPrefix("[") { return true }
        if !host.isEmpty, host.allSatisfy({ $0.isNumber || $0 == "." }) { return true }
        if !host.contains(".") { return true }
        return Self.localSuffixes.contains { host.hasSuffix($0) }
    }

    private static let localSuffixes = [".local", ".lan", ".home", ".internal", ".home.arpa"]

    /// The port RomM's own container publishes. A bare host with nothing
    /// listening on the default port is usually this instead.
    public static let defaultContainerPort = 8080

    /// Ordered origins to try for an address the user typed.
    ///
    /// An explicit `https://` is honoured exactly, and the app never downgrades
    /// a scheme the user chose. An explicit `http://` is tried first; for a
    /// public-looking name with no port, HTTPS is kept as a fallback, because
    /// App Transport Security refuses plain HTTP to such a host outright and
    /// the only way forward would be retyping the address on a TV remote.
    /// Without a scheme, both schemes are candidates: plain HTTP first for an address that
    /// looks like it is on the local network (an IP literal, a `.local` or
    /// single-label name), HTTPS first for anything that looks like a public
    /// name. Either way the other scheme is still tried, so entering
    /// `192.168.1.50:8090` connects instead of failing on TLS.
    public static func candidates(for value: String) throws -> [ServerOrigin] {
        let trimmed = removingWhitespace(value)
        guard !trimmed.isEmpty else { throw ServerOriginError.empty }
        if trimmed.contains("://") {
            let explicit = try ServerOrigin(trimmed)
            if !explicit.isSecure, explicit.url.port == nil, !explicit.isLocalNetworkHost,
               let upgraded = explicit.replacing(scheme: "https") {
                return [explicit, upgraded]
            }
            return [explicit]
        }

        // Validate once through the normal initializer so a hopeless address
        // (credentials, a query string) still reports exactly what is wrong
        // rather than quietly probing nothing.
        let plaintext = try ServerOrigin("http://\(trimmed)")
        var ordered = [plaintext]
        if let secure = plaintext.replacing(scheme: "https") {
            ordered.insert(secure, at: plaintext.isLocalNetworkHost ? 1 : 0)
        }
        // Nothing but a local-looking host was typed: also try the port RomM
        // publishes by default, which is where a stock install answers.
        if plaintext.url.port == nil, plaintext.isLocalNetworkHost,
           let container = plaintext.replacing(scheme: "http", port: defaultContainerPort) {
            ordered.append(container)
        }

        var seen = Set<ServerOrigin>()
        return ordered.filter { seen.insert($0).inserted }
    }

    private func replacing(scheme: String, port: Int? = nil) -> ServerOrigin? {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.scheme = scheme
        if let port { components.port = port }
        guard let string = components.url?.absoluteString else { return nil }
        return try? ServerOrigin(string)
    }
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
