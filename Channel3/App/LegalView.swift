import SwiftUI

/// All text is local so notices remain available without pairing or a browser.
struct LegalView: View {
    @ObservedObject private var analytics = Analytics.shared
    @FocusState private var focusedItem: String?
    private let documents = LegalDocument.bundled()

    var body: some View {
        List {
            Section("Privacy") {
                Toggle("Share anonymous usage", isOn: $analytics.isEnabled)
                    .tint(BrandPalette.accent)
                    .accessibilityIdentifier("share-anonymous-usage")
                    .focused($focusedItem, equals: "sharing")
                Text("Off by default. If enabled, Aptabase receives app activity, emulator identifiers, coarse error outcomes, and device/OS context. No game titles, server addresses, or credentials are included. Turning this off stops new events; events already queued may finish sending.")
                    .font(.callout)
                documentLink("PRIVACY.md", title: "Privacy information")
            }
            Section("Source & acknowledgements") {
                Text("Channel 3 is an independent client, not an official or endorsed RomM app. The app is AGPL-3.0-only; bundled components have their own licenses.")
                documentLink("SOURCE_PROVENANCE.txt", title: "Source revision for this build")
                documentLink("THIRD_PARTY_NOTICES.md", title: "Third-party acknowledgements")
                Text("Source repository: https://github.com/brandon-dacrib/channel3\nSource for this build: \(sourceReleaseURL)\nPublication is being prepared. Match the build number and source revision above when requesting source.")
                    .font(.callout)
            }
            Section("Bundled license texts & manifests") {
                ForEach(documents.filter { !["PRIVACY.md", "SOURCE_PROVENANCE.txt", "THIRD_PARTY_NOTICES.md"].contains($0.id) }) { document in
                    NavigationLink(document.id) { LegalTextView(document: document) }
                }
            }
        }
        .navigationTitle("Privacy & Legal")
        .onAppear { focusedItem = "sharing" }
    }

    private var sourceReleaseURL: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        return "https://github.com/brandon-dacrib/channel3/releases/tag/tvos-\(version)-build.\(build)"
    }

    @ViewBuilder private func documentLink(_ path: String, title: String) -> some View {
        if let document = documents.first(where: { $0.id == path }) {
            NavigationLink(title) { LegalTextView(document: document) }
                .accessibilityIdentifier("legal-document-\(path)")
        } else {
            Text("\(title) is missing from this build.")
        }
    }
}

struct LegalDocument: Identifiable {
    let id: String
    let url: URL

    var text: String {
        guard let data = try? Data(contentsOf: url) else {
            return "This notice could not be read. Please report the filename and app build."
        }
        if data.isEmpty { return "The upstream source supplies an empty file at this path." }
        return String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? String(decoding: data, as: UTF8.self)
    }

    static func bundled(in bundle: Bundle = .main) -> [LegalDocument] {
        guard let root = bundle.resourceURL?.appendingPathComponent("Legal"),
              let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) else { return [] }
        return files.compactMap { item -> LegalDocument? in
            guard let url = item as? URL,
                  (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                  url.lastPathComponent != "SHA256SUMS" else { return nil }
            return LegalDocument(id: String(url.path.dropFirst(root.path.count + 1)), url: url)
        }.sorted { $0.id < $1.id }
    }
}

private struct LegalTextView: View {
    let document: LegalDocument

    var body: some View {
        // Focusable paragraphs let the Siri Remote reach the end of long licenses.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                ForEach(Array(document.text.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .focusable()
                }
            }
            .padding(70)
        }
        .navigationTitle(document.id)
    }

}
