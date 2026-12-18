import SwiftUI

/// Monthly Solar + Vietnamese Lunar + Con Nước calendar card inspired directly by the Dribbble Calendar screen.
/// Shows solar day, compact lunar day underneath, tide category colored dot, obsidian selected circle,
/// and circular catch-photo thumbnails directly inside dates with logged fishing trips.
struct CalendarMonthGrid: View {
    @Environment(\.colorScheme) private var scheme

    @Binding var displayedMonth: Date
    @Binding var selectedDate: Date
    let trips: [FishingTrip]

    private let calendar = VietnameseLunarCalendar.vietnamCalendar
    private let weekdays = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    private var monthTitle: String {
        let comps = calendar.dateComponents([.month, .year], from: displayedMonth)
        return "Tháng \(comps.month ?? 1), \(comps.year ?? 2026)"
    }

    private var monthDays: [Date?] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
            let dayRange = calendar.range(of: .day, in: .month, for: displayedMonth)
        else { return [] }

        let firstDay = monthInterval.start
        // Convert weekday to Monday=0 ... Sunday=6
        let rawWeekday = calendar.component(.weekday, from: firstDay)
        let leadingBlanks = (rawWeekday + 5) % 7

        var cells: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in dayRange {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                cells.append(date)
            }
        }
        return cells
    }

    private var tripsByDayKey: [String: [FishingTrip]] {
        Dictionary(grouping: trips) { trip in
            MarineWeatherBundle.dayKey(from: trip.startDate)
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            // Card Header: "Tháng 12, 2026" + Month Navigation & "Hôm nay" Pill
            HStack(spacing: 8) {
                Text(monthTitle)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))

                Spacer()

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        displayedMonth = Date()
                        selectedDate = Date()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Tháng này")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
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

            // Weekday Header (T2 - CN)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdays, id: \.self) { wd in
                    Text(wd)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(wd == "CN" ? AppTheme.coralRed : AppTheme.secondaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                }
            }

            // Days Grid
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(monthDays.enumerated()), id: \.offset) { _, maybeDate in
                    if let date = maybeDate {
                        dayCell(for: date)
                    } else {
                        Color.clear.frame(height: 52)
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
                    Image(systemName: "camera.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.oceanBlue)
                    Text("Chuyến đi")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }
            }
            .padding(.top, 2)
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 28, elevated: true)
    }

    @ViewBuilder
    private func dayCell(for date: Date) -> some View {
        let dayNum = calendar.component(.day, from: date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        let lunar = VietnameseLunarCalendar.lunarDate(from: date)
        let tideCycle = TideCalculator.cycleCategory(for: lunar.day)
        let dayKey = MarineWeatherBundle.dayKey(from: date)
        let dayTrips = tripsByDayKey[dayKey] ?? []
        let firstPhoto = dayTrips.compactMap { $0.sortedPhotos.first }.first

        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                selectedDate = date
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(scheme == .dark ? Color.white : AppTheme.obsidian)
                            .frame(width: 38, height: 38)
                            .shadow(color: Color.black.opacity(0.18), radius: 6, y: 2)
                    } else if let photo = firstPhoto, let uiImage = PhotoStorageService.shared.loadThumbnail(named: photo.thumbnailFileName) {
                        // Dribbble motif: catch photo avatar embedded inside the date circle!
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 36, height: 36)
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .fill(Color.black.opacity(0.32))
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(AppTheme.primeGreen, lineWidth: 2)
                            )
                    } else if !dayTrips.isEmpty {
                        Circle()
                            .fill(AppTheme.oceanBlue.opacity(0.16))
                            .frame(width: 36, height: 36)
                            .overlay(
                                Circle().strokeBorder(AppTheme.oceanBlue.opacity(0.55), lineWidth: 1.5)
                            )
                    } else if isToday {
                        Circle()
                            .strokeBorder(AppTheme.primaryInk(for: scheme), lineWidth: 1.5)
                            .frame(width: 36, height: 36)
                    }

                    VStack(spacing: 0) {
                        Text("\(dayNum)")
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
                .frame(height: 40)

                // Tide Status Dot underneath (Exact Dribbble green/red dot cadence)
                HStack(spacing: 3) {
                    Circle()
                        .fill(AppTheme.dotColor(for: tideCycle))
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
                .frame(width: 28, height: 28)
                .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
        }
        .buttonStyle(.plain)
    }

    private func shiftMonth(by value: Int) {
        if let next = calendar.date(byAdding: .month, value: value, to: displayedMonth) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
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
