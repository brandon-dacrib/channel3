import EmulatorKit
import SwiftUI

@main
struct Romm5iOSApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    Section("RomM") {
                        Label("iPhone and iPad client", systemImage: "iphone.gen3")
                        Text("This target shares RomM domain, API, and libretro runtime components with tvOS.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Section("Bundled cores") {
                        HStack {
                            Label("Gambatte", systemImage: "gamecontroller.fill")
                            Spacer()
                            Text(BundledLibretroCore.gambatte.isAvailable() ? "Bundled" : "Unavailable")
                                .foregroundStyle(BundledLibretroCore.gambatte.isAvailable() ? .green : .secondary)
                        }
                        Text("Game Boy and Game Boy Color")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("romm5")
            }
        }
    }
}
