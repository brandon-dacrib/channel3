import CoreImage
import Romm5API
import SwiftUI

struct ServerConnectionView: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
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
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.055, green: 0.045, blue: 0.09), .black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 38) {
                        header
                        serverCard
                        pairingCard
                            .id("pairing-section")
                        securityNote
                        NavigationLink("Privacy & Legal") { LegalView() }
                            .accessibilityIdentifier("connection-privacy-legal")
                    }
                    .padding(.horizontal, 90)
                    .padding(.vertical, 58)
                }
                .onChange(of: isWaitingForApproval) { _, waiting in
                    guard waiting else { return }
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo("pairing-section", anchor: .top)
                    }
                }
            }
        }
        .navigationTitle("RomM Connection")
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { focusedField = initialFocus }
        .onChange(of: connection.connectedHeartbeat != nil) { _, connected in
            if connected, !connection.isPaired { focusedField = .pair }
        }
        .task { await connection.discoverIfNeeded() }
    }

    private var header: some View {
        HStack(spacing: 22) {
            Image("RommIsotipo")
                .resizable()
                .scaledToFit()
                .frame(width: 86, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
                .accessibilityIdentifier("romm-server-address")

            Text("An address or IP alone is enough — this app tries plain HTTP and HTTPS, and the RomM container's default port 8080. Type http:// or https:// to use exactly one.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("romm-server-address-hint")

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
                        Button("Disconnect Device", role: .destructive) {
                            connection.disconnectDevice()
                            focusedField = .pair
                        }
                        .focused($focusedField, equals: .disconnect)
                        .accessibilityIdentifier("disconnect-romm-device")
                    }
                    .accessibilityIdentifier("romm-pairing-success")
                case let .failed(message):
                    VStack(alignment: .leading, spacing: 18) {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        Button("Try Pairing Again") { connection.beginPairing() }
                            .focused($focusedField, equals: .restart)
                            .accessibilityIdentifier("restart-romm-pairing")
                    }
                }
            }
            .padding(34)
            .background(.purple.opacity(0.13), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(.purple.opacity(0.28), lineWidth: 1)
            }
        }
    }

    private func pairingCode(_ authorization: RomMDeviceAuthorization, expiresAt: Date) -> some View {
        HStack(alignment: .center, spacing: 50) {
            QRCodeView(value: authorization.verificationURLComplete.absoluteString)
                .frame(width: 300, height: 300)
                .padding(18)
                .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(alignment: .leading, spacing: 18) {
                Text("Scan to approve in RomM")
                    .font(.title2.bold())
                Text(authorization.userCode)
                    .font(.system(size: 58, weight: .bold, design: .monospaced))
                    .tracking(5)
                    .accessibilityIdentifier("romm-pairing-code")
                Text(authorization.verificationURL.host ?? authorization.verificationURL.absoluteString)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = max(0, Int(expiresAt.timeIntervalSince(context.date)))
                    Text("Waiting for approval • \(seconds / 60):\(String(format: "%02d", seconds % 60)) remaining")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 18) {
                    Button("New Code") { connection.beginPairing() }
                        .focused($focusedField, equals: .restart)
                    Button("Cancel", role: .cancel) { connection.cancelPairing() }
                        .focused($focusedField, equals: .cancel)
                }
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
                .accessibilityIdentifier("romm-discovery-progress")
        case .checking:
            progressRow("Checking RomM…")
                .accessibilityIdentifier("romm-connection-checking")
        case let .connected(heartbeat):
            Label("Connected to RomM \(heartbeat.version)", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.headline)
                .accessibilityIdentifier("romm-connection-success")
        case let .failed(message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .accessibilityIdentifier("romm-connection-error")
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
        if connection.connectedHeartbeat != nil, !connection.isPaired { return .pair }
        return connection.serverAddress.isEmpty ? .address : .connect
    }

    private var isWaitingForApproval: Bool {
        if case .waiting = connection.pairingState { return true }
        return false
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
