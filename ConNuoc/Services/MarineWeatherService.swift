import Foundation
import Observation

// MARK: - Domain Weather & Marine Models

enum FishingWeatherSafety: String, Codable, Sendable {
    case ideal = "Rất thuận lợi"
    case good = "Thuận lợi"
    case caution = "Cần lưu ý gió/sóng"
    case rough = "Biển động / Mưa dông"

    var badgeText: String {
        switch self {
        case .ideal: return "Đẹp"
        case .good: return "Tốt"
        case .caution: return "Lưu ý"
        case .rough: return "Biển động"
        }
    }

    var scoreMultiplier: Double {
        switch self {
        case .ideal: return 1.0
        case .good: return 0.92
        case .caution: return 0.72
        case .rough: return 0.45
        }
    }
}

struct HourlyWeatherPoint: Identifiable, Codable, Hashable, Sendable {
    let timeISO: String
    let hour: Int
    let temperatureC: Double
    let precipitationProbability: Int
    let precipitationMm: Double
    let weatherCode: Int
    let windSpeedKmh: Double
    let windGustsKmh: Double
    let windDirectionDeg: Double
    let surfacePressureHpa: Double?
    let waveHeightMeters: Double?
    let wavePeriodSeconds: Double?
    let seaTemperatureC: Double?
    let seaLevelMslMeters: Double?

    var id: String { timeISO }

    var weatherInfo: WMOWeatherInfo {
        WMOWeatherInfo.from(code: weatherCode, isNight: hour < 5 || hour >= 18)
    }

    var windCompass: String {
        MarineWeatherBundle.compassDirection(from: windDirectionDeg)
    }
}

struct DailyWeatherForecast: Identifiable, Codable, Hashable, Sendable {
    let dateISO: String // "yyyy-MM-dd"
    let weatherCode: Int
    let tempMinC: Double
    let tempMaxC: Double
    let precipitationSumMm: Double
    let precipitationProbabilityMax: Int
    let windSpeedMaxKmh: Double
    let windGustsMaxKmh: Double
    let windDirectionDominantDeg: Double
    let waveHeightMaxMeters: Double?
    let wavePeriodMaxSeconds: Double?
    let hourlyPoints: [HourlyWeatherPoint]

    var id: String { dateISO }

    var weatherInfo: WMOWeatherInfo {
        WMOWeatherInfo.from(code: weatherCode, isNight: false)
    }

    var windCompass: String {
        MarineWeatherBundle.compassDirection(from: windDirectionDominantDeg)
    }

    var safety: FishingWeatherSafety {
        let wave = waveHeightMaxMeters ?? 0.5
        if weatherCode >= 95 || windGustsMaxKmh >= 48 || wave >= 1.8 {
            return .rough
        }
        if weatherCode >= 63 || windSpeedMaxKmh >= 28 || windGustsMaxKmh >= 36 || wave >= 1.2 || precipitationProbabilityMax >= 75 {
            return .caution
        }
        if windSpeedMaxKmh <= 16 && wave <= 0.75 && precipitationProbabilityMax <= 25 {
            return .ideal
        }
        return .good
    }

    var summaryAdvice: String {
        let wavePart = waveHeightMaxMeters.map { String(format: "sóng cao nhất %.1fm", $0) } ?? "theo dõi sóng tại vịnh"
        switch safety {
        case .ideal:
            return "Thời tiết đẹp, gió \(windCompass) nhẹ (\(Int(windSpeedMaxKmh)) km/h), \(wavePart). Rất thuận lợi ra bè hoặc đứng ghềnh."
        case .good:
            return "Trời ổn định, gió \(windCompass) \(Int(windSpeedMaxKmh)) km/h, khả năng mưa \(precipitationProbabilityMax)%, \(wavePart)."
        case .caution:
            return "Gió giật tới \(Int(windGustsMaxKmh)) km/h hoặc mưa \(precipitationProbabilityMax)%, \(wavePart). Nên ưu tiên câu trong vịnh kín gió."
        case .rough:
            return "Cảnh báo gió mạnh (\(Int(windGustsMaxKmh)) km/h) hoặc mưa dông, \(wavePart). Hạn chế đứng ghềnh đá và đi ghe xa bờ."
        }
    }
}

