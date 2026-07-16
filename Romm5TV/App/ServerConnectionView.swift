import SwiftUI

struct ServerConnectionView: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case address
        case connect
        case discover
        case forget
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 34) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Connect to RomM")
                    .font(.largeTitle.bold())
                Text("Enter the address you use to open RomM in a browser.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            TextField("https://romm.example.com", text: $connection.serverAddress)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focusedField, equals: .address)
                .accessibilityIdentifier("romm-server-address")

            HStack(spacing: 24) {
                Button {
                    Task { await connection.connect() }
                } label: {
                    Label("Test Connection", systemImage: "network")
                        .font(.title3.bold())
                        .padding(.horizontal, 26)
                        .padding(.vertical, 14)
                }
                .disabled(isBusy)
                .focused($focusedField, equals: .connect)
                .accessibilityIdentifier("test-romm-connection")

                if connection.connectedHeartbeat == nil {
                    Button {
                        Task { await connection.discover() }
                    } label: {
                        Label("Find Automatically", systemImage: "dot.radiowaves.left.and.right")
                    }
                    .disabled(isBusy)
                    .focused($focusedField, equals: .discover)
                    .accessibilityIdentifier("discover-romm-server")
                }

                if connection.connectedHeartbeat != nil {
                    Button("Forget Server", role: .destructive) {
                        connection.forgetServer()
                        focusedField = .address
                    }
                    .focused($focusedField, equals: .forget)
                    .accessibilityIdentifier("forget-romm-server")
                }
            }

            statusView

            Spacer()

            Text("HTTPS is recommended. Local HTTP servers are supported for development and home networks.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(80)
        .navigationTitle("RomM Server")
        .onAppear { focusedField = connection.serverAddress.isEmpty ? .address : .connect }
        .task { await connection.discoverIfNeeded() }
    }

    private var isBusy: Bool {
        switch connection.state {
        case .discovering, .checking: true
        default: false
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch connection.state {
        case .idle:
            Label(
                connection.hasAttemptedDiscovery
                    ? "No RomM server found automatically. Enter its address to continue."
                    : "No server connected",
                systemImage: "circle.dashed"
            )
                .foregroundStyle(.secondary)
        case .discovering:
            HStack(spacing: 18) {
                ProgressView()
                Text("Looking for a host named romm on your network…")
            }
            .accessibilityIdentifier("romm-discovery-progress")
        case .checking:
            HStack(spacing: 18) {
                ProgressView()
                Text("Checking /api/heartbeat…")
            }
            .accessibilityIdentifier("romm-connection-checking")
        case let .connected(heartbeat):
            VStack(alignment: .leading, spacing: 8) {
                Label("Connected to RomM \(heartbeat.version)", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.title3.bold())
                Text(heartbeat.setupRequired
                     ? "Finish the RomM setup wizard before pairing this Apple TV."
                     : "Server verified. Device pairing is the next step.")
                    .foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("romm-connection-success")
        case let .failed(message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .accessibilityIdentifier("romm-connection-error")
        }
    }
}
