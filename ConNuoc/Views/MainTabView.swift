import SwiftUI
import SwiftData

/// Root shell coordinating the 4 primary tabs with lazy-keep-alive mounting
/// so MapKit, Calendar, Dashboard, and History switch instantaneously at 120fps
/// with zero view teardown or map tile reload lag.
struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: [SortDescriptor(\FishingLocation.sortOrder), SortDescriptor(\FishingLocation.createdAt)])
    private var locations: [FishingLocation]

    @Query(sort: [SortDescriptor(\FishingSpot.createdAt, order: .reverse)])
    private var spots: [FishingSpot]

    @Query(sort: [SortDescriptor(\FishingTrip.startDate, order: .reverse)])
    private var trips: [FishingTrip]

    @State private var selectedTab: AppTab = .calendar
    @State private var mountedTabs: Set<AppTab> = [.calendar]
    @State private var selectedLocation: FishingLocation? = nil
    @State private var weatherService = MarineWeatherService()
    @State private var locationManager = LocationManager()

    @State private var tripComposerContext: TripComposerContext? = nil
    @State private var inspectedTrip: FishingTrip? = nil
    @State private var showAddLocationSheet: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            AmbientOceanBackdrop()

            ZStack {
                if mountedTabs.contains(.dashboard) {
                    DashboardView(
                        locations: locations,
                        selectedLocation: $selectedLocation,
                        trips: trips,
                        spots: spots,
                        weatherService: weatherService,
                        onCreateTripForDate: { date in
                            tripComposerContext = TripComposerContext(date: date, spot: nil)
                        },
                        onSelectTrip: { trip in
                            inspectedTrip = trip
                        },
                        onOpenAddLocation: {
                            showAddLocationSheet = true
                        },
                        onSwitchToHistory: {
                            switchTab(.history)
                        }
                    )
                    .opacity(selectedTab == .dashboard ? 1 : 0)
                    .allowsHitTesting(selectedTab == .dashboard)
                    .zIndex(selectedTab == .dashboard ? 1 : 0)
                }

                if mountedTabs.contains(.calendar) {
                    FishingCalendarView(
                        locations: locations,
                        selectedLocation: $selectedLocation,
                        trips: trips,
                        weatherService: weatherService,
                        onCreateTripForDate: { date in
                            tripComposerContext = TripComposerContext(date: date, spot: nil)
                        },
                        onSelectTrip: { trip in
                            inspectedTrip = trip
                        },
                        onOpenAddLocation: {
                            showAddLocationSheet = true
                        }
                    )
                    .opacity(selectedTab == .calendar ? 1 : 0)
                    .allowsHitTesting(selectedTab == .calendar)
                    .zIndex(selectedTab == .calendar ? 1 : 0)
                }

                if mountedTabs.contains(.spots) {
                    SpotsMapView(
                        locations: locations,
                        selectedLocation: $selectedLocation,
                        spots: spots,
                        trips: trips,
                        locationManager: locationManager,
                        onCreateTripAtSpot: { spot in
                            tripComposerContext = TripComposerContext(date: Date(), spot: spot)
                        },
                        onSelectTrip: { trip in
                            inspectedTrip = trip
                        }
                    )
                    .opacity(selectedTab == .spots ? 1 : 0)
                    .allowsHitTesting(selectedTab == .spots)
                    .zIndex(selectedTab == .spots ? 1 : 0)
                }

                if mountedTabs.contains(.history) {
                    TripHistoryView(
                        locations: locations,
                        trips: trips,
                        onSelectTrip: { trip in
                            inspectedTrip = trip
                        },
                        onCreateTrip: {
                            tripComposerContext = TripComposerContext(date: Date(), spot: nil)
                        }
                    )
                    .opacity(selectedTab == .history ? 1 : 0)
                    .allowsHitTesting(selectedTab == .history)
                    .zIndex(selectedTab == .history ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeOut(duration: 0.16), value: selectedTab)

            FloatingGlassTabBar(
                selectedTab: Binding(
                    get: { selectedTab },
                    set: { switchTab($0) }
                )
            ) {
                tripComposerContext = TripComposerContext(date: Date(), spot: nil)
            }
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
        .onAppear {
            SampleDataSeeder.seedDefaultLocationsIfNeeded(context: modelContext)
            if selectedLocation == nil {
                selectedLocation = locations.first
            }
            prefetchWeatherForActiveLocation()
        }
        .onChange(of: locations.count) { _, _ in
            if selectedLocation == nil {
                selectedLocation = locations.first
                prefetchWeatherForActiveLocation()
            }
        }
        .onChange(of: selectedLocation?.id) { _, _ in
            prefetchWeatherForActiveLocation()
        }
        .sheet(item: $tripComposerContext) { ctx in
            TripEditorView(
                locations: locations,
                weatherService: weatherService,
                locationManager: locationManager,
                editingTrip: nil,
                initialDate: ctx.date,
                initialLocation: selectedLocation ?? locations.first,
                initialSpot: ctx.spot
            )
            .presentationCornerRadius(32)
        }
        .sheet(item: $inspectedTrip) { trip in
            TripDetailView(
                trip: trip,
                locations: locations,
                weatherService: weatherService,
                locationManager: locationManager
            )
            .presentationCornerRadius(32)
        }
        .sheet(isPresented: $showAddLocationSheet) {
            AddLocationSheet(locationManager: locationManager) { created in
                selectedLocation = created
            }
            .presentationCornerRadius(30)
        }
    }

    private func switchTab(_ tab: AppTab) {
        if !mountedTabs.contains(tab) {
            mountedTabs.insert(tab)
        }
        withAnimation(.snappy(duration: 0.24)) {
            selectedTab = tab
        }
    }

    private func prefetchWeatherForActiveLocation() {
        guard let loc = selectedLocation ?? locations.first else { return }
        Task {
            await weatherService.refreshIfNeeded(
                latitude: loc.latitude,
                longitude: loc.longitude,
                marineLatitude: loc.marineLatitude,
                marineLongitude: loc.marineLongitude,
                force: false
            )
        }
    }
}

private struct TripComposerContext: Identifiable {
    let id = UUID()
    let date: Date
    let spot: FishingSpot?
}
