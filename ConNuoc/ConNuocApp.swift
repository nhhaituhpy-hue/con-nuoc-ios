import SwiftUI
import SwiftData

@main
struct ConNuocApp: App {
    let sharedModelContainer: ModelContainer
    let isICloudSyncActive: Bool

    init() {
        let schema = Schema([
            FishingLocation.self,
            FishingSpot.self,
            FishingTrip.self,
            CatchPhoto.self
        ])

        // Native iCloud CloudKit auto-sync activates automatically when signed with a Paid Apple Developer
        // / App Store profile and the user is signed into iCloud on the same Apple ID.
        // When sideloaded with a Free Apple ID (where Apple strips CloudKit entitlements),
        // `ubiquityIdentityToken` safely returns nil and the app uses local SwiftData + Auto Peer Sync without crashing.
        let iCloudAvailable = FileManager.default.ubiquityIdentityToken != nil

        if iCloudAvailable {
            let cloudConfig = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .automatic
            )
            if let cloudContainer = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
                self.sharedModelContainer = cloudContainer
                self.isICloudSyncActive = true
                return
            }
        }

        let localConfig = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )

        if let container = try? ModelContainer(for: schema, configurations: [localConfig]) {
            self.sharedModelContainer = container
            self.isICloudSyncActive = false
        } else {
            // Safe App Store fallback: never crash on store migration/corruption
            let memoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            self.sharedModelContainer = (try? ModelContainer(for: schema, configurations: [memoryConfig]))
                ?? {
                    preconditionFailure("Unable to allocate SwiftData container")
                }()
            self.isICloudSyncActive = false
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView(isICloudSyncActive: isICloudSyncActive)
                .environment(\.locale, Locale(identifier: "vi_VN"))
        }
        .modelContainer(sharedModelContainer)
    }
}
