import Romm5Domain
import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var connection: ServerConnectionCoordinator
    @State private var showingGame = false
    @State private var showingSameBoy = false
    @State private var showingSnes9x = false
    @State private var showingControllerSettings = false
    @State private var showingServerConnection = false
    private let game = GameLibrary.fixture

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 40) {
                HStack(spacing: 20) {
                    Image("RommIsotipo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 88, height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .accessibilityLabel("RomM isotipo")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("romm5")
                            .font(.largeTitle.bold())
                        Text("Apple TV emulator prototype")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    showingServerConnection = true
                } label: {
                    HStack(spacing: 24) {
                        Image(systemName: connection.connectedHeartbeat == nil ? "network" : "checkmark.icloud.fill")
                            .font(.system(size: 52))
                        VStack(alignment: .leading, spacing: 4) {
                            if let heartbeat = connection.connectedHeartbeat {
                                Text("RomM \(heartbeat.version) connected")
                                    .font(.title2.bold())
                                Text(heartbeat.origin.description)
                                    .font(.body)
                            } else {
                                Text("Connect to RomM")
                                    .font(.title2.bold())
                                Text("Verify your RomM 5 server")
                                    .font(.body)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .padding(28)
                    .frame(maxWidth: 820, alignment: .leading)
                    .background(.purple.opacity(0.22), in: RoundedRectangle(cornerRadius: 24))
                }
                .accessibilityIdentifier("connect-romm-server")

                Button {
                    showingGame = true
                } label: {
                    HStack(spacing: 24) {
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 56))
                        VStack(alignment: .leading) {
                            Text(game.title)
                                .font(.title2.bold())
                            Text(game.subtitle)
                                .font(.body)
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                    }
                    .padding(28)
                    .frame(maxWidth: 820, alignment: .leading)
                    .background(.blue.opacity(0.18), in: RoundedRectangle(cornerRadius: 24))
                }
                .accessibilityIdentifier("test-cartridge")

                Button {
                    showingSameBoy = true
                } label: {
                    HStack(spacing: 24) {
                        Image(systemName: "opticaldisc.fill")
                            .font(.system(size: 56))
                        VStack(alignment: .leading) {
                            Text("Local Game Boy ROM")
                                .font(.title2.bold())
                            Text("SameBoy • your own local .gb/.gbc file")
                                .font(.body)
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                    }
                    .padding(28)
                    .frame(maxWidth: 820, alignment: .leading)
                    .background(.green.opacity(0.18), in: RoundedRectangle(cornerRadius: 24))
                }
                .accessibilityIdentifier("sameboy-game")

                Button {
                    showingSnes9x = true
                } label: {
                    HStack(spacing: 24) {
                        Image(systemName: "tv.inset.filled")
                            .font(.system(size: 56))
                        VStack(alignment: .leading) {
                            Text("Local Super Nintendo ROM")
                                .font(.title2.bold())
                            Text("Snes9x • local-test only")
                                .font(.body)
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                    }
                    .padding(28)
                    .frame(maxWidth: 820, alignment: .leading)
                    .background(.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 24))
                }
                .accessibilityIdentifier("snes9x-game")

                Button {
                    showingControllerSettings = true
                } label: {
                    Label("Controller Mapping", systemImage: "gamecontroller.fill")
                        .font(.title3.bold())
                        .padding(.horizontal, 28)
                        .padding(.vertical, 18)
                }
                .buttonStyle(.bordered)

                Text("Use a connected controller to exercise the core. Gameplay opens full screen; the public-domain fixture proves the app-to-core rendering path without shipping copyrighted ROM content.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 780, alignment: .leading)

                Text("RomM isotipo • AGPL-3.0 • Third-party notices included with this app")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                .padding(80)
            }
            .fullScreenCover(isPresented: $showingGame) {
                GameView()
            }
            .fullScreenCover(isPresented: $showingSameBoy) {
                SameBoyGameView()
            }
            .fullScreenCover(isPresented: $showingSnes9x) {
                Snes9xGameView()
            }
            .navigationDestination(isPresented: $showingControllerSettings) {
                ControllerSettingsView()
            }
            .navigationDestination(isPresented: $showingServerConnection) {
                ServerConnectionView()
            }
        }
    }
}
