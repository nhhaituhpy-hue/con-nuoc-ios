import SwiftUI
import SwiftData

@main
struct ConNuocApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            FishingLocation.self,
            FishingSpot.self,
            FishingTrip.self,
            CatchPhoto.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Không thể khởi tạo cơ sở dữ liệu SwiftData: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(\.locale, Locale(identifier: "vi_VN"))
        }
        .modelContainer(sharedModelContainer)
    }
}
