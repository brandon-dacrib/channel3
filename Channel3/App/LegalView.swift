import SwiftUI

/// All text is local so notices remain available without pairing or a browser.
///
/// Drawn with the library's own background and card rows rather than a stock
/// tvOS `List`: the list's section headers and title came out dark grey on
/// dark grey, and its focused row flipped to a white plate, which made the
/// one screen App Review reads the least legible in the app.
struct LegalView: View {
    @ObservedObject private var analytics = Analytics.shared
    @FocusState private var focusedItem: String?
    private let documents = LegalDocument.bundled()

    var body: some View {
        ZStack {
            BrandPageBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Privacy & Legal")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                        Text("Usage sharing, privacy, licenses, and source code")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }

                    sectionTitle("Privacy")
                    Toggle(isOn: $analytics.isEnabled) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Share anonymous usage").font(.title3.bold())
                            Text("Off by default. If enabled, Aptabase receives app activity, emulator identifiers, coarse error outcomes, and device/OS context. No game titles, server addresses, or credentials are included. Turning this off stops new events; events already queued may finish sending.")
                                .font(.subheadline)
                                .opacity(0.7)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                    }
                    .accessibilityIdentifier("share-anonymous-usage")
                    .focused($focusedItem, equals: "sharing")
                    documentLink("PRIVACY.md", title: "Privacy information", icon: "hand.raised.fill")

                    sectionTitle("Source & acknowledgements")
                    note("Channel 3 is an independent client, not an official or endorsed RomM app. The app is AGPL-3.0-only; bundled components have their own licenses.")
                    documentLink("SOURCE_PROVENANCE.txt", title: "Source revision for this build", icon: "number")
                    documentLink("THIRD_PARTY_NOTICES.md", title: "Third-party acknowledgements", icon: "shippingbox.fill")
                    note("Source repository: https://github.com/brandon-dacrib/channel3\nSource for this build: \(sourceReleaseURL)\nPublication is being prepared. Match the build number and source revision above when requesting source.")

                    sectionTitle("Bundled license texts & manifests")
                    ForEach(documents.filter { !["PRIVACY.md", "SOURCE_PROVENANCE.txt", "THIRD_PARTY_NOTICES.md"].contains($0.id) }) { document in
                        documentLink(document.id, title: document.id, icon: "doc.text")
                    }
                }
                .padding(.horizontal, 58)
                .padding(.vertical, 50)
            }
        }
        .navigationTitle("")
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { focusedItem = "sharing" }
    }

    private var sourceReleaseURL: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        return "https://github.com/brandon-dacrib/channel3/releases/tag/tvos-\(version)-build.\(build)"
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.title2.bold())
            .padding(.top, 10)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func documentLink(_ path: String, title: String, icon: String) -> some View {
        if let document = documents.first(where: { $0.id == path }) {
            NavigationLink {
                LegalTextView(document: document)
            } label: {
                HStack(spacing: 20) {
                    Image(systemName: icon)
                        .font(.system(size: 24))
                        .frame(width: 52, height: 52)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .focusRing(cornerRadius: 20)
            }
            .buttonStyle(CardFocusStyle(scale: 1.02))
            .raisedWhenFocused()
            .accessibilityIdentifier("legal-document-\(path)")
        } else {
            note("\(title) is missing from this build.")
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
        ZStack {
            BrandPageBackground()
            // Focusable paragraphs let the Siri Remote reach the end of long licenses.
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    Text(document.id)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .padding(.bottom, 10)
                    ForEach(Array(document.text.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, paragraph in
                        Text(paragraph)
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .focusable()
                    }
                }
                .padding(70)
            }
        }
        .navigationTitle("")
        .toolbar(.hidden, for: .navigationBar)
    }
}
