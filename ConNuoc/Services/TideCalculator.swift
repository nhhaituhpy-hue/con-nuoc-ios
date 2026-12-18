import Foundation

enum TideCycleCategory: String, CaseIterable, Sendable {
    case springStrong = "Nước Cường"
    case transitional = "Nước Chuyển"
    case neapWeak = "Nước Kém"

    var shortBadge: String {
        switch self {
        case .springStrong: return "Cường"
        case .transitional: return "Chuyển"
        case .neapWeak: return "Kém"
        }
    }

    var description: String {
        switch self {
        case .springStrong:
            return "Triều cường biên độ lớn, dòng chảy mạnh — cá săn mồi đi ăn rộ dọc luồng, cửa vịnh và chân ghềnh."
        case .transitional:
            return "Con nước đang chuyển nhịp giữa triều cường và triều kém — cá ăn khá đều vào khung bình minh và hoàng hôn."
        case .neapWeak:
            return "Nước kém, biển êm và trong hơn — rất hợp câu bè nuôi (cá dìa, cá mú, cá dò) và rạn gần bờ."
        }
    }
}

enum TideFlowState: String, Sendable {
    case risingStrong = "Nước đang lên mạnh"
    case rising = "Nước đang lên"
    case highSlack = "Nước đứng đỉnh"
    case fallingStrong = "Nước đang rút mạnh"
    case falling = "Nước đang rút"
    case lowSlack = "Nước đứng cạn"

    var shortLabel: String {
        switch self {
        case .risingStrong: return "Lên mạnh"
        case .rising: return "Đang lên"
        case .highSlack: return "Đứng đỉnh"
        case .fallingStrong: return "Rút mạnh"
        case .falling: return "Đang rút"
        case .lowSlack: return "Đứng cạn"
        }
    }

    var symbolName: String {
        switch self {
        case .risingStrong, .rising: return "arrow.up.right"
        case .fallingStrong, .falling: return "arrow.down.right"
        case .highSlack, .lowSlack: return "equal"
        }
    }

    var isPrimeFeedingFlow: Bool {
        self == .risingStrong || self == .rising || self == .fallingStrong
    }
}

struct TideSample: Identifiable, Hashable, Sendable {
    let id: Int
    let date: Date
    let hourDecimal: Double
    let heightMeters: Double
    /// Normalized 0...1 score combining tide level, current velocity, and solunar windows for coloring the Dribbble spectrum wave.
    let activityIndex: Double
    let flowState: TideFlowState

    var timeLabel: String {
        let h = Int(hourDecimal) % 24
        let m = Int((hourDecimal - floor(hourDecimal)) * 60)
        return String(format: "%02d:%02d", h, m)
    }
}

struct TideExtremum: Identifiable, Hashable, Sendable {
    let id: UUID
    let date: Date
    let heightMeters: Double
    let isHigh: Bool

    var title: String { isHigh ? "Nước lớn" : "Nước ròng" }

