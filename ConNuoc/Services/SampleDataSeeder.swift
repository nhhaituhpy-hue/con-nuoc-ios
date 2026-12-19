import Foundation
import SwiftData

@MainActor
enum SampleDataSeeder {
    // Fixed deterministic UUIDs so iPhone & iPad produce identical default IDs across iCloud / Peer Sync.
    static let vungRoID = UUID(uuidString: "11111111-1111-4111-8111-000000000001") ?? UUID()
    static let damMonID = UUID(uuidString: "11111111-1111-4111-8111-000000000002") ?? UUID()

    static let presetSpotIDs: [String: UUID] = [
        "Bè tôm hùm Vũng Rô": UUID(uuidString: "22222222-2222-4222-8222-000000000001") ?? UUID(),
        "Ghềnh đá Hòn Nưa – Đèo Cả": UUID(uuidString: "22222222-2222-4222-8222-000000000002") ?? UUID(),
        "Cửa vịnh Mũi Điện – Bãi Môn": UUID(uuidString: "22222222-2222-4222-8222-000000000003") ?? UUID(),
        "Bãi Rạn Đầm Môn": UUID(uuidString: "22222222-2222-4222-8222-000000000004") ?? UUID(),
        "Luồng Hòn Gốm – Cầu Cảng": UUID(uuidString: "22222222-2222-4222-8222-000000000005") ?? UUID(),
        "Rạn Hòn Ông – Mũi Đôi": UUID(uuidString: "22222222-2222-4222-8222-000000000006") ?? UUID()
    ]

    static func seedDefaultLocationsIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<FishingLocation>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else {
            deduplicateLocationsAndSpotsIfNeeded(context: context)
            return
        }

        let seedEpoch = Date(timeIntervalSince1970: 1_700_000_000)

        // 1. Vũng Rô (Phú Yên)
        let vungRo = FishingLocation(
            id: vungRoID,
            name: "Vũng Rô",
            province: "Phú Yên",
            summary: "Vịnh biển kín gió dưới chân Đèo Cả, dày đặc lồng bè nuôi tôm hùm – cá bớp, cực giàu cá dìa, cá mú, cá hồng.",
            latitude: 12.8685,
            longitude: 109.4152,
            marineLatitude: 12.8550,
            marineLongitude: 109.4550,
            tidePhaseOffsetMinutes: 0,
            tideAmplitudeScale: 1.0,
            targetSpecies: ["Cá dìa", "Cá dò", "Cá mú", "Cá bớp", "Cá hồng", "Cá nâu"],
            isDefault: true,
            sortOrder: 0,
            createdAt: seedEpoch,
            updatedAt: seedEpoch
        )

        // 2. Đầm Môn (Vạn Ninh, Khánh Hòa)
        let damMon = FishingLocation(
            id: damMonID,
            name: "Đầm Môn",
            province: "Vạn Ninh, Khánh Hòa",
            summary: "Vịnh bán đảo trong vắt thuộc vịnh Vân Phong, che chắn bởi bán đảo Hòn Gốm với nhiều bãi rạn san hô và hòn đảo hoang sơ.",
            latitude: 12.6628,
            longitude: 109.3897,
            marineLatitude: 12.6400,
            marineLongitude: 109.5200,
            tidePhaseOffsetMinutes: 0,
            tideAmplitudeScale: 1.0,
            targetSpecies: ["Cá mú", "Cá hồng", "Cá hường", "Cá sòng", "Mực lá", "Cá chẽm"],
            isDefault: true,
            sortOrder: 1,
            createdAt: seedEpoch,
            updatedAt: seedEpoch
        )

        context.insert(vungRo)
        context.insert(damMon)

