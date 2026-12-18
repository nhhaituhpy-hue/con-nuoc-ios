import Foundation

struct LunarDate: Equatable, Hashable, Sendable {
    let day: Int
    let month: Int
    let year: Int
    let isLeapMonth: Bool
    let julianDay: Int
    let moonAgeDays: Double

    /// Short compact display for calendar grid cells (e.g. "M1/11", "Rằm", "15", "28").
    var compactLabel: String {
        if day == 1 {
            return isLeapMonth ? "1/\(month)N" : "1/\(month)"
        }
        if day == 15 {
            return "Rằm"
        }
        return "\(day)"
    }

    /// Standard Vietnamese display (e.g. "Mùng 10 tháng 11 ÂL").
    var fullVietnameseString: String {
        let dayPrefix = day <= 10 ? "Mùng \(day)" : "Ngày \(day)"
        let monthLabel: String
        switch month {
        case 1: monthLabel = "Giêng"
        case 12: monthLabel = "Chạp"
        default: monthLabel = "\(month)"
        }
        let leapSuffix = isLeapMonth ? " (nhuận)" : ""
        return "\(dayPrefix) tháng \(monthLabel)\(leapSuffix) ÂL"
    }

    var shortSlashString: String {
        "\(day)/\(month)\(isLeapMonth ? "N" : "") ÂL"
    }

    var canChiYear: String {
        let can = ["Canh", "Tân", "Nhâm", "Quý", "Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ"]
        let chi = ["Thân", "Dậu", "Tuất", "Hợi", "Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi"]
        let canIndex = ((year % 10) + 10) % 10
        let chiIndex = ((year % 12) + 12) % 12
        return "\(can[canIndex]) \(chi[chiIndex])"
    }

    var canChiDay: String {
        let can = ["Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý"]
        let chi = ["Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi"]
        let canIdx = (julianDay + 9) % 10
        let chiIdx = (julianDay + 1) % 12
        return "\(can[canIdx]) \(chi[chiIdx])"
    }

    /// Illumination percentage from 0.0 (New Moon) to 1.0 (Full Moon).
    var illuminationFraction: Double {
        let synodicMonth = 29.530588853
        let phaseAngle = (moonAgeDays / synodicMonth) * 2.0 * .pi
        return (1.0 - cos(phaseAngle)) / 2.0
    }

    var moonPhaseName: String {
        switch day {
        case 1, 29, 30: return "Trăng non (Sóc)"
        case 2...6: return "Trăng lưỡi liềm đầu tháng"
        case 7...9: return "Thượng huyền"
        case 10...13: return "Trăng khuyết đầu tháng"
        case 14...16: return "Trăng tròn (Rằm)"
        case 17...21: return "Trăng khuyết cuối tháng"
        case 22...24: return "Hạ huyền"
        default: return "Trăng tàn cuối tháng"
        }
    }

    var moonPhaseSymbol: String {
        switch day {
        case 1, 30: return "moonphase.new.moon"
        case 2...6: return "moonphase.waxing.crescent"
        case 7...9: return "moonphase.first.quarter"
        case 10...13: return "moonphase.waxing.gibbous"
        case 14...16: return "moonphase.full.moon"
        case 17...21: return "moonphase.waning.gibbous"
        case 22...24: return "moonphase.last.quarter"
        default: return "moonphase.waning.crescent"
        }
    }

    var meteoconMoon: MeteoconIcon {
        MeteoconIcon.forLunarDay(day)
    }

    /// Vietnamese folk fishing rule for traditional "ngày nước xấu / nước ròng" per lunar month.
    var isTraditionalBadTideDay: Bool {
        switch month {
        case 1, 7: return [5, 19].contains(day)
        case 2, 8: return [3, 17, 29].contains(day)
        case 3, 9: return [13, 27].contains(day)
        case 4, 10: return [11, 25].contains(day)
        case 5, 11: return [9, 23].contains(day)
        case 6, 12: return [7, 21].contains(day)
        default: return false
        }
    }
}

