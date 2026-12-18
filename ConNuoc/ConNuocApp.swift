import SwiftUI
import SwiftData

@main
struct ConNuocApp: App {
    let sharedModelContainer: ModelContainer

    init() {
        let schema = Schema([
            FishingLocation.self,
            FishingSpot.self,
            FishingTrip.self,
            CatchPhoto.self
        ])
        let persistentConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        if let container = try? ModelContainer(for: schema, configurations: [persistentConfig]) {
            self.sharedModelContainer = container
        } else {
            // Safe App Store fallback: never crash with fatalError() on store migration/corruption
            let memoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            self.sharedModelContainer = (try? ModelContainer(for: schema, configurations: [memoryConfig]))
                ?? {
                    preconditionFailure("Unable to allocate SwiftData container")
                }()
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(\.locale, Locale(identifier: "vi_VN"))
        }
        .modelContainer(sharedModelContainer)
    }
}