    var timeString: String {
        let f = DateFormatter()
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

struct GoldenHourWindow: Identifiable, Hashable, Sendable {
    let id: UUID
    let start: Date
    let end: Date
    let label: String
    let score: Int

    var rangeString: String {
        let f = DateFormatter()
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "HH:mm"
        return "\(f.string(from: start)) – \(f.string(from: end))"
    }
}

struct DailyTideForecast: Sendable {
    let date: Date
    let lunarDate: LunarDate
    let locationName: String
    let cycleCategory: TideCycleCategory
    let fishingScore: Int
    let samples: [TideSample]
    let extrema: [TideExtremum]
    let goldenWindows: [GoldenHourWindow]
    let currentHeightMeters: Double
    let currentFlowState: TideFlowState
    let maxHeightMeters: Double
    let minHeightMeters: Double
    let sunrise: Date
    let sunset: Date
    let localAdvice: String
    let recommendedSpecies: [String]

    var tideRangeMeters: Double {
        max(0, maxHeightMeters - minHeightMeters)
    }

    var nextHighTide: TideExtremum? {
        extrema.first(where: { $0.isHigh && $0.date >= date }) ?? extrema.first(where: { $0.isHigh })
    }

    var nextLowTide: TideExtremum? {
        extrema.first(where: { !$0.isHigh && $0.date >= date }) ?? extrema.first(where: { !$0.isHigh })
    }

    var primaryGoldenWindow: GoldenHourWindow? {
        goldenWindows.max(by: { $0.score < $1.score })
    }
}

/// Offline-first Central Vietnam (Phú Yên – Khánh Hòa) mixed-diurnal tide & fishing activity engine.
/// Tuned specifically for Vũng Rô & Đầm Môn irregular diurnal regime (nhật triều không đều).
/// Includes thread-safe in-memory memoization so UI rendering stays O(1) at 120fps.
enum TideCalculator {
    private final class ForecastCacheStore: @unchecked Sendable {
        private let lock = NSLock()
        private var store: [String: DailyTideForecast] = [:]

        func get(_ key: String) -> DailyTideForecast? {
            lock.lock()
            defer { lock.unlock() }
            return store[key]
        }

        func set(_ value: DailyTideForecast, for key: String) {
            lock.lock()
            defer { lock.unlock() }
            if store.count > 120 {
                store.removeAll(keepingCapacity: true)
            }
            store[key] = value
        }
    }

    private static let forecastCache = ForecastCacheStore()

    // Harmonic angular speeds (radians per hour)
    private static let omegaK1 = 15.0410686 * .pi / 180.0 // Lunar-solar diurnal
    private static let omegaO1 = 13.9430356 * .pi / 180.0 // Principal lunar diurnal
    private static let omegaM2 = 28.9841042 * .pi / 180.0 // Principal lunar semidiurnal
    private static let omegaS2 = 30.0000000 * .pi / 180.0 // Principal solar semidiurnal

    // J2000 reference epoch (2000-01-01 00:00:00 UTC)
    private static let j2000Timestamp: TimeInterval = 946684800.0

    static func cycleCategory(for lunarDay: Int) -> TideCycleCategory {
        if (1...5).contains(lunarDay) || (12...18).contains(lunarDay) || lunarDay >= 28 {
            return .springStrong
        } else if (7...10).contains(lunarDay) || (20...24).contains(lunarDay) {
            return .neapWeak
        } else {
            return .transitional
        }
    }

    /// Evaluates tide height (meters above chart datum) at an exact Date for a given location offset & scale.
    /// Central Vietnam (Phú Yên - Khánh Hòa) exhibits irregular diurnal tides where (K1 + O1) > (M2 + S2).
    static func tideHeightMeters(
        at date: Date,
        phaseOffsetMinutes: Int = 0,
        amplitudeScale: Double = 1.0
    ) -> Double {
        let adjusted = date.addingTimeInterval(-Double(phaseOffsetMinutes) * 60.0)
        let hoursSinceEpoch = (adjusted.timeIntervalSince1970 - j2000Timestamp) / 3600.0

        // Mean sea level ~1.32m above chart datum in Quy Nhơn / Nha Trang / Vũng Rô basin
        let z0 = 1.32

        // Constituents tuned to Nha Trang / Quy Nhơn mixed diurnal-dominant amplitudes (meters)
        let hK1 = 0.44 * amplitudeScale
        let hO1 = 0.34 * amplitudeScale
        let hM2 = 0.24 * amplitudeScale
        let hS2 = 0.11 * amplitudeScale

        // Epoch phases (radians) calibrated to Vietnam UTC+7 South Central Coast
        let phiK1 = 2.85
        let phiO1 = 1.92
        let phiM2 = 4.65
        let phiS2 = 5.30

        let tide = z0
            + hK1 * cos(omegaK1 * hoursSinceEpoch - phiK1)
            + hO1 * cos(omegaO1 * hoursSinceEpoch - phiO1)
            + hM2 * cos(omegaM2 * hoursSinceEpoch - phiM2)
            + hS2 * cos(omegaS2 * hoursSinceEpoch - phiS2)

        return max(0.15, min(2.85, tide))
    }

    static func flowState(at date: Date, phaseOffsetMinutes: Int = 0, amplitudeScale: Double = 1.0) -> TideFlowState {
        let hPrev = tideHeightMeters(at: date.addingTimeInterval(-900), phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)
        let hNext = tideHeightMeters(at: date.addingTimeInterval(900), phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)
        let hCurr = tideHeightMeters(at: date, phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)
        let slopePerHour = (hNext - hPrev) * 2.0

        if abs(slopePerHour) < 0.045 {
            return hCurr >= 1.32 ? .highSlack : .lowSlack
        } else if slopePerHour >= 0.14 {
            return .risingStrong
        } else if slopePerHour > 0 {
            return .rising
        } else if slopePerHour <= -0.14 {
            return .fallingStrong
        } else {
            return .falling
        }
    }

    static func forecast(
        for date: Date,
        locationName: String = "Vũng Rô",
        latitude: Double = 12.8685,
        longitude: Double = 109.4152,
        phaseOffsetMinutes: Int = 0,
        amplitudeScale: Double = 1.0,
        referenceNow: Date = Date()
    ) -> DailyTideForecast {
        let cal = VietnameseLunarCalendar.vietnamCalendar
        let startOfDay = cal.startOfDay(for: date)
        let isViewingToday = cal.isDate(startOfDay, inSameDayAs: referenceNow)
        // Cache key includes 10-minute bucket when viewing today so current tide level stays fresh
        let timeBucket = isViewingToday ? Int(referenceNow.timeIntervalSince1970 / 600) : 0
        let cacheKey = "\(Int(startOfDay.timeIntervalSince1970))_\(locationName)_\(phaseOffsetMinutes)_\(Int(amplitudeScale * 100))_\(timeBucket)"
        if let cached = forecastCache.get(cacheKey) {
            return cached
        }

        let lunar = VietnameseLunarCalendar.lunarDate(from: startOfDay)
        let category = cycleCategory(for: lunar.day)
        let (sunrise, sunset) = sunriseSunset(for: startOfDay, latitude: latitude, longitude: longitude)

        // 1. High-resolution 15-min pass (97 points: 00:00 ... 24:00) for accurate extrema detection
        var finePoints: [(Date, Double)] = []
        finePoints.reserveCapacity(97)
        for step in 0...96 {
            let t = startOfDay.addingTimeInterval(Double(step) * 900.0)
            let h = tideHeightMeters(at: t, phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)
            finePoints.append((t, h))
        }

        var extrema: [TideExtremum] = []
        for i in 1..<(finePoints.count - 1) {
            let prev = finePoints[i - 1].1
            let curr = finePoints[i].1
            let next = finePoints[i + 1].1
            if curr >= prev && curr > next {
                extrema.append(TideExtremum(id: UUID(), date: finePoints[i].0, heightMeters: curr, isHigh: true))
            } else if curr <= prev && curr < next {
                extrema.append(TideExtremum(id: UUID(), date: finePoints[i].0, heightMeters: curr, isHigh: false))
            }
        }

        let maxH = finePoints.map(\.1).max() ?? 2.1
        let minH = finePoints.map(\.1).min() ?? 0.6
        let heightSpan = max(0.35, maxH - minH)

        // 2. Build 48 samples (30-min intervals) for the Dribbble Spectrum Wave Bar Chart
        var samples: [TideSample] = []
        samples.reserveCapacity(48)
        let sunriseHour = hourDecimal(of: sunrise, calendar: cal)
        let sunsetHour = hourDecimal(of: sunset, calendar: cal)

        for idx in 0..<48 {
            let hour = Double(idx) * 0.5
            let sampleDate = startOfDay.addingTimeInterval(hour * 3600.0)
            let h = tideHeightMeters(at: sampleDate, phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)
            let flow = flowState(at: sampleDate, phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)

            let normalizedHeight = (h - minH) / heightSpan
            let flowBonus: Double
            switch flow {
            case .risingStrong: flowBonus = 0.28
            case .rising: flowBonus = 0.18
            case .fallingStrong: flowBonus = 0.16
            case .falling: flowBonus = 0.08
            case .highSlack, .lowSlack: flowBonus = -0.14
            }

            let dawnDistance = abs(hour - sunriseHour)
            let duskDistance = abs(hour - sunsetHour)
            let twilightBonus = (dawnDistance < 1.75 || duskDistance < 1.75) ? 0.15 : 0.0

            let rawActivity = 0.35 + 0.42 * normalizedHeight + flowBonus + twilightBonus
            let activity = max(0.08, min(1.0, rawActivity))

            samples.append(
                TideSample(
                    id: idx,
                    date: sampleDate,
                    hourDecimal: hour,
                    heightMeters: h,
                    activityIndex: activity,
                    flowState: flow
                )
            )
        }

        // 3. Identify top Golden Hour Windows (rising tide starts & dawn/dusk peaks)
        var goldenWindows: [GoldenHourWindow] = []
        for ex in extrema where !ex.isHigh {
            // 1 to 3.5 hours right after low tide (nước bắt đầu lên mạnh) is prime fishing
            let winStart = ex.date.addingTimeInterval(3600)
            let winEnd = ex.date.addingTimeInterval(3.5 * 3600)
            if cal.isDate(winStart, inSameDayAs: startOfDay) {
                let clampedEnd = min(winEnd, startOfDay.addingTimeInterval(23.75 * 3600))
                let score = category == .springStrong ? 93 : (category == .transitional ? 82 : 74)
                goldenWindows.append(
                    GoldenHourWindow(
                        id: UUID(),
                        start: winStart,
                        end: clampedEnd,
                        label: "Đón nước lên",
                        score: score
                    )
                )
            }
        }
        // Always include Dawn golden hour if distinct
        let dawnStart = sunrise.addingTimeInterval(-30 * 60)
        let dawnEnd = sunrise.addingTimeInterval(2 * 3600)
        if !goldenWindows.contains(where: { abs($0.start.timeIntervalSince(dawnStart)) < 5400 }) {
            let dawnScore = category == .neapWeak ? 84 : 88
            goldenWindows.append(
                GoldenHourWindow(
                    id: UUID(),
                    start: dawnStart,
                    end: dawnEnd,
                    label: "Bình minh săn mồi",
                    score: dawnScore
                )
            )
        }
        // Add Dusk window
        let duskStart = sunset.addingTimeInterval(-90 * 60)
        let duskEnd = sunset.addingTimeInterval(45 * 60)
        if !goldenWindows.contains(where: { abs($0.start.timeIntervalSince(duskStart)) < 5400 }) {
            let duskScore = category == .springStrong ? 86 : 79
            goldenWindows.append(
                GoldenHourWindow(
                    id: UUID(),
                    start: duskStart,
                    end: duskEnd,
                    label: "Hoàng hôn chuyển nước",
                    score: duskScore
                )
            )
        }
        goldenWindows.sort { $0.start < $1.start }

        // 4. Overall Fishing Score (0 - 100)
        let lunarBaseScore: Double
        switch category {
        case .springStrong:
            lunarBaseScore = [1, 14, 15, 16, 30].contains(lunar.day) ? 90 : 84
        case .transitional:
            lunarBaseScore = 74
        case .neapWeak:
            lunarBaseScore = 64
        }
        let rangeBonus = min(10.0, (maxH - minH) * 5.5)
        let badDayPenalty = lunar.isTraditionalBadTideDay ? -12.0 : 0.0
        let finalScore = Int(max(38, min(98, round(lunarBaseScore + rangeBonus + badDayPenalty))))

        // Current snapshot (use real "now" if viewing today, else midday of selected day)
        let evalDate = cal.isDate(startOfDay, inSameDayAs: referenceNow)
            ? referenceNow
            : startOfDay.addingTimeInterval(8 * 3600)
        let currentH = tideHeightMeters(at: evalDate, phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)
        let currentFlow = flowState(at: evalDate, phaseOffsetMinutes: phaseOffsetMinutes, amplitudeScale: amplitudeScale)

        let (advice, species) = localFishingGuidance(locationName: locationName, category: category, lunarMonth: lunar.month)

        let result = DailyTideForecast(
            date: startOfDay,
            lunarDate: lunar,
            locationName: locationName,
            cycleCategory: category,
            fishingScore: finalScore,
            samples: samples,
            extrema: extrema,
            goldenWindows: goldenWindows,
            currentHeightMeters: currentH,
            currentFlowState: currentFlow,
            maxHeightMeters: maxH,
            minHeightMeters: minH,
            sunrise: sunrise,
            sunset: sunset,
            localAdvice: advice,
            recommendedSpecies: species
        )
        forecastCache.set(result, for: cacheKey)
        return result
    }

    static func localFishingGuidance(
        locationName: String,
        category: TideCycleCategory,
        lunarMonth: Int
    ) -> (advice: String, species: [String]) {
        let lower = locationName.lowercased()
        let isVungRo = lower.contains("vũng rô") || lower.contains("vung ro")
        let isDamMon = lower.contains("đầm môn") || lower.contains("dam mon")

        if isVungRo {
            switch category {
            case .springStrong:
                return (
                    "Con nước cường ở Vũng Rô chảy khỏe quanh cửa vịnh và ghềnh Đèo Cả. Ưu tiên đánh cá săn mồi khi nước bắt đầu lên hoặc chuyển rút; câu bè chú ý tăng chì nhẹ.",
                    ["Cá bớp", "Cá chẽm", "Cá hồng", "Cá dìa", "Cá mú"]
                )
            case .neapWeak:
                let diaSeason = (2...3).contains(lunarMonth) || (7...9).contains(lunarMonth)
                let extra = diaSeason ? " Đang đúng mùa cá dìa ăn rộ dưới bè!" : ""
                return (
                    "Nước kém êm dịu, lý tưởng để lên bè tôm hùm Vũng Rô câu thư giãn với mồi cơm trộn ruốc hoặc rong biển.\(extra)",
                    ["Cá dìa", "Cá dò", "Cá nâu", "Cá mú", "Cá kẽm"]
                )
            case .transitional:
                return (
                    "Nước chuyển nhẹ tại Vũng Rô — thả câu đẹp nhất vào 2 giờ sáng sớm và lúc nước bắt đầu dâng vào các lồng bè giữa vịnh.",
                    ["Cá dìa", "Cá mú", "Cá hanh", "Cá nâu"]
                )
            }
        } else if isDamMon {
            switch category {
            case .springStrong:
                return (
                    "Triều cường đẩy dòng chảy qua các lạch Hòn Gốm – Đầm Môn, rất hút cá lớn áp rạn. Tuyệt vời cho câu lure ghềnh đá hoặc câu ngâm mồi sống.",
                    ["Cá hồng", "Cá mú", "Cá chẽm", "Cá sòng", "Mực lá"]
                )
            case .neapWeak:
                return (
                    "Đầm Môn nước kém cực trong, biển lặng. Thích hợp đi ghe ra bãi rạn san hô câu nhấp mồi sống, câu mực lá sáng sớm hoặc câu rạn gần cầu cảng.",
                    ["Cá mú", "Cá hường", "Mực lá", "Cá dìa", "Cá bớp"]
                )
            case .transitional:
                return (
                    "Nước chuyển đều quanh bán đảo Đầm Môn — tập trung ở các mũi đá và luồng nước ven đảo vào khung giờ bình minh & hoàng hôn.",
                    ["Cá mú", "Cá hồng", "Mực lá", "Cá sòng"]
                )
            }
        } else {
            switch category {
            case .springStrong:
                return (
                    "Ngày nước cường biên độ lớn, cá đi săn mồi tích cực. Tận dụng 2–3 giờ đầu khi nước bắt đầu lên hoặc lúc vừa đổi dòng rút.",
                    ["Cá chẽm", "Cá hồng", "Cá bớp", "Cá mú"]
                )
            case .neapWeak:
                return (
                    "Ngày nước kém, dòng chảy yếu và biển êm. Phù hợp câu rạn gần bờ, câu bè và tập trung vào khung giờ sáng sớm hoặc chiều mát.",
                    ["Cá dìa", "Cá mú", "Cá nâu", "Cá hanh"]
                )
            case .transitional:
                return (
                    "Con nước đang chuyển nhịp — cá ăn tốt nhất khi thủy triều bắt đầu lên và vào hai khung giờ chuyển sáng/tối.",
                    ["Cá mú", "Cá dìa", "Cá hồng", "Mực lá"]
                )
            }
        }
    }

    // MARK: - Offline NOAA Sunrise / Sunset Approximation

    static func sunriseSunset(for date: Date, latitude: Double, longitude: Double) -> (sunrise: Date, sunset: Date) {
        let cal = VietnameseLunarCalendar.vietnamCalendar
        let dayOfYear = Double(cal.ordinality(of: .day, in: .year, for: date) ?? 180)
        let startOfDay = cal.startOfDay(for: date)

        let gamma = 2.0 * .pi / 365.0 * (dayOfYear - 1.0)
        let eqTime = 229.18 * (0.000075
            + 0.001868 * cos(gamma)
            - 0.032077 * sin(gamma)
            - 0.014615 * cos(2 * gamma)
            - 0.040849 * sin(2 * gamma))
        let decl = 0.006918
            - 0.399912 * cos(gamma)
            + 0.070257 * sin(gamma)
            - 0.006758 * cos(2 * gamma)
            + 0.000907 * sin(2 * gamma)
            - 0.002697 * cos(3 * gamma)
            + 0.00148 * sin(3 * gamma)

        let latRad = latitude * .pi / 180.0
        let zenith = 90.833 * .pi / 180.0
        let cosHA = max(-1.0, min(1.0, (cos(zenith) / (cos(latRad) * cos(decl))) - tan(latRad) * tan(decl)))
        let haDeg = acos(cosHA) * 180.0 / .pi

        let tzMinutes = 7.0 * 60.0
        let solarNoonMin = 720.0 - 4.0 * longitude - eqTime + tzMinutes
        let sunriseMin = solarNoonMin - 4.0 * haDeg
        let sunsetMin = solarNoonMin + 4.0 * haDeg

        let sunriseDate = startOfDay.addingTimeInterval(sunriseMin * 60.0)
        let sunsetDate = startOfDay.addingTimeInterval(sunsetMin * 60.0)
        return (sunriseDate, sunsetDate)
    }

    private static func hourDecimal(of date: Date, calendar: Calendar) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return Double(c.hour ?? 6) + Double(c.minute ?? 0) / 60.0
    }
}