/// Exact Vietnamese Lunar Calendar (UTC+7) using Ho Ngoc Duc's astronomical algorithm (Jean Meeus).
enum VietnameseLunarCalendar {
    private static let vietnamTimeZoneHours: Double = 7.0
    private static let synodicMonth: Double = 29.530588853

    static var vietnamCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")
            ?? TimeZone(secondsFromGMT: 7 * 3600)
            ?? .current
        cal.firstWeekday = 2 // Monday first (matches Dribbble M-S layout)
        return cal
    }

    static func lunarDate(from solarDate: Date) -> LunarDate {
        let cal = vietnamCalendar
        let comps = cal.dateComponents([.day, .month, .year], from: solarDate)
        let dd = comps.day ?? 1
        let mm = comps.month ?? 1
        let yy = comps.year ?? 2026
        return convertSolarToLunar(day: dd, month: mm, year: yy, timeZone: vietnamTimeZoneHours)
    }

    static func convertSolarToLunar(day dd: Int, month mm: Int, year yy: Int, timeZone: Double = 7.0) -> LunarDate {
        let dayNumber = julianDayFromDate(day: dd, month: mm, year: yy)
        let k = Int((Double(dayNumber) - 2415021.076998695) / synodicMonth)
        var monthStart = getNewMoonDay(k: k + 1, timeZone: timeZone)
        var newMoonJD = newMoon(k: k + 1)
        if monthStart > dayNumber {
            monthStart = getNewMoonDay(k: k, timeZone: timeZone)
            newMoonJD = newMoon(k: k)
        }

        var a11 = getLunarMonth11(year: yy, timeZone: timeZone)
        var b11 = a11
        var lunarYear: Int
        if a11 >= monthStart {
            lunarYear = yy
            a11 = getLunarMonth11(year: yy - 1, timeZone: timeZone)
        } else {
            lunarYear = yy + 1
            b11 = getLunarMonth11(year: yy + 1, timeZone: timeZone)
        }

        let lunarDay = dayNumber - monthStart + 1
        let diff = Int(Double(monthStart - a11) / 29.0)
        var lunarLeap = false
        var lunarMonth = diff + 11

        if b11 - a11 > 365 {
            let leapMonthDiff = getLeapMonthOffset(a11: a11, timeZone: timeZone)
            if diff >= leapMonthDiff {
                lunarMonth = diff + 10
                if diff == leapMonthDiff {
                    lunarLeap = true
                }
            }
        }

        if lunarMonth > 12 {
            lunarMonth -= 12
        }
        if lunarMonth >= 11 && diff < 4 {
            lunarYear -= 1
        }

        // Exact moon age at local noon
        let localNoonJD = Double(dayNumber) - timeZone / 24.0
        let rawAge = localNoonJD - newMoonJD
        let moonAge = max(0, min(synodicMonth, rawAge))

        return LunarDate(
            day: lunarDay,
            month: lunarMonth,
            year: lunarYear,
            isLeapMonth: lunarLeap,
            julianDay: dayNumber,
            moonAgeDays: moonAge
        )
    }

    // MARK: - Astronomical Internals

    static func julianDayFromDate(day dd: Int, month mm: Int, year yy: Int) -> Int {
        let a = (14 - mm) / 12
        let y = yy + 4800 - a
        let m = mm + 12 * a - 3
        var jd = dd + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
        if jd < 2299161 {
            jd = dd + (153 * m + 2) / 5 + 365 * y + y / 4 - 32083
        }
        return jd
    }

    private static func newMoon(k: Int) -> Double {
        let kf = Double(k)
        let T = kf / 1236.85
        let T2 = T * T
        let T3 = T2 * T
        let dr = Double.pi / 180.0

        var jd1 = 2415020.75933 + 29.53058868 * kf + 0.0001178 * T2 - 0.000000155 * T3
        jd1 += 0.00033 * sin((166.56 + 132.87 * T - 0.009173 * T2) * dr)

        let M = 359.2242 + 29.10535608 * kf - 0.0000333 * T2 - 0.00000347 * T3
        let Mpr = 306.0253 + 385.81691806 * kf + 0.0107306 * T2 + 0.00001236 * T3
        let F = 21.2964 + 390.67050646 * kf - 0.0016528 * T2 - 0.00000239 * T3

        var c1 = (0.1734 - 0.000393 * T) * sin(M * dr) + 0.0021 * sin(2 * dr * M)
        c1 -= 0.4068 * sin(Mpr * dr) + 0.0161 * sin(dr * 2 * Mpr)
        c1 -= 0.0004 * sin(dr * 3 * Mpr)
        c1 += 0.0104 * sin(dr * 2 * F) - 0.0051 * sin(dr * (M + Mpr))
        c1 -= 0.0074 * sin(dr * (M - Mpr)) + 0.0004 * sin(dr * (2 * F + M))
        c1 -= 0.0004 * sin(dr * (2 * F - M)) - 0.0006 * sin(dr * (2 * F + Mpr))
        c1 += 0.0010 * sin(dr * (2 * F - Mpr)) + 0.0005 * sin(dr * (2 * Mpr + M))

        let deltaT: Double
        if T < -11 {
            deltaT = 0.001 + 0.000839 * T + 0.0002261 * T2 - 0.00000845 * T3 - 0.000000081 * T * T3
        } else {
            deltaT = -0.000278 + 0.000265 * T + 0.000262 * T2
        }

        return jd1 + c1 - deltaT
    }

    private static func sunLongitude(jdn: Double) -> Double {
        let T = (jdn - 2451545.0) / 36525.0
        let T2 = T * T
        let dr = Double.pi / 180.0
        let M = 357.52910 + 35999.05030 * T - 0.0001559 * T2 - 0.00000048 * T * T2
        let L0 = 280.46645 + 36000.76983 * T + 0.0003032 * T2
        var DL = (1.914600 - 0.004817 * T - 0.000014 * T2) * sin(dr * M)
        DL += (0.019993 - 0.000101 * T) * sin(dr * 2 * M) + 0.000290 * sin(dr * 3 * M)
        var L = (L0 + DL) * dr
        L = L - Double.pi * 2.0 * floor(L / (Double.pi * 2.0))
        return L
    }

    private static func getSunLongitude(dayNumber: Int, timeZone: Double) -> Int {
        Int(sunLongitude(jdn: Double(dayNumber) - 0.5 - timeZone / 24.0) / Double.pi * 6.0)
    }

    private static func getNewMoonDay(k: Int, timeZone: Double) -> Int {
        Int(floor(newMoon(k: k) + 0.5 + timeZone / 24.0))
    }

    private static func getLunarMonth11(year yy: Int, timeZone: Double) -> Int {
        let off = julianDayFromDate(day: 31, month: 12, year: yy) - 2415021
        let k = Int(Double(off) / synodicMonth)
        var nm = getNewMoonDay(k: k, timeZone: timeZone)
        let sunLong = getSunLongitude(dayNumber: nm, timeZone: timeZone)
        if sunLong >= 9 {
            nm = getNewMoonDay(k: k - 1, timeZone: timeZone)
        }
        return nm
    }

    private static func getLeapMonthOffset(a11: Int, timeZone: Double) -> Int {
        let k = Int((Double(a11) - 2415021.076998695) / synodicMonth + 0.5)
        var last = 0
        var i = 1
        var arc = getSunLongitude(dayNumber: getNewMoonDay(k: k + i, timeZone: timeZone), timeZone: timeZone)
        repeat {
            last = arc
            i += 1
            arc = getSunLongitude(dayNumber: getNewMoonDay(k: k + i, timeZone: timeZone), timeZone: timeZone)
        } while arc != last && i < 14
        return i - 1
    }
}