struct TripWindowWeatherSummary: Sendable {
    let dateISO: String
    let avgTempC: Double
    let maxWindKmh: Double
    let maxGustsKmh: Double
    let windCompass: String
    let maxRainProb: Int
    let maxWaveMeters: Double?
    let dominantWeatherCode: Int
    let safety: FishingWeatherSafety
    let hourlySlots: [HourlyWeatherPoint]

    var weatherInfo: WMOWeatherInfo {
        WMOWeatherInfo.from(code: dominantWeatherCode, isNight: false)
    }
}

struct CurrentMarineConditions: Codable, Sendable {
    let temperatureC: Double
    let windSpeedKmh: Double
    let windGustsKmh: Double
    let windDirectionDeg: Double
    let weatherCode: Int
    let surfacePressureHpa: Double?
    let waveHeightMeters: Double?
    let wavePeriodSeconds: Double?
    let seaTemperatureC: Double?
    let oceanCurrentSpeedMs: Double?

    var weatherInfo: WMOWeatherInfo {
        let h = VietnameseLunarCalendar.vietnamCalendar.component(.hour, from: Date())
        return WMOWeatherInfo.from(code: weatherCode, isNight: h < 5 || h >= 18)
    }

    var windCompass: String {
        MarineWeatherBundle.compassDirection(from: windDirectionDeg)
    }

    var safety: FishingWeatherSafety {
        let wave = waveHeightMeters ?? 0.5
        if weatherCode >= 95 || windGustsKmh >= 45 || wave >= 1.8 {
            return .rough
        }
        if weatherCode >= 63 || windSpeedKmh >= 26 || wave >= 1.2 {
            return .caution
        }
        if windSpeedKmh <= 15 && wave <= 0.7 {
            return .ideal
        }
        return .good
    }
}

struct MarineWeatherBundle: Codable, Sendable {
    let locationKey: String
    let fetchedAt: Date
    let current: CurrentMarineConditions
    let dailyForecasts: [DailyWeatherForecast]

    var isStale: Bool {
        Date().timeIntervalSince(fetchedAt) > 3600 // 1 hour freshness window
    }

    func forecast(for date: Date) -> DailyWeatherForecast? {
        let key = MarineWeatherBundle.dayKey(from: date)
        return dailyForecasts.first(where: { $0.dateISO == key })
    }

    /// Returns 24 hourly live hydrodynamic sea-level points (meters above MSL) for a date when available.
    func liveHourlySeaLevel(for date: Date) -> [Int: Double]? {
        guard let day = forecast(for: date) else { return nil }
        var map: [Int: Double] = [:]
        for pt in day.hourlyPoints {
            if let sl = pt.seaLevelMslMeters {
                map[pt.hour] = sl
            }
        }
        return map.count >= 20 ? map : nil
    }