        // Iconic real-coordinate fishing sub-spots ready for immediate GPS reference
        let presetSpots: [FishingSpot] = [
            FishingSpot(
                id: presetSpotIDs["Bè tôm hùm Vũng Rô"] ?? UUID(),
                name: "Bè tôm hùm Vũng Rô",
                latitude: 12.8668,
                longitude: 109.4135,
                terrain: .fishCage,
                depthNote: "Độ sâu 8–12m",
                notes: "Điểm vàng câu cá dìa, cá dò và cá nâu bằng mồi cơm trộn ruốc – rong biển. Nước kém hoặc nước đứng rất dễ giật.",
                isFavorite: true,
                location: vungRo,
                createdAt: seedEpoch,
                updatedAt: seedEpoch
            ),
            FishingSpot(
                id: presetSpotIDs["Ghềnh đá Hòn Nưa – Đèo Cả"] ?? UUID(),
                name: "Ghềnh đá Hòn Nưa – Đèo Cả",
                latitude: 12.8286,
                longitude: 109.3944,
                terrain: .rockyCliff,
                depthNote: "Độ sâu 10–18m",
                notes: "Con nước cường có dòng chảy xiết quanh chân ghềnh, thích hợp đánh lure hoặc câu ngâm săn cá bớp, cá hồng.",
                isFavorite: true,
                location: vungRo,
                createdAt: seedEpoch,
                updatedAt: seedEpoch
            ),
            FishingSpot(
                id: presetSpotIDs["Cửa vịnh Mũi Điện – Bãi Môn"] ?? UUID(),
                name: "Cửa vịnh Mũi Điện – Bãi Môn",
                latitude: 12.8952,
                longitude: 109.4578,
                terrain: .bayChannel,
                depthNote: "Độ sâu 12–20m",
                notes: "Luồng cá lớn đi vào vịnh vào sáng sớm lúc nước bắt đầu lên.",
                isFavorite: false,
                location: vungRo,
                createdAt: seedEpoch,
                updatedAt: seedEpoch
            ),
            FishingSpot(
                id: presetSpotIDs["Bãi Rạn Đầm Môn"] ?? UUID(),
                name: "Bãi Rạn Đầm Môn",
                latitude: 12.6584,
                longitude: 109.3962,
                terrain: .coralReef,
                depthNote: "Độ sâu 6–14m",
                notes: "Nước trong vắt, rạn san hô đẹp — cá mú, cá hường và mực lá ăn rất nhạy lúc bình minh.",
                isFavorite: true,
                location: damMon,
                createdAt: seedEpoch,
                updatedAt: seedEpoch
            ),
            FishingSpot(
                id: presetSpotIDs["Luồng Hòn Gốm – Cầu Cảng"] ?? UUID(),
                name: "Luồng Hòn Gốm – Cầu Cảng",
                latitude: 12.6745,
                longitude: 109.3782,
                terrain: .bayChannel,
                depthNote: "Độ sâu 9–15m",
                notes: "Đón nước lên đầu con nước cường để săn cá chẽm, cá sòng và cá hồng.",
                isFavorite: false,
                location: damMon,
                createdAt: seedEpoch,
                updatedAt: seedEpoch
            ),
            FishingSpot(
                id: presetSpotIDs["Rạn Hòn Ông – Mũi Đôi"] ?? UUID(),
                name: "Rạn Hòn Ông – Mũi Đôi",
                latitude: 12.6480,
                longitude: 109.4310,
                terrain: .offshore,
                depthNote: "Độ sâu 14–22m",
                notes: "Đi ghe ra đảo lúc biển êm; cần kiểm tra dự báo gió và sóng trước khi xuất phát.",
                isFavorite: true,
                location: damMon,
                createdAt: seedEpoch,
                updatedAt: seedEpoch
            )
        ]

        for spot in presetSpots {
            context.insert(spot)
        }

        try? context.save()
    }

    /// Safely merges any duplicate default locations or preset spots created on separate devices
    /// before their first iCloud or Peer-to-Peer sync, without losing any linked trips.
    static func deduplicateLocationsAndSpotsIfNeeded(context: ModelContext) {
        var changed = false

        if let allLocations = try? context.fetch(FetchDescriptor<FishingLocation>()) {
            let grouped = Dictionary(grouping: allLocations) {
                $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }
            for (_, group) in grouped where group.count > 1 {
                let sorted = group.sorted { a, b in
                    if a.id == vungRoID || a.id == damMonID { return true }
                    if b.id == vungRoID || b.id == damMonID { return false }
                    return a.createdAt < b.createdAt
                }
                guard let keeper = sorted.first else { continue }
                for dup in sorted.dropFirst() {
                    for sp in dup.spotList {
                        sp.location = keeper
                    }
                    for tr in dup.tripList {
                        tr.location = keeper
                    }
                    context.delete(dup)
                    changed = true
                }
            }
        }

        if let allSpots = try? context.fetch(FetchDescriptor<FishingSpot>()) {
            let grouped = Dictionary(grouping: allSpots) { spot -> String in
                let locKey = spot.location?.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
                return "\(locKey)|\(spot.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())"
            }
            for (_, group) in grouped where group.count > 1 {
                let sorted = group.sorted { a, b in
                    let aPreset = presetSpotIDs.values.contains(a.id)
                    let bPreset = presetSpotIDs.values.contains(b.id)
                    if aPreset != bPreset { return aPreset }
                    return a.updatedAt > b.updatedAt
                }
                guard let keeper = sorted.first else { continue }
                for dup in sorted.dropFirst() {
                    for tr in dup.tripList {
                        tr.spot = keeper
                    }
                    if dup.isFavorite { keeper.isFavorite = true }
                    context.delete(dup)
                    changed = true
                }
            }
        }

        if changed {
            try? context.save()
        }
    }
}
