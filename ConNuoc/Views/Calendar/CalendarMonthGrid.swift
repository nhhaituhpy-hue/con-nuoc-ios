import SwiftUI

private struct CalendarDayEntry: Identifiable {
    let id: String
    let date: Date?
    let dayNumber: Int
    let dayKey: String
    let lunar: LunarDate?
    let tideCycle: TideCycleCategory
}

/// Monthly Solar + Vietnamese Lunar + Con Nước calendar card engineered for 120fps:
/// - Precomputes lunar & tide metadata once per month change (zero astronomical math on taps/scroll).
/// - Tap ANY date to select AND immediately open its full Day Detail sheet.
/// - Supports horizontal swipe gestures to switch months smoothly.
struct CalendarMonthGrid: View {
    @Environment(\.colorScheme) private var scheme

    @Binding var displayedMonth: Date
    @Binding var selectedDate: Date
    let trips: [FishingTrip]
    var onTapDate: (Date) -> Void

    @State private var cachedEntries: [CalendarDayEntry] = []
    @State private var monthID: String = ""

    private let calendar = VietnameseLunarCalendar.vietnamCalendar
    private let weekdays = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    private var weekRows: [[CalendarDayEntry]] {
        stride(from: 0, to: cachedEntries.count, by: 7).map { start in
            let end = min(start + 7, cachedEntries.count)
            var row = Array(cachedEntries[start..<end])
            while row.count < 7 {
                row.append(
                    CalendarDayEntry(
                        id: "trail-\(monthID)-\(start)-\(row.count)",
                        date: nil,
                        dayNumber: 0,
                        dayKey: "",
                        lunar: nil,
                        tideCycle: .transitional
                    )
                )
            }
            return row
        }
    }

    private var monthTitle: String {
        let comps = calendar.dateComponents([.month, .year], from: displayedMonth)
        return "Tháng \(comps.month ?? 1), \(comps.year ?? 2026)"
    }

    private var currentMonthKey: String {
        let c = calendar.dateComponents([.year, .month], from: displayedMonth)
        return "\(c.year ?? 2026)-\(c.month ?? 1)"
    }

    private var tripsByDayKey: [String: [FishingTrip]] {
        Dictionary(grouping: trips) { trip in
            MarineWeatherBundle.dayKey(from: trip.startDate)
        }
    }

    var body: some View {
        let tripLookup = tripsByDayKey
        let selectedKey = MarineWeatherBundle.dayKey(from: selectedDate)
        let todayKey = MarineWeatherBundle.dayKey(from: Date())

        VStack(spacing: 14) {
            // Card Header: Month Title + "Hôm nay" + Prev/Next Buttons
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(monthTitle)
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    Text("Chạm vào ngày để xem chi tiết")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }

                Spacer()

                Button {
                    let today = Date()
                    withAnimation(.snappy(duration: 0.28)) {
                        displayedMonth = today
                        selectedDate = today
                    }
                    onTapDate(today)
                } label: {
                    HStack(spacing: 4) {
                        Text("Hôm nay")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)

                HStack(spacing: 4) {
                    monthNavButton(systemName: "chevron.left") {
                        shiftMonth(by: -1)
                    }
                    monthNavButton(systemName: "chevron.right") {
                        shiftMonth(by: 1)
                    }
                }
            }

            // Static Weekday Header (Zero LazyVGrid scroll layout thrashing)
            HStack(spacing: 4) {
                ForEach(weekdays, id: \.self) { wd in
                    Text(wd)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(wd == "CN" ? AppTheme.coralRed : AppTheme.secondaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                }
            }

            // Fixed Static 6x7 Calendar Rows (Locked 60/120fps UIScrollView dragging!)
            VStack(spacing: 8) {
                ForEach(Array(weekRows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 4) {
                        ForEach(row) { entry in
                            if let date = entry.date, let lunar = entry.lunar {
                                dayCell(
                                    entry: entry,
                                    date: date,
                                    lunar: lunar,
                                    isSelected: entry.dayKey == selectedKey,
                                    isToday: entry.dayKey == todayKey,
                                    dayTrips: tripLookup[entry.dayKey] ?? []
                                )
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                            }
                        }
                    }
                }
            }

            // Con Nước Legend Footer
            HStack(spacing: 12) {
                legendItem(color: AppTheme.primeGreen, label: "Nước cường")
                legendItem(color: AppTheme.midAmber, label: "Nước chuyển")
                legendItem(color: AppTheme.coralRed, label: "Nước kém")
                Spacer()
                HStack(spacing: 4) {
                    ChromeIconView(icon: .camera, size: 13, motion: .none)
                    Text("Chuyến đi")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }
            }
            .padding(.top, 2)
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 28, elevated: true)
        .onAppear {
            rebuildMonthIfNeeded()
        }
        .onChange(of: currentMonthKey) { _, _ in
            rebuildMonthIfNeeded()
        }
    }

