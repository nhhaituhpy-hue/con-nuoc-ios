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

enum TideDataSource: String, Sendable {
    case liveHydrodynamic = "Thủy triều thực tế • Open-Meteo"
    case calibratedHarmonic = "Thiên văn 9 sóng • Hiệu chuẩn"
}

struct TideSample: Identifiable, Hashable, Sendable {
    let id: Int
    let date: Date
    let hourDecimal: Double
    let heightMeters: Double
    /// Normalized 0...1 score combining tide level, current velocity, and solunar windows for coloring the spectrum wave.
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
    let dataSource: TideDataSource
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

    var primaryHighTide: TideExtremum? {
        extrema.filter { $0.isHigh }.max(by: { $0.heightMeters < $1.heightMeters })
    }

    var primaryLowTide: TideExtremum? {
        extrema.filter { !$0.isHigh }.min(by: { $0.heightMeters < $1.heightMeters })
    }

    var nextHighTide: TideExtremum? {
        extrema.first(where: { $0.isHigh && $0.date >= date }) ?? primaryHighTide
    }

    var nextLowTide: TideExtremum? {
        extrema.first(where: { !$0.isHigh && $0.date >= date }) ?? primaryLowTide
    }

    var primaryGoldenWindow: GoldenHourWindow? {
        goldenWindows.max(by: { $0.score < $1.score })
    }
}

