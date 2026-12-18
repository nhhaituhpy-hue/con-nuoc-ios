import Foundation
import SwiftData

@Model
final class CatchPhoto {
    var id: UUID
    var imageFileName: String
    var thumbnailFileName: String
    var caption: String
    var species: String
    var weightKg: Double
    var capturedAt: Date

    var trip: FishingTrip?

    init(
        id: UUID = UUID(),
        imageFileName: String,
        thumbnailFileName: String,
        caption: String = "",
        species: String = "",
        weightKg: Double = 0,
        capturedAt: Date = Date(),
        trip: FishingTrip? = nil
    ) {
        self.id = id
        self.imageFileName = imageFileName
        self.thumbnailFileName = thumbnailFileName
        self.caption = caption
        self.species = species
        self.weightKg = weightKg
        self.capturedAt = capturedAt
        self.trip = trip
    }
}