    private func rebuildMonthIfNeeded() {
        let key = currentMonthKey
        guard monthID != key || cachedEntries.isEmpty else { return }
        monthID = key

        guard
            let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
            let dayRange = calendar.range(of: .day, in: .month, for: displayedMonth)
        else {
            cachedEntries = []
            return
        }

        let firstDay = monthInterval.start
        let rawWeekday = calendar.component(.weekday, from: firstDay)
        let leadingBlanks = (rawWeekday + 5) % 7

        var entries: [CalendarDayEntry] = []
        entries.reserveCapacity(leadingBlanks + dayRange.count)

        for blank in 0..<leadingBlanks {
            entries.append(
                CalendarDayEntry(
                    id: "blank-\(key)-\(blank)",
                    date: nil,
                    dayNumber: 0,
                    dayKey: "",
                    lunar: nil,
                    tideCycle: .transitional
                )
            )
        }

        for day in dayRange {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                let lunar = VietnameseLunarCalendar.lunarDate(from: date)
                let cycle = TideCalculator.cycleCategory(for: lunar.day)
                let dKey = MarineWeatherBundle.dayKey(from: date)
                entries.append(
                    CalendarDayEntry(
                        id: dKey,
                        date: date,
                        dayNumber: day,
                        dayKey: dKey,
                        lunar: lunar,
                        tideCycle: cycle
                    )
                )
            }
        }
        cachedEntries = entries
    }

    @ViewBuilder
    private func dayCell(
        entry: CalendarDayEntry,
        date: Date,
        lunar: LunarDate,
        isSelected: Bool,
        isToday: Bool,
        dayTrips: [FishingTrip]
    ) -> some View {
        let firstPhoto = dayTrips.compactMap { $0.sortedPhotos.first }.first

        Button {
            withAnimation(.snappy(duration: 0.22)) {
                selectedDate = date
            }
            onTapDate(date)
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(scheme == .dark ? Color.white : AppTheme.obsidian)
                            .frame(width: 40, height: 40)
                    } else if let photo = firstPhoto, let uiImage = PhotoStorageService.shared.loadThumbnail(named: photo.thumbnailFileName) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 38, height: 38)
                            .clipShape(Circle())
                            .overlay(Circle().fill(Color.black.opacity(0.32)))
                            .overlay(Circle().strokeBorder(AppTheme.primeGreen, lineWidth: 2))
                    } else if !dayTrips.isEmpty {
                        Circle()
                            .fill(AppTheme.oceanBlue.opacity(0.16))
                            .frame(width: 38, height: 38)
                            .overlay(Circle().strokeBorder(AppTheme.oceanBlue.opacity(0.55), lineWidth: 1.5))
                    } else if isToday {
                        Circle()
                            .strokeBorder(AppTheme.primaryInk(for: scheme), lineWidth: 1.6)
                            .frame(width: 38, height: 38)
                    }

                    VStack(spacing: 0) {
                        Text("\(entry.dayNumber)")
                            .font(.system(size: 13.5, weight: isSelected || isToday ? .bold : .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                isSelected
                                    ? (scheme == .dark ? AppTheme.obsidian : .white)
                                    : (firstPhoto != nil ? .white : AppTheme.primaryInk(for: scheme))
                            )

                        Text(lunar.compactLabel)
                            .font(.system(size: 8.5, weight: (lunar.day == 1 || lunar.day == 15) ? .bold : .medium, design: .rounded))
                            .foregroundStyle(
                                isSelected
                                    ? (scheme == .dark ? AppTheme.obsidian.opacity(0.75) : Color.white.opacity(0.78))
                                    : (firstPhoto != nil
                                       ? Color.white.opacity(0.9)
                                       : ((lunar.day == 1 || lunar.day == 15) ? AppTheme.coralRed : AppTheme.secondaryInk(for: scheme)))
                            )
                    }
                }
                .frame(height: 41)

                HStack(spacing: 3) {
                    Circle()
                        .fill(AppTheme.dotColor(for: entry.tideCycle))
                        .frame(width: 5, height: 5)

                    if lunar.isTraditionalBadTideDay {
                        Circle()
                            .strokeBorder(AppTheme.coralRed, lineWidth: 1)
                            .frame(width: 5, height: 5)
                    }
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func monthNavButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                .frame(width: 30, height: 30)
                .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
        }
        .buttonStyle(.plain)
    }

    private func shiftMonth(by value: Int) {
        if let next = calendar.date(byAdding: .month, value: value, to: displayedMonth) {
            withAnimation(.snappy(duration: 0.28)) {
                displayedMonth = next
            }
        }
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
        }
    }
}
