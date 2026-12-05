import CoreImage
import Channel3API
import SwiftUI

struct ServerConnectionView: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case address
        case connect
        case discover
        case pair
        case restart
        case cancel
        case forget
        case disconnect
        case openLibrary
    }

    var body: some View {
        ZStack {
            BrandPalette.background
                .ignoresSafeArea()

            // While a code is live the form gets out of the way: the QR and
            // code are what the person across the room needs to see, centred
            // and large, with Cancel the only thing under focus. Scrolling the
            // form to the pairing card was tried first and lost to the focus
            // engine — Start Pairing vanishes when pressed, focus fell back to
            // the top of the form, and the scroll followed it.
            if isPairingInProgress {
                pairingScreen
                    .transition(.opacity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 38) {
                        header
                        serverCard
                        pairingCard
                        securityNote
                        NavigationLink("Privacy & Legal") { LegalView() }
                            .accessibilityIdentifier("connection-privacy-legal")
                    }
                    .padding(.horizontal, 90)
                    .padding(.vertical, 58)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isPairingInProgress)
        .navigationTitle("RomM Connection")
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { focusedField = initialFocus }
        .onChange(of: isWaitingForApproval) { _, waiting in
            guard waiting else { return }
            // The Cancel button is created by this same update; ask for its
            // focus once it exists.
            Task { @MainActor in
                await Task.yield()
                focusedField = .cancel
            }
        }
        .onChange(of: connection.isPaired) { _, paired in
            guard paired else { return }
            // Pairing just finished. The pairing screen's Cancel button is
            // gone, and the nearest survivor would be the destructive
            // Disconnect Device; put focus on the way into the library.
            Task { @MainActor in
                await Task.yield()
                focusedField = .openLibrary
            }
        }
        .onChange(of: connection.connectedHeartbeat != nil) { _, connected in
            if connected, !connection.isPaired { focusedField = .pair }
        }
        .task { await connection.discoverIfNeeded() }
    }

    private var header: some View {
        HStack(spacing: 22) {
            Image("Channel3Mark")
                .resizable()
                .scaledToFit()
                .frame(width: 86, height: 86)
            VStack(alignment: .leading, spacing: 5) {
                Text("Connect to your library")
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                Text("Find RomM, then approve this Apple TV from a phone or computer.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var serverCard: some View {
        VStack(alignment: .leading, spacing: 24) {
            Label("Server", systemImage: "server.rack")
                .font(.title2.bold())

            TextField("192.168.1.10:8080", text: $connection.serverAddress)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focusedField, equals: .address)
                .accessibilityIdentifier("channel3-server-address")

            Text("An address or IP alone is enough — this app tries plain HTTP and HTTPS, and the RomM container's default port 8080. Type http:// or https:// to use exactly one.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("channel3-server-address-hint")

            HStack(spacing: 20) {
                Button {
                    Task { await connection.connect() }
                } label: {
                    Label("Test Connection", systemImage: "network")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                }
                .disabled(isBusy)
                .focused($focusedField, equals: .connect)
                .accessibilityIdentifier("test-romm-connection")

                Button {
                    Task { await connection.discover() }
                } label: {
                    Label("Find Automatically", systemImage: "dot.radiowaves.left.and.right")
                }
                .disabled(isBusy)
                .focused($focusedField, equals: .discover)
                .accessibilityIdentifier("discover-romm-server")

                Spacer()

                if connection.connectedHeartbeat != nil {
                    Button("Forget Server", role: .destructive) {
                        connection.forgetServer()
                        focusedField = .address
                    }
                    .focused($focusedField, equals: .forget)
                    .accessibilityIdentifier("forget-romm-server")
                }
            }

            connectionStatus
        }
        .padding(34)
        .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.09), lineWidth: 1)
        }
    }

    @ViewBuilder
    private var pairingCard: some View {
        if connection.connectedHeartbeat != nil {
            VStack(alignment: .leading, spacing: 26) {
                Label("Apple TV pairing", systemImage: "appletv.fill")
                    .font(.title2.bold())

                switch connection.pairingState {
                case .unavailable:
                    Label("Finish the RomM setup wizard before pairing.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                case .ready:
                    HStack(spacing: 28) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Approve without typing your RomM password here.")
                                .font(.title3.bold())
                            Text("A short-lived code will appear. Scan it and sign in to RomM on another device.")
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            connection.beginPairing()
                        } label: {
                            Label("Start Pairing", systemImage: "qrcode")
                                .font(.title3.bold())
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                        }
                        .focused($focusedField, equals: .pair)
                        .accessibilityIdentifier("start-romm-pairing")
                    }
                case .starting:
                    progressRow("Requesting a secure pairing code…")
                case let .waiting(authorization, expiresAt):
                    pairingCode(authorization, expiresAt: expiresAt)
                case let .paired(snapshot):
                    HStack(spacing: 22) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Paired and ready")
                                .font(.title2.bold())
                            Text("Your token is stored in this Apple TV’s Keychain. \(snapshot.scopes.count) permissions approved.")
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Open Library") { dismiss() }
                            .focused($focusedField, equals: .openLibrary)
                            .accessibilityIdentifier("open-library-after-pairing")
                        Button("Disconnect Device", role: .destructive) {
                            connection.disconnectDevice()
                            focusedField = .pair
                        }
                        .focused($focusedField, equals: .disconnect)
                        .accessibilityIdentifier("disconnect-romm-device")
                    }
                    .accessibilityIdentifier("channel3-pairing-success")
                case let .failed(message):
                    VStack(alignment: .leading, spacing: 18) {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        // The same words as the button beside a live code:
                        // both ask RomM for a new one.
                        Button("New Code") { connection.beginPairing() }
                            .focused($focusedField, equals: .restart)
                            .accessibilityIdentifier("restart-romm-pairing")
                    }
                }
            }
            .padding(34)
            .background(BrandPalette.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(BrandPalette.accent.opacity(0.28), lineWidth: 1)
            }
        }
    }

    /// The full-screen pairing state: requesting a code, then showing it.
    private var pairingScreen: some View {
        VStack(spacing: 40) {
            VStack(spacing: 10) {
                Text("Approve this Apple TV")
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                Text("Scan the code with your phone, or open RomM on any device, sign in, and enter the code.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 980)
            }

            switch connection.pairingState {
            case let .waiting(authorization, expiresAt):
                pairingCode(authorization, expiresAt: expiresAt)
            default:
                progressRow("Requesting a secure pairing code…")
                    .font(.title3)
                    .frame(height: 420)
            }
        }
        .padding(.horizontal, 90)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pairingCode(_ authorization: RomMDeviceAuthorization, expiresAt: Date) -> some View {
        VStack(spacing: 36) {
            HStack(alignment: .center, spacing: 70) {
                QRCodeView(value: authorization.verificationURLComplete.absoluteString)
                    .frame(width: 360, height: 360)
                    .padding(22)
                    .background(.white, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .shadow(color: .black.opacity(0.45), radius: 30, y: 16)

                VStack(alignment: .leading, spacing: 16) {
                    Text("Your code")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text(authorization.userCode)
                        .font(.system(size: 84, weight: .bold, design: .monospaced))
                        .tracking(8)
                        .accessibilityIdentifier("channel3-pairing-code")
                    // RomM's approval page reads the code from the URL only; it
                    // has no field to type one into, so the address shown must
                    // already carry it (App Review, October 15, 2026).
                    Text("Scan the QR code, or open this address on a phone or computer and sign in to RomM:")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(authorization.verificationURLComplete.absoluteString)
                        .font(.title3.monospaced())
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("channel3-pairing-url")
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let seconds = max(0, Int(expiresAt.timeIntervalSince(context.date)))
                        Label(
                            "Waiting for approval • \(seconds / 60):\(String(format: "%02d", seconds % 60)) left",
                            systemImage: "hourglass"
                        )
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 24) {
                Button("Cancel", role: .cancel) { connection.cancelPairing() }
                    .focused($focusedField, equals: .cancel)
                    .accessibilityIdentifier("cancel-romm-pairing")
                Button("New Code") { connection.beginPairing() }
                    .focused($focusedField, equals: .restart)
                    .accessibilityIdentifier("new-romm-pairing-code")
            }
        }
    }

    @ViewBuilder
    private var connectionStatus: some View {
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
            progressRow("Looking for RomM on your network…")
                .accessibilityIdentifier("channel3-discovery-progress")
        case .checking:
            progressRow("Checking RomM…")
                .accessibilityIdentifier("channel3-connection-checking")
        case let .connected(heartbeat):
            Label("Connected to RomM \(heartbeat.version)", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.headline)
                .accessibilityIdentifier("channel3-connection-success")
        case let .failed(message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .accessibilityIdentifier("channel3-connection-error")
        }
    }

    private func progressRow(_ text: String) -> some View {
        HStack(spacing: 16) {
            ProgressView()
            Text(text)
        }
    }

    private var securityNote: some View {
        Label(
            "Your RomM password never enters this app. Pairing requests limited library, play-history, collection, and save-sync access, then stores the approved device token in Keychain.",
            systemImage: "lock.shield.fill"
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private var isBusy: Bool {
        switch connection.state {
        case .discovering, .checking: true
        default: false
        }
    }

    private var initialFocus: Field {
        if connection.isPaired { return .openLibrary }
        if connection.connectedHeartbeat != nil, !connection.isPaired { return .pair }
        return connection.serverAddress.isEmpty ? .address : .connect
    }

    private var isWaitingForApproval: Bool {
        if case .waiting = connection.pairingState { return true }
        return false
    }

    private var isPairingInProgress: Bool {
        switch connection.pairingState {
        case .starting, .waiting: true
        default: false
        }
    }
}

private struct QRCodeView: View {
    let value: String

    var body: some View {
        if let image = image {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .accessibilityLabel("Pairing QR code")
        } else {
            Image(systemName: "qrcode")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.black)
                .padding(40)
        }
    }

    private var image: UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(value.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
