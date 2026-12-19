import Foundation
import SwiftData

@Model
final class CatchPhoto {
    var id: UUID = UUID()
    var imageFileName: String = ""
    var thumbnailFileName: String = ""
    var caption: String = ""
    var species: String = ""
    var weightKg: Double = 0
    var capturedAt: Date = Date()

    /// External-storage binary payloads enable native iCloud CloudKit CKAsset sync
    /// and automatic peer-to-peer photo sync across iPhone & iPad.
    @Attribute(.externalStorage) var imageData: Data? = nil
    @Attribute(.externalStorage) var thumbnailData: Data? = nil

    var trip: FishingTrip? = nil

    init(
        id: UUID = UUID(),
        imageFileName: String = "",
        thumbnailFileName: String = "",
        caption: String = "",
        species: String = "",
        weightKg: Double = 0,
        capturedAt: Date = Date(),
        imageData: Data? = nil,
        thumbnailData: Data? = nil,
        trip: FishingTrip? = nil
    ) {
        self.id = id
        self.imageFileName = imageFileName
        self.thumbnailFileName = thumbnailFileName
        self.caption = caption
        self.species = species
        self.weightKg = weightKg
        self.capturedAt = capturedAt
        self.imageData = imageData
        self.thumbnailData = thumbnailData
        self.trip = trip
    }
}