    func windowSummary(start: Date, end: Date) -> TripWindowWeatherSummary? {
        guard let day = forecast(for: start) else { return nil }
        let cal = VietnameseLunarCalendar.vietnamCalendar
        let startH = cal.component(.hour, from: start)
        let endH = max(startH, cal.component(.hour, from: end))
        let slots = day.hourlyPoints.filter { $0.hour >= startH && $0.hour <= endH }
        let active = slots.isEmpty ? day.hourlyPoints : slots
        guard !active.isEmpty else { return nil }

        let avgTemp = active.map(\.temperatureC).reduce(0, +) / Double(active.count)
        let maxWind = active.map(\.windSpeedKmh).max() ?? day.windSpeedMaxKmh
        let maxGust = active.map(\.windGustsKmh).max() ?? day.windGustsMaxKmh
        let maxRain = active.map(\.precipitationProbability).max() ?? day.precipitationProbabilityMax
        let waves = active.compactMap(\.waveHeightMeters)
        let maxWave = waves.max() ?? day.waveHeightMaxMeters
        let worstCode = active.map(\.weatherCode).max() ?? day.weatherCode
        let dir = active.first?.windDirectionDeg ?? day.windDirectionDominantDeg

        let safety: FishingWeatherSafety
        if worstCode >= 95 || maxGust >= 48 || (maxWave ?? 0.5) >= 1.8 {
            safety = .rough
        } else if worstCode >= 63 || maxWind >= 28 || (maxWave ?? 0.5) >= 1.2 || maxRain >= 75 {
            safety = .caution
        } else if maxWind <= 16 && (maxWave ?? 0.5) <= 0.75 && maxRain <= 25 {
            safety = .ideal
        } else {
            safety = .good
        }

        return TripWindowWeatherSummary(
            dateISO: day.dateISO,
            avgTempC: avgTemp,
            maxWindKmh: maxWind,
            maxGustsKmh: maxGust,
            windCompass: MarineWeatherBundle.compassDirection(from: dir),
            maxRainProb: maxRain,
            maxWaveMeters: maxWave,
            dominantWeatherCode: worstCode,
            safety: safety,
            hourlySlots: active
        )
    }

