import SwiftUI
import SwiftData

/// Root shell coordinating the 4 primary tabs, shared tracked location (default Vũng Rô / Đầm Môn),
/// floating Dribbble Liquid Glass dock, weather prefetching, and trip/location modal flows.
struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: [SortDescriptor(\FishingLocation.sortOrder), SortDescriptor(\FishingLocation.createdAt)])
    private var locations: [FishingLocation]

    @Query(sort: [SortDescriptor(\FishingSpot.createdAt, order: .reverse)])
    private var spots: [FishingSpot]

    @Query(sort: [SortDescriptor(\FishingTrip.startDate, order: .reverse)])
    private var trips: [FishingTrip]

    @State private var selectedTab: AppTab = .calendar
    @State private var selectedLocation: FishingLocation? = nil
    @State private var weatherService = MarineWeatherService()
    @State private var locationManager = LocationManager()

    @State private var tripComposerContext: TripComposerContext? = nil
    @State private var inspectedTrip: FishingTrip? = nil
    @State private var showAddLocationSheet: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            AmbientOceanBackdrop()

            Group {
                switch selectedTab {
                case .dashboard:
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
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                                selectedTab = .history
                            }
                        }
                    )

                case .calendar:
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

                case .spots:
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

                case .history:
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
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            FloatingGlassTabBar(selectedTab: $selectedTab) {
                tripComposerContext = TripComposerContext(date: Date(), spot: nil)
            }
        }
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
