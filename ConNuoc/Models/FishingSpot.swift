import Foundation
import SwiftData
import CoreLocation

enum SpotTerrainType: String, CaseIterable, Identifiable, Codable {
    case fishCage = "Bè nuôi"
    case rockyCliff = "Ghềnh đá"
    case coralReef = "Rạn san hô"
    case bayChannel = "Luồng / Cửa vịnh"
    case sandyBeach = "Bãi cát / Bãi bồi"
    case offshore = "Ngoài khơi / Hòn đảo"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .fishCage: return "square.grid.2x2.fill"
        case .rockyCliff: return "mountain.2.fill"
        case .coralReef: return "water.waves"
        case .bayChannel: return "arrow.triangle.branch"
        case .sandyBeach: return "sun.horizon.fill"
        case .offshore: return "sailboat.fill"
        }
    }

    var chromeIcon: ChromeIcon {
        switch self {
        case .fishCage: return .anchor
        case .rockyCliff: return .mountain
        case .coralReef: return .waves
        case .bayChannel: return .compass
        case .sandyBeach: return .mapPin
        case .offshore: return .sailboat
        }
    }
}

@Model
final class FishingSpot {
    var id: UUID = UUID()
    var name: String = ""
    var latitude: Double = 12.8685
    var longitude: Double = 109.4152
    var terrainRaw: String = SpotTerrainType.fishCage.rawValue
    var depthNote: String = ""
    var notes: String = ""
    var isFavorite: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var location: FishingLocation? = nil

    @Relationship(deleteRule: .nullify, inverse: \FishingTrip.spot)
    var trips: [FishingTrip]? = []

    init(
        id: UUID = UUID(),
        name: String,
        latitude: Double,
        longitude: Double,
        terrain: SpotTerrainType = .fishCage,
        depthNote: String = "",
        notes: String = "",
        isFavorite: Bool = false,
        location: FishingLocation? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.terrainRaw = terrain.rawValue
        self.depthNote = depthNote
        self.notes = notes
        self.isFavorite = isFavorite
        self.location = location
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var tripList: [FishingTrip] {
        trips ?? []
    }

    var terrain: SpotTerrainType {
        get { SpotTerrainType(rawValue: terrainRaw) ?? .fishCage }
        set { terrainRaw = newValue.rawValue }
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var formattedCoordinates: String {
        String(format: "%.5f°N, %.5f°E", latitude, longitude)
    }
}