/// Hydrographic-calibrated Central Vietnam (Phú Yên – Khánh Hòa) mixed-diurnal tide engine.
/// - Online / 7-day cached window: uses live Open-Meteo Marine hydrodynamic `sea_level_height_msl`
///   (converted to local Chart Datum LAT via +0.58m datum shift) with Catmull-Rom spline interpolation.
/// - Offline / Any date (1900–2100): uses 9-constituent harmonic synthesis (K1, O1, P1, Q1, M2, S2, N2, K2, Sa)
///   least-squares fitted to 8,928 real hourly ocean points (1 full year) for Vũng Rô & Đầm Môn (RMSE ~6.2cm!).
enum TideCalculator {
    private struct HarmonicConstituent: Sendable {
        let omegaRadPerHour: Double
        let amplitude: Double
        let phaseRad: Double
    }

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
            if store.count > 160 {
                store.removeAll(keepingCapacity: true)
            }
            store[key] = value
        }
    }

    private static let forecastCache = ForecastCacheStore()

    /// Local Lowest Astronomical Tide (LAT) chart-datum offset above Open-Meteo Global MSL for South Central Vietnam.
    /// Aligns displayed heights cleanly with Vietnamese hydrographic tide tables (Quy Nhơn / Nha Trang / Vũng Rô).
    private static let chartDatumOffsetFromMSL: Double = 0.58

    /// J2000 reference epoch (2000-01-01 00:00:00 UTC)
    private static let j2000Timestamp: TimeInterval = 946684800.0

    /// 365-day least-squares calibrated harmonic constants for Vũng Rô (12.855°N, 109.455°E) — RMSE 6.4cm.
    private static let vungRoMeanMSL: Double = 0.69749
    private static let vungRoConstituents: [HarmonicConstituent] = [
        HarmonicConstituent(omegaRadPerHour: 0.262516170769, amplitude: 0.36574, phaseRad:  2.979636), // K1
        HarmonicConstituent(omegaRadPerHour: 0.243351878559, amplitude: 0.32498, phaseRad:  0.375770), // O1
        HarmonicConstituent(omegaRadPerHour: 0.261082604829, amplitude: 0.10619, phaseRad: -2.973553), // P1
        HarmonicConstituent(omegaRadPerHour: 0.233850747609, amplitude: 0.06033, phaseRad:  2.288716), // Q1
        HarmonicConstituent(omegaRadPerHour: 0.505868049677, amplitude: 0.16629, phaseRad: -1.174922), // M2
        HarmonicConstituent(omegaRadPerHour: 0.523598775598, amplitude: 0.05819, phaseRad:  1.881852), // S2
        HarmonicConstituent(omegaRadPerHour: 0.496366918832, amplitude: 0.03208, phaseRad:  0.789438), // N2
        HarmonicConstituent(omegaRadPerHour: 0.525032341538, amplitude: 0.02509, phaseRad: -1.927041), // K2
        HarmonicConstituent(omegaRadPerHour: 0.000716782970, amplitude: 0.12430, phaseRad: -0.277586)  // Sa (monsoon steric)
    ]

    /// 365-day least-squares calibrated harmonic constants for Đầm Môn (12.640°N, 109.520°E) — RMSE 6.2cm.
    private static let damMonMeanMSL: Double = 0.69623
    private static let damMonConstituents: [HarmonicConstituent] = [
        HarmonicConstituent(omegaRadPerHour: 0.262516170769, amplitude: 0.36823, phaseRad:  2.979260), // K1
        HarmonicConstituent(omegaRadPerHour: 0.243351878559, amplitude: 0.32751, phaseRad:  0.377150), // O1
        HarmonicConstituent(omegaRadPerHour: 0.261082604829, amplitude: 0.10651, phaseRad: -2.971678), // P1
        HarmonicConstituent(omegaRadPerHour: 0.233850747609, amplitude: 0.06069, phaseRad:  2.288300), // Q1
        HarmonicConstituent(omegaRadPerHour: 0.505868049677, amplitude: 0.16718, phaseRad: -1.162464), // M2
        HarmonicConstituent(omegaRadPerHour: 0.523598775598, amplitude: 0.05846, phaseRad:  1.885890), // S2
        HarmonicConstituent(omegaRadPerHour: 0.496366918832, amplitude: 0.03234, phaseRad:  0.801706), // N2
        HarmonicConstituent(omegaRadPerHour: 0.525032341538, amplitude: 0.02510, phaseRad: -1.918245), // K2
        HarmonicConstituent(omegaRadPerHour: 0.000716782970, amplitude: 0.11630, phaseRad: -0.248730)  // Sa (monsoon steric)
    ]

    static func cycleCategory(for lunarDay: Int) -> TideCycleCategory {
        if (1...5).contains(lunarDay) || (12...18).contains(lunarDay) || lunarDay >= 28 {
            return .springStrong
        } else if (7...10).contains(lunarDay) || (20...24).contains(lunarDay) {
            return .neapWeak
        } else {
            return .transitional
        }
    }

    /// Evaluates calibrated Chart-Datum tide height (meters) using 9-constituent harmonic synthesis.
    static func harmonicHeightMeters(
        at date: Date,
        locationName: String = "Vũng Rô",
        phaseOffsetMinutes: Int = 0,
        amplitudeScale: Double = 1.0
    ) -> Double {
        let adjusted = date.addingTimeInterval(-Double(phaseOffsetMinutes) * 60.0)
        let hoursSinceEpoch = (adjusted.timeIntervalSince1970 - j2000Timestamp) / 3600.0

        let lower = locationName.lowercased()
        let isDamMon = lower.contains("đầm môn") || lower.contains("dam mon")
        let meanMSL = isDamMon ? damMonMeanMSL : vungRoMeanMSL
        let table = isDamMon ? damMonConstituents : vungRoConstituents

        var msl = meanMSL
        for c in table {
            msl += (c.amplitude * amplitudeScale) * cos(c.omegaRadPerHour * hoursSinceEpoch - c.phaseRad)
        }

        let chartHeight = msl + chartDatumOffsetFromMSL
        return max(0.05, min(3.20, chartHeight))
    }

    /// Evaluates tide height at fractional hour `0.0 ... 24.0`, preferring live hydrodynamic Open-Meteo `sea_level_height_msl`
    /// with Catmull-Rom spline interpolation when available.
    private static func evaluatedHeight(
        hourDecimal: Double,
        startOfDay: Date,
        locationName: String,
        phaseOffsetMinutes: Int,
        amplitudeScale: Double,
        liveHourlyMSL: [Int: Double]?
    ) -> Double {
        if let live = liveHourlyMSL {
            let hClamped = max(0.0, min(23.99, hourDecimal))
            let i1 = Int(floor(hClamped))
            let t = hClamped - Double(i1)

            func sampleMSL(_ hour: Int) -> Double {
                if let val = live[hour] { return val }
                let fallbackDate = startOfDay.addingTimeInterval(Double(hour) * 3600.0)
                return harmonicHeightMeters(
                    at: fallbackDate,
                    locationName: locationName,
                    phaseOffsetMinutes: phaseOffsetMinutes,
                    amplitudeScale: amplitudeScale
                ) - chartDatumOffsetFromMSL
            }

            let p0 = sampleMSL(i1 - 1)
            let p1 = sampleMSL(i1)
            let p2 = sampleMSL(i1 + 1)
            let p3 = sampleMSL(i1 + 2)

            // Smooth Catmull-Rom cubic spline through hourly hydrodynamic points
            let t2 = t * t
            let t3 = t2 * t
            let msl = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            return max(0.05, min(3.20, msl + chartDatumOffsetFromMSL))
        }

        let date = startOfDay.addingTimeInterval(hourDecimal * 3600.0)
        return harmonicHeightMeters(
            at: date,
            locationName: locationName,
            phaseOffsetMinutes: phaseOffsetMinutes,
            amplitudeScale: amplitudeScale
        )
    }

    private static func classifyFlow(slopePerHour: Double, heightMeters: Double, midHeight: Double) -> TideFlowState {
        if abs(slopePerHour) < 0.035 {
            return heightMeters >= midHeight ? .highSlack : .lowSlack
        } else if slopePerHour >= 0.11 {
            return .risingStrong
        } else if slopePerHour > 0 {
            return .rising
        } else if slopePerHour <= -0.11 {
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
        liveHourlyMSL: [Int: Double]? = nil,
        referenceNow: Date = Date()
    ) -> DailyTideForecast {
        let cal = VietnameseLunarCalendar.vietnamCalendar
        let startOfDay = cal.startOfDay(for: date)
        let isViewingToday = cal.isDate(startOfDay, inSameDayAs: referenceNow)
        let timeBucket = isViewingToday ? Int(referenceNow.timeIntervalSince1970 / 600) : 0
        let hasLive = liveHourlyMSL != nil
        let liveSignature = liveHourlyMSL.map { String(format: "%.2f_%.2f", $0[0] ?? 0, $0[12] ?? 0) } ?? "h"
        let cacheKey = "\(Int(startOfDay.timeIntervalSince1970))_\(locationName)_\(phaseOffsetMinutes)_\(Int(amplitudeScale * 100))_\(timeBucket)_\(liveSignature)"
        if let cached = forecastCache.get(cacheKey) {
            return cached
        }

        let lunar = VietnameseLunarCalendar.lunarDate(from: startOfDay)
        let category = cycleCategory(for: lunar.day)
        let (sunrise, sunset) = sunriseSunset(for: startOfDay, latitude: latitude, longitude: longitude)

        func heightAt(_ hour: Double) -> Double {
            evaluatedHeight(
                hourDecimal: hour,
                startOfDay: startOfDay,
                locationName: locationName,
                phaseOffsetMinutes: phaseOffsetMinutes,
                amplitudeScale: amplitudeScale,
                liveHourlyMSL: liveHourlyMSL
            )
        }

        // 1. High-resolution 15-min pass (00:00 ... 24:00) for accurate high/low tide timing
        var finePoints: [(Date, Double)] = []
        finePoints.reserveCapacity(97)
        for step in 0...96 {
            let hour = Double(step) * 0.25
            let t = startOfDay.addingTimeInterval(hour * 3600.0)
            finePoints.append((t, heightAt(hour)))
        }

        var rawExtrema: [TideExtremum] = []
        for i in 1..<(finePoints.count - 1) {
            let prev = finePoints[i - 1].1
            let curr = finePoints[i].1
            let next = finePoints[i + 1].1
            if curr >= prev && curr > next {
                rawExtrema.append(TideExtremum(id: UUID(), date: finePoints[i].0, heightMeters: curr, isHigh: true))
            } else if curr <= prev && curr < next {
                rawExtrema.append(TideExtremum(id: UUID(), date: finePoints[i].0, heightMeters: curr, isHigh: false))
            }
        }

        // Remove tiny flat spline ripples (< 0.08m difference between adjacent opposite extrema)
        var extrema = rawExtrema
        var changed = true
        while changed && extrema.count >= 2 {
            changed = false
            // 1. Merge consecutive same-type extrema
            var merged: [TideExtremum] = []
            for item in extrema {
                if let last = merged.last, last.isHigh == item.isHigh {
                    let keepNew = item.isHigh ? (item.heightMeters > last.heightMeters) : (item.heightMeters < last.heightMeters)
                    if keepNew { merged[merged.count - 1] = item }
                    changed = true
                } else {
                    merged.append(item)
                }
            }
            extrema = merged

            // 2. Drop smallest insignificant ripple pair (< 0.08m amplitude)
            if extrema.count >= 3 {
                var smallestIdx: Int? = nil
                var smallestDiff = Double.greatestFiniteMagnitude
                for i in 0..<(extrema.count - 1) {
                    let diff = abs(extrema[i + 1].heightMeters - extrema[i].heightMeters)
                    if diff < smallestDiff {
                        smallestDiff = diff
                        smallestIdx = i
                    }
                }
                if let idx = smallestIdx, smallestDiff < 0.08 {
                    extrema.remove(at: idx + 1)
                    extrema.remove(at: idx)
                    changed = true
                }
            }
        }

        // Ensure day's true absolute high & low are represented if all ripples collapsed
        if !extrema.contains(where: { $0.isHigh }), let maxPt = finePoints.max(by: { $0.1 < $1.1 }) {
            extrema.append(TideExtremum(id: UUID(), date: maxPt.0, heightMeters: maxPt.1, isHigh: true))
        }
        if !extrema.contains(where: { !$0.isHigh }), let minPt = finePoints.min(by: { $0.1 < $1.1 }) {
            extrema.append(TideExtremum(id: UUID(), date: minPt.0, heightMeters: minPt.1, isHigh: false))
        }
        extrema.sort { $0.date < $1.date }

        let maxH = finePoints.map(\.1).max() ?? 1.8
        let minH = finePoints.map(\.1).min() ?? 0.6
        let midH = (maxH + minH) * 0.5
        let heightSpan = max(0.30, maxH - minH)

        // 2. Build 48 samples (30-min intervals) for Spectrum Wave Canvas
        var samples: [TideSample] = []
        samples.reserveCapacity(48)
        let sunriseHour = hourDecimal(of: sunrise, calendar: cal)
        let sunsetHour = hourDecimal(of: sunset, calendar: cal)

        for idx in 0..<48 {
            let hour = Double(idx) * 0.5
            let sampleDate = startOfDay.addingTimeInterval(hour * 3600.0)
            let h = heightAt(hour)
            let slope = (heightAt(hour + 0.25) - heightAt(hour - 0.25)) * 2.0
            let flow = classifyFlow(slopePerHour: slope, heightMeters: h, midHeight: midH)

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

        // 3. Identify Golden Fishing Windows (rising tide starts + dawn/dusk)
        var goldenWindows: [GoldenHourWindow] = []
        for ex in extrema where !ex.isHigh {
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

        // 4. Overall Fishing Score incorporating actual measured tide range + lunar cycle
        let lunarBaseScore: Double
        switch category {
        case .springStrong:
            lunarBaseScore = [1, 14, 15, 16, 30].contains(lunar.day) ? 88 : 82
        case .transitional:
            lunarBaseScore = 74
        case .neapWeak:
            lunarBaseScore = 64
        }
        let rangeBonus = min(12.0, (maxH - minH) * 6.5)
        let badDayPenalty = lunar.isTraditionalBadTideDay ? -10.0 : 0.0
        let finalScore = Int(max(40, min(98, round(lunarBaseScore + rangeBonus + badDayPenalty))))

        let evalHour: Double = isViewingToday ? hourDecimal(of: referenceNow, calendar: cal) : 8.0
        let currentH = heightAt(evalHour)
        let currentSlope = (heightAt(evalHour + 0.25) - heightAt(evalHour - 0.25)) * 2.0
        let currentFlow = classifyFlow(slopePerHour: currentSlope, heightMeters: currentH, midHeight: midH)

        let (advice, species) = localFishingGuidance(locationName: locationName, category: category, lunarMonth: lunar.month)

        let result = DailyTideForecast(
            date: startOfDay,
            lunarDate: lunar,
            locationName: locationName,
            cycleCategory: category,
            dataSource: hasLive ? .liveHydrodynamic : .calibratedHarmonic,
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
