import Foundation
import SwiftData
import CoreLocation

@Model
final class FishingLocation {
    var id: UUID
    var name: String
    var province: String
    var summary: String
    var latitude: Double
    var longitude: Double
    /// Offshore sea coordinate used for Open-Meteo Marine grid queries so coastal bays never return null wave data.
    var marineLatitude: Double
    var marineLongitude: Double
    /// Tide phase offset in minutes relative to Phú Yên - Khánh Hòa baseline (Vũng Rô = 0).
    var tidePhaseOffsetMinutes: Int
    /// Typical maximum spring tide amplitude (meters) for this bay.
    var tideAmplitudeScale: Double
    var targetSpeciesRaw: String
    var isDefault: Bool
    var sortOrder: Int
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \FishingSpot.location)
    var spots: [FishingSpot] = []

    @Relationship(deleteRule: .nullify, inverse: \FishingTrip.location)
    var trips: [FishingTrip] = []

    init(
        id: UUID = UUID(),
        name: String,
        province: String,
        summary: String,
        latitude: Double,
        longitude: Double,
        marineLatitude: Double? = nil,
        marineLongitude: Double? = nil,
        tidePhaseOffsetMinutes: Int = 0,
        tideAmplitudeScale: Double = 1.0,
        targetSpecies: [String] = [],
        isDefault: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.province = province
        self.summary = summary
        self.latitude = latitude
        self.longitude = longitude
        self.marineLatitude = marineLatitude ?? latitude
        self.marineLongitude = marineLongitude ?? (longitude + 0.03)
        self.tidePhaseOffsetMinutes = tidePhaseOffsetMinutes
        self.tideAmplitudeScale = tideAmplitudeScale
        self.targetSpeciesRaw = targetSpecies.joined(separator: ",")
        self.isDefault = isDefault
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var targetSpecies: [String] {
        get {
            targetSpeciesRaw
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            targetSpeciesRaw = newValue.joined(separator: ",")
        }
    }

    var formattedCoordinates: String {
        String(format: "%.4f°N, %.4f°E", latitude, longitude)
    }
}
