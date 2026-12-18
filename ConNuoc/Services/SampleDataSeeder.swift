import Foundation
import SwiftData

@MainActor
enum SampleDataSeeder {
    static func seedDefaultLocationsIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<FishingLocation>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else { return }

        // 1. Vũng Rô (Phú Yên)
        let vungRo = FishingLocation(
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
            sortOrder: 0
        )

        // 2. Đầm Môn (Vạn Ninh, Khánh Hòa)
        let damMon = FishingLocation(
            name: "Đầm Môn",
            province: "Vạn Ninh, Khánh Hòa",
            summary: "Vịnh bán đảo trong vắt thuộc vịnh Vân Phong, che chắn bởi bán đảo Hòn Gốm với nhiều bãi rạn san hô và hòn đảo hoang sơ.",
            latitude: 12.6628,
            longitude: 109.3897,
            marineLatitude: 12.6400,
            marineLongitude: 109.5200,
            tidePhaseOffsetMinutes: 12,
            tideAmplitudeScale: 1.04,
            targetSpecies: ["Cá mú", "Cá hồng", "Cá hường", "Cá sòng", "Mực lá", "Cá chẽm"],
            isDefault: true,
            sortOrder: 1
        )

        context.insert(vungRo)
        context.insert(damMon)

        // Iconic real-coordinate fishing sub-spots ready for immediate GPS reference
        let presetSpots: [FishingSpot] = [
            FishingSpot(
                name: "Bè tôm hùm Vũng Rô",
                latitude: 12.8668,
                longitude: 109.4135,
                terrain: .fishCage,
                depthNote: "Độ sâu 8–12m",
                notes: "Điểm vàng câu cá dìa, cá dò và cá nâu bằng mồi cơm trộn ruốc – rong biển. Nước kém hoặc nước đứng rất dễ giật.",
                isFavorite: true,
                location: vungRo
            ),
            FishingSpot(
                name: "Ghềnh đá Hòn Nưa – Đèo Cả",
                latitude: 12.8286,
                longitude: 109.3944,
                terrain: .rockyCliff,
                depthNote: "Độ sâu 10–18m",
                notes: "Con nước cường có dòng chảy xiết quanh chân ghềnh, thích hợp đánh lure hoặc câu ngâm săn cá bớp, cá hồng.",
                isFavorite: true,
                location: vungRo
            ),
            FishingSpot(
                name: "Cửa vịnh Mũi Điện – Bãi Môn",
                latitude: 12.8952,
                longitude: 109.4578,
                terrain: .bayChannel,
                depthNote: "Độ sâu 12–20m",
                notes: "Luồng cá lớn đi vào vịnh vào sáng sớm lúc nước bắt đầu lên.",
                isFavorite: false,
                location: vungRo
            ),
            FishingSpot(
                name: "Bãi Rạn Đầm Môn",
                latitude: 12.6584,
                longitude: 109.3962,
                terrain: .coralReef,
                depthNote: "Độ sâu 6–14m",
                notes: "Nước trong vắt, rạn san hô đẹp — cá mú, cá hường và mực lá ăn rất nhạy lúc bình minh.",
                isFavorite: true,
                location: damMon
            ),
            FishingSpot(
                name: "Luồng Hòn Gốm – Cầu Cảng",
                latitude: 12.6745,
                longitude: 109.3782,
                terrain: .bayChannel,
                depthNote: "Độ sâu 9–15m",
                notes: "Đón nước lên đầu con nước cường để săn cá chẽm, cá sòng và cá hồng.",
                isFavorite: false,
                location: damMon
            ),
            FishingSpot(
                name: "Rạn Hòn Ông – Mũi Đôi",
                latitude: 12.6480,
                longitude: 109.4310,
                terrain: .offshore,
                depthNote: "Độ sâu 14–22m",
                notes: "Đi ghe ra đảo lúc biển êm; cần kiểm tra dự báo gió và sóng trước khi xuất phát.",
                isFavorite: true,
                location: damMon
            )
        ]

        for spot in presetSpots {
            context.insert(spot)
        }

        try? context.save()
    }
}