    static func dayKey(from date: Date) -> String {
        let c = VietnameseLunarCalendar.vietnamCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    static func compassDirection(from degrees: Double) -> String {
        let dirs = ["B", "ĐB", "Đ", "ĐN", "N", "TN", "T", "TB"]
        let normalized = ((degrees.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        let index = Int((normalized + 22.5) / 45.0) % 8
        return dirs[index]
    }
}

struct WMOWeatherInfo: Sendable {
    let title: String
    let symbolName: String
    let meteocon: MeteoconIcon

    static func from(code: Int, isNight: Bool) -> WMOWeatherInfo {
        let icon = MeteoconIcon.forWMO(code: code, isNight: isNight)
        switch code {
        case 0:
            return WMOWeatherInfo(title: isNight ? "Trời quang" : "Nắng đẹp", symbolName: isNight ? "moon.stars.fill" : "sun.max.fill", meteocon: icon)
        case 1, 2:
            return WMOWeatherInfo(title: "Ít mây", symbolName: isNight ? "cloud.moon.fill" : "cloud.sun.fill", meteocon: icon)
        case 3:
            return WMOWeatherInfo(title: "Nhiều mây", symbolName: "cloud.fill", meteocon: icon)
        case 45, 48:
            return WMOWeatherInfo(title: "Sương mù nhẹ", symbolName: "cloud.fog.fill", meteocon: icon)
        case 51, 53, 55:
            return WMOWeatherInfo(title: "Mưa phùn", symbolName: "cloud.drizzle.fill", meteocon: icon)
        case 61, 63, 80, 81:
            return WMOWeatherInfo(title: "Mưa rào", symbolName: "cloud.rain.fill", meteocon: icon)
        case 65, 82:
            return WMOWeatherInfo(title: "Mưa to", symbolName: "cloud.heavyrain.fill", meteocon: icon)
        case 95, 96, 99:
            return WMOWeatherInfo(title: "Mưa dông", symbolName: "cloud.bolt.rain.fill", meteocon: icon)
        default:
            return WMOWeatherInfo(title: "Có mây", symbolName: "cloud.sun.fill", meteocon: icon)
        }
    }
}

// MARK: - Open-Meteo Raw DTOs

private struct OpenMeteoForecastResponse: Decodable, Sendable {
    struct Current: Decodable, Sendable {
        let temperature_2m: Double?
        let wind_speed_10m: Double?
        let wind_gusts_10m: Double?
        let wind_direction_10m: Double?
        let weather_code: Int?
        let surface_pressure: Double?
    }
    struct Hourly: Decodable, Sendable {
        let time: [String]
        let temperature_2m: [Double?]
        let precipitation_probability: [Int?]
        let precipitation: [Double?]
        let weather_code: [Int?]
        let wind_speed_10m: [Double?]
        let wind_gusts_10m: [Double?]
        let wind_direction_10m: [Double?]
        let surface_pressure: [Double?]?
    }
    struct Daily: Decodable, Sendable {
        let time: [String]
        let weather_code: [Int?]
        let temperature_2m_max: [Double?]
        let temperature_2m_min: [Double?]
        let precipitation_sum: [Double?]
        let precipitation_probability_max: [Int?]
        let wind_speed_10m_max: [Double?]
        let wind_gusts_10m_max: [Double?]
        let wind_direction_10m_dominant: [Double?]
    }

    let current: Current?
    let hourly: Hourly?
    let daily: Daily?
}

private struct OpenMeteoMarineResponse: Decodable, Sendable {
    struct Current: Decodable, Sendable {
        let wave_height: Double?
        let wave_period: Double?
        let sea_surface_temperature: Double?
        let ocean_current_velocity: Double?
    }
    struct Hourly: Decodable, Sendable {
        let time: [String]
        let wave_height: [Double?]?
        let wave_period: [Double?]?
        let sea_surface_temperature: [Double?]?
        let sea_level_height_msl: [Double?]?
    }
    struct Daily: Decodable, Sendable {
        let time: [String]
        let wave_height_max: [Double?]?
        let wave_period_max: [Double?]?
    }

    let current: Current?
    let hourly: Hourly?
    let daily: Daily?
}

// MARK: - Offline-First Service

@MainActor
@Observable
final class MarineWeatherService {
    private(set) var bundles: [String: MarineWeatherBundle] = [:]
    private(set) var loadingKeys: Set<String> = []
    private(set) var isOfflineFallback: Bool = false
    private(set) var lastErrorMessage: String?

    private let cachePrefix = "connuoc_weather_cache_v2_"
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    static func cacheKey(latitude: Double, longitude: Double) -> String {
        String(format: "%.2f_%.2f", latitude, longitude)
    }

    func cachedBundle(latitude: Double, longitude: Double) -> MarineWeatherBundle? {
        let key = Self.cacheKey(latitude: latitude, longitude: longitude)
        if let mem = bundles[key] {
            return mem
        }
        if let disk = loadFromDisk(key: key) {
            bundles[key] = disk
            return disk
        }
        return nil
    }

    func isLoading(latitude: Double, longitude: Double) -> Bool {
        loadingKeys.contains(Self.cacheKey(latitude: latitude, longitude: longitude))
    }

    func refreshIfNeeded(
        latitude: Double,
        longitude: Double,
        marineLatitude: Double? = nil,
        marineLongitude: Double? = nil,
        force: Bool = false
    ) async {
        let key = Self.cacheKey(latitude: latitude, longitude: longitude)

        // Hydrate cache immediately so offline UI always shows last known forecast instantly
        if bundles[key] == nil, let disk = loadFromDisk(key: key) {
            bundles[key] = disk
        }

        if !force, let existing = bundles[key], !existing.isStale {
            return
        }

        if loadingKeys.contains(key) { return }
        loadingKeys.insert(key)
        defer { loadingKeys.remove(key) }

        let mLat = marineLatitude ?? latitude
        let mLon = marineLongitude ?? (longitude + 0.03)

        do {
            async let weatherTask = fetchWeather(latitude: latitude, longitude: longitude)
            async let marineTask = fetchMarineSafe(latitude: mLat, longitude: mLon)

            let weather = try await weatherTask
            let marine = await marineTask

            if let bundle = Self.merge(key: key, weather: weather, marine: marine) {
                bundles[key] = bundle
                saveToDisk(bundle: bundle, key: key)
                isOfflineFallback = false
                lastErrorMessage = nil
            }
        } catch {
            isOfflineFallback = true
            lastErrorMessage = "Đang dùng dữ liệu ngoại tuyến"
        }
    }

    // MARK: - Networking

    private func fetchWeather(latitude: Double, longitude: Double) async throws -> OpenMeteoForecastResponse {
        guard var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast") else {
            throw URLError(.badURL)
        }
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,wind_speed_10m,wind_gusts_10m,wind_direction_10m,surface_pressure"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,precipitation,weather_code,wind_speed_10m,wind_gusts_10m,wind_direction_10m,surface_pressure"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant"),
            URLQueryItem(name: "forecast_days", value: "16"),
            URLQueryItem(name: "timezone", value: "Asia/Ho_Chi_Minh")
        ]
        guard let url = comps.url else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: data)
    }

