import Foundation
import SwiftData
import CoreLocation

enum WaterClarity: String, CaseIterable, Identifiable, Codable {
    case crystal = "Nước trong"
    case slightlyMurky = "Hơi đục nhẹ"
    case murky = "Nước đục"
    case choppy = "Sóng lớn / Đục"

    var id: String { rawValue }
}

@Model
final class FishingTrip {
    var id: UUID = UUID()
    var title: String = ""
    var startDate: Date = Date()
    var endDate: Date = Date()
    var locationName: String = "Vũng Rô"
    var spotName: String = ""
    var latitude: Double = 12.8685
    var longitude: Double = 109.4152
    var notes: String = ""
    var baitUsed: String = ""
    var speciesRaw: String = ""
    var catchCount: Int = 0
    var totalWeightKg: Double = 0
    var rating: Int = 4
    var waterClarityRaw: String = WaterClarity.crystal.rawValue
    var lunarDateSnapshot: String = ""
    var tideCategorySnapshot: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var location: FishingLocation? = nil
    var spot: FishingSpot? = nil

    @Relationship(deleteRule: .cascade, inverse: \CatchPhoto.trip)
    var photos: [CatchPhoto]? = []

    init(
        id: UUID = UUID(),
        title: String,
        startDate: Date,
        endDate: Date,
        locationName: String,
        spotName: String = "",
        latitude: Double,
        longitude: Double,
        notes: String = "",
        baitUsed: String = "",
        species: [String] = [],
        catchCount: Int = 0,
        totalWeightKg: Double = 0,
        rating: Int = 4,
        waterClarity: WaterClarity = .crystal,
        lunarDateSnapshot: String = "",
        tideCategorySnapshot: String = "",
        location: FishingLocation? = nil,
        spot: FishingSpot? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.locationName = locationName
        self.spotName = spotName
        self.latitude = latitude
        self.longitude = longitude
        self.notes = notes
        self.baitUsed = baitUsed
        self.speciesRaw = species.joined(separator: ",")
        self.catchCount = catchCount
        self.totalWeightKg = totalWeightKg
        self.rating = rating
        self.waterClarityRaw = waterClarity.rawValue
        self.lunarDateSnapshot = lunarDateSnapshot
        self.tideCategorySnapshot = tideCategorySnapshot
        self.location = location
        self.spot = spot
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var photoList: [CatchPhoto] {
        photos ?? []
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var species: [String] {
        get {
            speciesRaw
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            speciesRaw = newValue.joined(separator: ",")
        }
    }

    var waterClarity: WaterClarity {
        get { WaterClarity(rawValue: waterClarityRaw) ?? .crystal }
        set { waterClarityRaw = newValue.rawValue }
    }

    var sortedPhotos: [CatchPhoto] {
        (photos ?? []).sorted { $0.capturedAt < $1.capturedAt }
    }

    var durationText: String {
        let interval = max(0, endDate.timeIntervalSince(startDate))
        let totalMinutes = Int(interval / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 && minutes > 0 {
            return "\(hours)g \(minutes)p"
        } else if hours > 0 {
            return "\(hours) giờ"
        } else {
            return "\(minutes) phút"
        }
    }

    var timeRangeText: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "\(f.string(from: startDate))–\(f.string(from: endDate))"
    }

    var formattedCoordinates: String {
        String(format: "%.5f°N, %.5f°E", latitude, longitude)
    }

    var catchSummaryText: String {
        var parts: [String] = []
        if catchCount > 0 {
            parts.append("\(catchCount) con")
        }
        if totalWeightKg > 0 {
            parts.append(String(format: "%.1f kg", totalWeightKg))
        }
        if let firstSpecies = species.first {
            parts.append(firstSpecies)
        }
        return parts.isEmpty ? "Chưa ghi kết quả" : parts.joined(separator: " • ")
    }
}