    private func fetchMarineSafe(latitude: Double, longitude: Double) async -> OpenMeteoMarineResponse? {
        guard var comps = URLComponents(string: "https://marine-api.open-meteo.com/v1/marine") else {
            return nil
        }
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "wave_height,wave_period,sea_surface_temperature,ocean_current_velocity"),
            URLQueryItem(name: "hourly", value: "wave_height,wave_period,sea_surface_temperature,sea_level_height_msl"),
            URLQueryItem(name: "daily", value: "wave_height_max,wave_period_max"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "cell_selection", value: "nearest"),
            URLQueryItem(name: "timezone", value: "Asia/Ho_Chi_Minh")
        ]
        guard let url = comps.url else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return try JSONDecoder().decode(OpenMeteoMarineResponse.self, from: data)
        } catch {
            return nil
        }
    }

    private static func safeElement<T>(_ array: [T?]?, at index: Int) -> T? {
        guard let array, array.indices.contains(index) else { return nil }
        return array[index]
    }

    private static func merge(
        key: String,
        weather: OpenMeteoForecastResponse,
        marine: OpenMeteoMarineResponse?
    ) -> MarineWeatherBundle? {
        guard let daily = weather.daily else { return nil }

        // Index marine hourly by ISO timestamp
        var marineHourlyMap: [String: (wave: Double?, period: Double?, seaTemp: Double?, seaLevel: Double?)] = [:]
        if let mh = marine?.hourly {
            for idx in mh.time.indices {
                let t = mh.time[idx]
                let w = safeElement(mh.wave_height, at: idx)
                let p = safeElement(mh.wave_period, at: idx)
                let st = safeElement(mh.sea_surface_temperature, at: idx)
                let sl = safeElement(mh.sea_level_height_msl, at: idx)
                marineHourlyMap[t] = (w, p, st, sl)
            }
        }

        // Index marine daily by yyyy-MM-dd
        var marineDailyMap: [String: (waveMax: Double?, periodMax: Double?)] = [:]
        if let md = marine?.daily {
            for idx in md.time.indices {
                let d = md.time[idx]
                let wm = safeElement(md.wave_height_max, at: idx)
                let pm = safeElement(md.wave_period_max, at: idx)
                marineDailyMap[d] = (wm, pm)
            }
        }

        // Group hourly points by date prefix "yyyy-MM-dd"
        var hourlyByDay: [String: [HourlyWeatherPoint]] = [:]
        if let wh = weather.hourly {
            for idx in wh.time.indices {
                let iso = wh.time[idx]
                let datePart = String(iso.prefix(10))
                let hourPart = Int(iso.dropFirst(11).prefix(2)) ?? 0
                let mSlot = marineHourlyMap[iso]

                let point = HourlyWeatherPoint(
                    timeISO: iso,
                    hour: hourPart,
                    temperatureC: safeElement(wh.temperature_2m, at: idx) ?? 27.0,
                    precipitationProbability: safeElement(wh.precipitation_probability, at: idx) ?? 0,
                    precipitationMm: safeElement(wh.precipitation, at: idx) ?? 0,
                    weatherCode: safeElement(wh.weather_code, at: idx) ?? 1,
                    windSpeedKmh: safeElement(wh.wind_speed_10m, at: idx) ?? 10.0,
                    windGustsKmh: safeElement(wh.wind_gusts_10m, at: idx) ?? 15.0,
                    windDirectionDeg: safeElement(wh.wind_direction_10m, at: idx) ?? 45.0,
                    surfacePressureHpa: safeElement(wh.surface_pressure, at: idx),
                    waveHeightMeters: mSlot?.wave,
                    wavePeriodSeconds: mSlot?.period,
                    seaTemperatureC: mSlot?.seaTemp,
                    seaLevelMslMeters: mSlot?.seaLevel
                )
                hourlyByDay[datePart, default: []].append(point)
            }
        }

        var dailyList: [DailyWeatherForecast] = []
        dailyList.reserveCapacity(daily.time.count)
        for idx in daily.time.indices {
            let d = daily.time[idx]
            let mDay = marineDailyMap[d]
            let item = DailyWeatherForecast(
                dateISO: d,
                weatherCode: safeElement(daily.weather_code, at: idx) ?? 1,
                tempMinC: safeElement(daily.temperature_2m_min, at: idx) ?? 23.0,
                tempMaxC: safeElement(daily.temperature_2m_max, at: idx) ?? 30.0,
                precipitationSumMm: safeElement(daily.precipitation_sum, at: idx) ?? 0,
                precipitationProbabilityMax: safeElement(daily.precipitation_probability_max, at: idx) ?? 15,
                windSpeedMaxKmh: safeElement(daily.wind_speed_10m_max, at: idx) ?? 14.0,
                windGustsMaxKmh: safeElement(daily.wind_gusts_10m_max, at: idx) ?? 20.0,
                windDirectionDominantDeg: safeElement(daily.wind_direction_10m_dominant, at: idx) ?? 45.0,
                waveHeightMaxMeters: mDay?.waveMax,
                wavePeriodMaxSeconds: mDay?.periodMax,
                hourlyPoints: hourlyByDay[d] ?? []
            )
            dailyList.append(item)
        }

        let current = CurrentMarineConditions(
            temperatureC: weather.current?.temperature_2m ?? dailyList.first?.tempMaxC ?? 27.0,
            windSpeedKmh: weather.current?.wind_speed_10m ?? dailyList.first?.windSpeedMaxKmh ?? 12.0,
            windGustsKmh: weather.current?.wind_gusts_10m ?? dailyList.first?.windGustsMaxKmh ?? 18.0,
            windDirectionDeg: weather.current?.wind_direction_10m ?? 45.0,
            weatherCode: weather.current?.weather_code ?? dailyList.first?.weatherCode ?? 1,
            surfacePressureHpa: weather.current?.surface_pressure,
            waveHeightMeters: marine?.current?.wave_height ?? dailyList.first?.waveHeightMaxMeters,
            wavePeriodSeconds: marine?.current?.wave_period ?? dailyList.first?.wavePeriodMaxSeconds,
            seaTemperatureC: marine?.current?.sea_surface_temperature,
            oceanCurrentSpeedMs: marine?.current?.ocean_current_velocity
        )

        return MarineWeatherBundle(
            locationKey: key,
            fetchedAt: Date(),
            current: current,
            dailyForecasts: dailyList
        )
    }

    // MARK: - Local Cache Persistence

    func clearCache() {
        bundles.removeAll()
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(cachePrefix) {
            defaults.removeObject(forKey: key)
        }
    }

    private func saveToDisk(bundle: MarineWeatherBundle, key: String) {
        if let data = try? JSONEncoder().encode(bundle) {
            UserDefaults.standard.set(data, forKey: cachePrefix + key)
        }
    }

    private func loadFromDisk(key: String) -> MarineWeatherBundle? {
        guard let data = UserDefaults.standard.data(forKey: cachePrefix + key) else { return nil }
        return try? JSONDecoder().decode(MarineWeatherBundle.self, from: data)
    }
}
