import Foundation
import SwiftData
import MultipeerConnectivity
import SwiftUI
import UniformTypeIdentifiers
import UIKit

// MARK: - Portable Sync Package (Used by Auto Peer-to-Peer Sync & iCloud Drive Backup)

struct FishingSyncPackage: Codable, Sendable {
    var version: Int = 1
    var senderDeviceName: String
    var senderDeviceID: String
    var exportedAt: Date
    var locations: [SyncedLocationDTO]
    var spots: [SyncedSpotDTO]
    var trips: [SyncedTripDTO]
    var photos: [SyncedPhotoDTO]
    var deletedLocationIDs: [UUID]
    var deletedSpotIDs: [UUID]
    var deletedTripIDs: [UUID]
    var deletedPhotoIDs: [UUID]
}

struct SyncedLocationDTO: Codable, Sendable {
    var id: UUID
    var name: String
    var province: String
    var summary: String
    var latitude: Double
    var longitude: Double
    var marineLatitude: Double
    var marineLongitude: Double
    var tidePhaseOffsetMinutes: Int
    var tideAmplitudeScale: Double
    var targetSpeciesRaw: String
    var isDefault: Bool
    var sortOrder: Int
    var createdAt: Date
    var updatedAt: Date
}

struct SyncedSpotDTO: Codable, Sendable {
    var id: UUID
    var name: String
    var latitude: Double
    var longitude: Double
    var terrainRaw: String
    var depthNote: String
    var notes: String
    var isFavorite: Bool
    var locationID: UUID?
    var locationName: String
    var createdAt: Date
    var updatedAt: Date
}

struct SyncedTripDTO: Codable, Sendable {
    var id: UUID
    var title: String
    var startDate: Date
    var endDate: Date
    var locationName: String
    var spotName: String
    var latitude: Double
    var longitude: Double
    var notes: String
    var baitUsed: String
    var speciesRaw: String
    var catchCount: Int
    var totalWeightKg: Double
    var rating: Int
    var waterClarityRaw: String
    var lunarDateSnapshot: String
    var tideCategorySnapshot: String
    var locationID: UUID?
    var spotID: UUID?
    var createdAt: Date
    var updatedAt: Date
}

struct SyncedPhotoDTO: Codable, Sendable {
    var id: UUID
    var tripID: UUID
    var imageFileName: String
    var thumbnailFileName: String
    var caption: String
    var species: String
    var weightKg: Double
    var capturedAt: Date
    var thumbnailData: Data?
    var imageData: Data?
}

// MARK: - SwiftUI FileDocument for 1-Tap iCloud Drive / Files / AirDrop Sync

struct FishingBackupDocument: FileDocument, Sendable {
    static var readableContentTypes: [UTType] { [.json, .data] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let fileData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = fileData
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Isolated MultipeerConnectivity Transport (Swift 6 Strict Concurrency Safe)

private final class PeerTransportBridge: NSObject,
    MCSessionDelegate,
    MCNearbyServiceAdvertiserDelegate,
    MCNearbyServiceBrowserDelegate,
    @unchecked Sendable
{
    private let serviceType = "fishing-sync"
    private let lock = NSLock()

    private let deviceID: String
    private let localPeerID: MCPeerID
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var lastInviteTime: [String: Date] = [:]
    private var discoveredPeerIDs: Set<String> = []
    private var isRunning: Bool = false

    var onPeersChanged: (@Sendable ([String], Int) -> Void)?
    var onPeerConnected: (@Sendable (String) -> Void)?
    var onResourceReceived: (@Sendable (Data, String) -> Void)?
    var onTransferStateChanged: (@Sendable (Bool) -> Void)?
    var onError: (@Sendable (String) -> Void)?

    init(displayName: String, deviceID: String) {
        self.deviceID = deviceID
        let trimmed = String(displayName.prefix(48))
        self.localPeerID = MCPeerID(displayName: trimmed.isEmpty ? "Fishing Device" : trimmed)
        super.init()
    }

    func start() {
        let snapshot: ([String], Int)? = lock.withLock {
            guard !isRunning else { return nil }
            isRunning = true

            let sess = MCSession(peer: localPeerID, securityIdentity: nil, encryptionPreference: .required)
            sess.delegate = self
            session = sess

            let adv = MCNearbyServiceAdvertiser(
                peer: localPeerID,
                discoveryInfo: ["did": deviceID, "ver": "1"],
                serviceType: serviceType
            )
            adv.delegate = self
            adv.startAdvertisingPeer()
            advertiser = adv

            let brw = MCNearbyServiceBrowser(peer: localPeerID, serviceType: serviceType)
            brw.delegate = self
            brw.startBrowsingForPeers()
            browser = brw

            return (sess.connectedPeers.map(\.displayName), discoveredPeerIDs.count)
        }
        if let snapshot {
            onPeersChanged?(snapshot.0, snapshot.1)
        }
    }

    func stop() {
        let snapshot: ([String], Int) = lock.withLock {
            isRunning = false
            advertiser?.stopAdvertisingPeer()
            browser?.stopBrowsingForPeers()
            session?.disconnect()
            advertiser = nil
            browser = nil
            session = nil
            discoveredPeerIDs.removeAll()
            lastInviteTime.removeAll()
            return ([], 0)
        }
        onPeersChanged?(snapshot.0, snapshot.1)
    }

    func restart() {
        stop()
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.start()
        }
    }

    func sendFileToAllConnected(fileURL: URL, resourceName: String) {
        let activeInfo: (MCSession, [MCPeerID])? = lock.withLock {
            guard let sess = session, !sess.connectedPeers.isEmpty else { return nil }
            return (sess, sess.connectedPeers)
        }
        guard let (sess, peers) = activeInfo else {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }

        onTransferStateChanged?(true)
        let group = DispatchGroup()
        for peer in peers {
            group.enter()
            sess.sendResource(at: fileURL, withName: resourceName, toPeer: peer) { [weak self] error in
                if let error {
                    self?.onError?(error.localizedDescription)
                }
                group.leave()
            }
        }
        group.notify(queue: DispatchQueue.global(qos: .utility)) { [weak self] in
            try? FileManager.default.removeItem(at: fileURL)
            self?.onTransferStateChanged?(false)
        }
    }

    // MARK: MCSessionDelegate

    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let peerName = peerID.displayName
        let snapshot: ([String], Int) = lock.withLock {
            (session.connectedPeers.map(\.displayName), discoveredPeerIDs.count)
        }
        onPeersChanged?(snapshot.0, snapshot.1)
        if state == .connected {
            onPeerConnected?(peerName)
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        onResourceReceived?(data, peerID.displayName)
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}

    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {
        onTransferStateChanged?(true)
    }

    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {
        defer { onTransferStateChanged?(false) }
        if let error {
            onError?(error.localizedDescription)
            return
        }
        guard let localURL, let payload = try? Data(contentsOf: localURL) else { return }
        onResourceReceived?(payload, peerID.displayName)
    }

    // MARK: MCNearbyServiceAdvertiserDelegate

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        let activeSession: MCSession? = lock.withLock {
            isRunning ? session : nil
        }
        invitationHandler(activeSession != nil, activeSession)
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        onError?(error.localizedDescription)
    }

    // MARK: MCNearbyServiceBrowserDelegate

    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let remoteID = info?["did"] ?? peerID.displayName
        let peerName = peerID.displayName

        let decision: (snapshot: ([String], Int), inviteSession: MCSession?) = lock.withLock {
            discoveredPeerIDs.insert(peerName)
            let snap = (session?.connectedPeers.map(\.displayName) ?? [], discoveredPeerIDs.count)
            guard isRunning, let sess = session else { return (snap, nil) }
            guard !sess.connectedPeers.contains(where: { $0.displayName == peerName }) else {
                return (snap, nil)
            }
            // Deterministic tie-breaker prevents dual-invite race conditions between iPhone & iPad
            if deviceID < remoteID {
                let now = Date()
                if let last = lastInviteTime[remoteID], now.timeIntervalSince(last) < 6 {
                    return (snap, nil)
                }
                lastInviteTime[remoteID] = now
                return (snap, sess)
            }
            return (snap, nil)
        }

        onPeersChanged?(decision.snapshot.0, decision.snapshot.1)
        if let sess = decision.inviteSession {
            browser.invitePeer(peerID, to: sess, withContext: nil, timeout: 15)
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        let peerName = peerID.displayName
        let snapshot: ([String], Int) = lock.withLock {
            discoveredPeerIDs.remove(peerName)
            return (session?.connectedPeers.map(\.displayName) ?? [], discoveredPeerIDs.count)
        }
        onPeersChanged?(snapshot.0, snapshot.1)
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        onError?(error.localizedDescription)
    }
}

// MARK: - Main-Actor Sync Coordinator (iCloud CloudKit + Auto Peer-to-Peer + Backup File Merge)

@MainActor
@Observable
final class DeviceSyncService {
    let isICloudSyncActive: Bool
    var isPeerSyncEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isPeerSyncEnabled, forKey: Self.peerEnabledKey)
            if isPeerSyncEnabled {
                startPeerSyncIfNeeded()
            } else {
                transport.stop()
            }
        }
    }

    var connectedPeerNames: [String] = []
    var discoveredPeerCount: Int = 0
    var isSyncing: Bool = false
    var lastSyncDate: Date? = nil
    var lastSyncSummary: String = ""
    var lastErrorMessage: String? = nil

    private static let peerEnabledKey = "fishing_auto_peer_sync_enabled_v1"
    private static let deviceIDKey = "fishing_sync_device_id_v1"
    private static let deletedLocationsKey = "fishing_tombstone_locations_v1"
    private static let deletedSpotsKey = "fishing_tombstone_spots_v1"
    private static let deletedTripsKey = "fishing_tombstone_trips_v1"
    private static let deletedPhotosKey = "fishing_tombstone_photos_v1"

    private let deviceID: String
    private let deviceName: String
    private let transport: PeerTransportBridge
    private weak var modelContext: ModelContext?
    private var isApplyingRemoteSync: Bool = false
    private var pendingPushTask: Task<Void, Never>? = nil

    init(isICloudSyncActive: Bool) {
        self.isICloudSyncActive = isICloudSyncActive
        if UserDefaults.standard.object(forKey: Self.peerEnabledKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.peerEnabledKey)
        }
        self.isPeerSyncEnabled = UserDefaults.standard.bool(forKey: Self.peerEnabledKey)

        if let storedID = UserDefaults.standard.string(forKey: Self.deviceIDKey), !storedID.isEmpty {
            self.deviceID = storedID
        } else {
            let newID = UUID().uuidString
            UserDefaults.standard.set(newID, forKey: Self.deviceIDKey)
            self.deviceID = newID
        }

        self.deviceName = UIDevice.current.name
        self.transport = PeerTransportBridge(displayName: self.deviceName, deviceID: self.deviceID)
        wireTransportCallbacks()
    }

    var statusHeadline: String {
        if isICloudSyncActive && !connectedPeerNames.isEmpty {
            return "iCloud & Wi-Fi đã kết nối (\(connectedPeerNames.joined(separator: ", ")))"
        }
        if isICloudSyncActive {
            return "iCloud (Apple ID) đang tự đồng bộ"
        }
        if !connectedPeerNames.isEmpty {
            return "Đã kết nối: \(connectedPeerNames.joined(separator: ", "))"
        }
        if isPeerSyncEnabled {
            return "Đang tự tìm iPhone / iPad cùng mạng..."
        }
        return "Tự đồng bộ nội bộ đang tắt"
    }

    func attach(modelContext: ModelContext) {
        self.modelContext = modelContext
        PhotoStorageService.shared.backfillMissingBinaryData(in: modelContext)
        SampleDataSeeder.deduplicateLocationsAndSpotsIfNeeded(context: modelContext)
        startPeerSyncIfNeeded()
    }

    func startPeerSyncIfNeeded() {
        guard isPeerSyncEnabled else { return }
        transport.start()
    }

    func pausePeerSyncForBackground() {
        transport.stop()
    }

    func forceSyncNow() {
        lastErrorMessage = nil
        if !connectedPeerNames.isEmpty {
            pushLocalSnapshotToPeers()
        } else if isPeerSyncEnabled {
            transport.restart()
        }
    }

    /// Call after any local create/edit/delete so connected iPhone/iPad updates automatically in real time.
    func notifyLocalDataChanged() {
        guard !isApplyingRemoteSync else { return }
        guard !connectedPeerNames.isEmpty else { return }

        pendingPushTask?.cancel()
        pendingPushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.pushLocalSnapshotToPeers()
        }
    }

    func recordDeletedTrip(id: UUID, photoIDs: [UUID]) {
        appendTombstone(id, key: Self.deletedTripsKey)
        for pid in photoIDs {
            appendTombstone(pid, key: Self.deletedPhotosKey)
        }
        notifyLocalDataChanged()
    }

    func recordDeletedPhoto(id: UUID) {
        appendTombstone(id, key: Self.deletedPhotosKey)
    }

    func recordDeletedSpot(id: UUID) {
        appendTombstone(id, key: Self.deletedSpotsKey)
        notifyLocalDataChanged()
    }

    func recordDeletedLocation(id: UUID) {
        appendTombstone(id, key: Self.deletedLocationsKey)
        notifyLocalDataChanged()
    }

    // MARK: - Export / Import Backup File (iCloud Drive / Files / AirDrop)

    func makeBackupDocument() -> FishingBackupDocument? {
        guard let context = modelContext,
              let package = buildPackage(from: context),
              let encoded = encodePackage(package, compressed: false) else {
            return nil
        }
        return FishingBackupDocument(data: encoded)
    }

    func importBackupFile(from url: URL) -> Result<String, Error> {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let rawData = try Data(contentsOf: url)
            guard let package = decodePackage(from: rawData) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            guard let context = modelContext else {
                throw CocoaError(.fileReadUnknown)
            }
            let summary = merge(package: package, into: context, sourceLabel: "Tệp sao lưu")
            notifyLocalDataChanged()
            return .success(summary)
        } catch {
            lastErrorMessage = "Không đọc được tệp sao lưu: \(error.localizedDescription)"
            return .failure(error)
        }
    }

    // MARK: - Transport Callbacks

    private func wireTransportCallbacks() {
        transport.onPeersChanged = { [weak self] names, discCount in
            Task { @MainActor in
                self?.connectedPeerNames = names
                self?.discoveredPeerCount = discCount
            }
        }

        transport.onPeerConnected = { [weak self] _ in
            Task { @MainActor in
                self?.pushLocalSnapshotToPeers()
            }
        }

        transport.onTransferStateChanged = { [weak self] active in
            Task { @MainActor in
                self?.isSyncing = active
            }
        }

        transport.onError = { [weak self] message in
            Task { @MainActor in
                self?.lastErrorMessage = message
            }
        }

        transport.onResourceReceived = { [weak self] data, senderName in
            Task { @MainActor in
                guard let self, let context = self.modelContext else { return }
                guard let package = self.decodePackage(from: data) else {
                    self.lastErrorMessage = "Dữ liệu đồng bộ từ \(senderName) không hợp lệ."
                    return
                }
                _ = self.merge(package: package, into: context, sourceLabel: senderName)
            }
        }
    }

    private func pushLocalSnapshotToPeers() {
        guard let context = modelContext, !connectedPeerNames.isEmpty else { return }
        PhotoStorageService.shared.backfillMissingBinaryData(in: context)
        guard let package = buildPackage(from: context),
              let compressedData = encodePackage(package, compressed: true) else {
            return
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("fishing-sync-\(UUID().uuidString).zlib")
        do {
            try compressedData.write(to: tempURL, options: [.atomic])
            transport.sendFileToAllConnected(fileURL: tempURL, resourceName: "fishing-sync.zlib")
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Snapshot Serialization

    private func buildPackage(from context: ModelContext) -> FishingSyncPackage? {
        let locations = (try? context.fetch(FetchDescriptor<FishingLocation>())) ?? []
        let spots = (try? context.fetch(FetchDescriptor<FishingSpot>())) ?? []
        let trips = (try? context.fetch(FetchDescriptor<FishingTrip>())) ?? []
        let photos = (try? context.fetch(FetchDescriptor<CatchPhoto>())) ?? []

        let locDTOs = locations.map { loc in
            SyncedLocationDTO(
                id: loc.id,
                name: loc.name,
                province: loc.province,
                summary: loc.summary,
                latitude: loc.latitude,
                longitude: loc.longitude,
                marineLatitude: loc.marineLatitude,
                marineLongitude: loc.marineLongitude,
                tidePhaseOffsetMinutes: loc.tidePhaseOffsetMinutes,
                tideAmplitudeScale: loc.tideAmplitudeScale,
                targetSpeciesRaw: loc.targetSpeciesRaw,
                isDefault: loc.isDefault,
                sortOrder: loc.sortOrder,
                createdAt: loc.createdAt,
                updatedAt: loc.updatedAt
            )
        }

        let spotDTOs = spots.map { sp in
            SyncedSpotDTO(
                id: sp.id,
                name: sp.name,
                latitude: sp.latitude,
                longitude: sp.longitude,
                terrainRaw: sp.terrainRaw,
                depthNote: sp.depthNote,
                notes: sp.notes,
                isFavorite: sp.isFavorite,
                locationID: sp.location?.id,
                locationName: sp.location?.name ?? "",
                createdAt: sp.createdAt,
                updatedAt: sp.updatedAt
            )
        }

        let tripDTOs = trips.map { tr in
            SyncedTripDTO(
                id: tr.id,
                title: tr.title,
                startDate: tr.startDate,
                endDate: tr.endDate,
                locationName: tr.locationName,
                spotName: tr.spotName,
                latitude: tr.latitude,
                longitude: tr.longitude,
                notes: tr.notes,
                baitUsed: tr.baitUsed,
                speciesRaw: tr.speciesRaw,
                catchCount: tr.catchCount,
                totalWeightKg: tr.totalWeightKg,
                rating: tr.rating,
                waterClarityRaw: tr.waterClarityRaw,
                lunarDateSnapshot: tr.lunarDateSnapshot,
                tideCategorySnapshot: tr.tideCategorySnapshot,
                locationID: tr.location?.id,
                spotID: tr.spot?.id,
                createdAt: tr.createdAt,
                updatedAt: tr.updatedAt
            )
        }

        let photoDTOs: [SyncedPhotoDTO] = photos.compactMap { ph in
            guard let tripID = ph.trip?.id else { return nil }
            let thumb = ph.thumbnailData ?? PhotoStorageService.shared.readRawFileData(named: ph.thumbnailFileName)
            let full = ph.imageData ?? PhotoStorageService.shared.readRawFileData(named: ph.imageFileName)
            return SyncedPhotoDTO(
                id: ph.id,
                tripID: tripID,
                imageFileName: ph.imageFileName,
                thumbnailFileName: ph.thumbnailFileName,
                caption: ph.caption,
                species: ph.species,
                weightKg: ph.weightKg,
                capturedAt: ph.capturedAt,
                thumbnailData: thumb,
                imageData: full
            )
        }

        return FishingSyncPackage(
            version: 1,
            senderDeviceName: deviceName,
            senderDeviceID: deviceID,
            exportedAt: Date(),
            locations: locDTOs,
            spots: spotDTOs,
            trips: tripDTOs,
            photos: photoDTOs,
            deletedLocationIDs: Array(loadTombstones(key: Self.deletedLocationsKey)),
            deletedSpotIDs: Array(loadTombstones(key: Self.deletedSpotsKey)),
            deletedTripIDs: Array(loadTombstones(key: Self.deletedTripsKey)),
            deletedPhotoIDs: Array(loadTombstones(key: Self.deletedPhotosKey))
        )
    }

    private func encodePackage(_ package: FishingSyncPackage, compressed: Bool) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let jsonData = try? encoder.encode(package) else { return nil }
        if compressed {
            return (try? (jsonData as NSData).compressed(using: .zlib)) as Data? ?? jsonData
        }
        return jsonData
    }

    private func decodePackage(from rawData: Data) -> FishingSyncPackage? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let direct = try? decoder.decode(FishingSyncPackage.self, from: rawData) {
            return direct
        }
        if let decompressed = (try? (rawData as NSData).decompressed(using: .zlib)) as Data?,
           let decoded = try? decoder.decode(FishingSyncPackage.self, from: decompressed) {
            return decoded
        }
        return nil
    }

    // MARK: - Conflict-Free Two-Way Merge

    @discardableResult
    private func merge(package: FishingSyncPackage, into context: ModelContext, sourceLabel: String) -> String {
        isApplyingRemoteSync = true
        defer { isApplyingRemoteSync = false }

        // 1. Absorb remote tombstones
        let deletedLocs = mergeTombstones(package.deletedLocationIDs, key: Self.deletedLocationsKey)
        let deletedSpots = mergeTombstones(package.deletedSpotIDs, key: Self.deletedSpotsKey)
        let deletedTrips = mergeTombstones(package.deletedTripIDs, key: Self.deletedTripsKey)
        let deletedPhotos = mergeTombstones(package.deletedPhotoIDs, key: Self.deletedPhotosKey)

        var addedTrips = 0
        var updatedTrips = 0
        var addedPhotos = 0
        var addedSpots = 0

        // Delete locally any tombstoned photos/trips/spots
        if let localPhotos = try? context.fetch(FetchDescriptor<CatchPhoto>()) {
            for ph in localPhotos where deletedPhotos.contains(ph.id) {
                PhotoStorageService.shared.deletePhotoFiles(
                    imageFileName: ph.imageFileName,
                    thumbnailFileName: ph.thumbnailFileName
                )
                context.delete(ph)
            }
        }
        if let localTrips = try? context.fetch(FetchDescriptor<FishingTrip>()) {
            for tr in localTrips where deletedTrips.contains(tr.id) {
                for ph in tr.photoList {
                    PhotoStorageService.shared.deletePhotoFiles(
                        imageFileName: ph.imageFileName,
                        thumbnailFileName: ph.thumbnailFileName
                    )
                }
                context.delete(tr)
            }
        }
        if let localSpots = try? context.fetch(FetchDescriptor<FishingSpot>()) {
            for sp in localSpots where deletedSpots.contains(sp.id) {
                context.delete(sp)
            }
        }

        // 2. Merge Locations
        var existingLocations = (try? context.fetch(FetchDescriptor<FishingLocation>())) ?? []
        var locationByID = Dictionary(uniqueKeysWithValues: existingLocations.map { ($0.id, $0) })
        var locationByName = Dictionary(
            existingLocations.map { ($0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        for dto in package.locations where !deletedLocs.contains(dto.id) {
            let normName = dto.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let existing = locationByID[dto.id] ?? locationByName[normName] {
                if dto.updatedAt > existing.updatedAt {
                    existing.province = dto.province
                    existing.summary = dto.summary
                    existing.latitude = dto.latitude
                    existing.longitude = dto.longitude
                    existing.marineLatitude = dto.marineLatitude
                    existing.marineLongitude = dto.marineLongitude
                    existing.tidePhaseOffsetMinutes = dto.tidePhaseOffsetMinutes
                    existing.tideAmplitudeScale = dto.tideAmplitudeScale
                    existing.targetSpeciesRaw = dto.targetSpeciesRaw
                    existing.updatedAt = dto.updatedAt
                }
                locationByID[dto.id] = existing
            } else {
                let loc = FishingLocation(
                    id: dto.id,
                    name: dto.name,
                    province: dto.province,
                    summary: dto.summary,
                    latitude: dto.latitude,
                    longitude: dto.longitude,
                    marineLatitude: dto.marineLatitude,
                    marineLongitude: dto.marineLongitude,
                    tidePhaseOffsetMinutes: dto.tidePhaseOffsetMinutes,
                    tideAmplitudeScale: dto.tideAmplitudeScale,
                    targetSpecies: dto.targetSpeciesRaw.split(separator: ",").map(String.init),
                    isDefault: dto.isDefault,
                    sortOrder: dto.sortOrder,
                    createdAt: dto.createdAt,
                    updatedAt: dto.updatedAt
                )
                context.insert(loc)
                existingLocations.append(loc)
                locationByID[loc.id] = loc
                locationByName[normName] = loc
            }
        }

        // 3. Merge Spots
        var existingSpots = (try? context.fetch(FetchDescriptor<FishingSpot>())) ?? []
        var spotByID = Dictionary(uniqueKeysWithValues: existingSpots.map { ($0.id, $0) })
        var spotByKey = Dictionary(
            existingSpots.map { sp in
                let lk = sp.location?.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
                let sk = sp.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                return ("\(lk)|\(sk)", sp)
            },
            uniquingKeysWith: { first, _ in first }
        )

        for dto in package.spots where !deletedSpots.contains(dto.id) {
            let lk = dto.locationName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let sk = dto.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let key = "\(lk)|\(sk)"
            let matchedLoc = dto.locationID.flatMap { locationByID[$0] } ?? locationByName[lk]

            if let existing = spotByID[dto.id] ?? spotByKey[key] {
                if dto.updatedAt > existing.updatedAt {
                    existing.name = dto.name
                    existing.latitude = dto.latitude
                    existing.longitude = dto.longitude
                    existing.terrainRaw = dto.terrainRaw
                    existing.depthNote = dto.depthNote
                    existing.notes = dto.notes
                    existing.isFavorite = dto.isFavorite
                    existing.location = matchedLoc ?? existing.location
                    existing.updatedAt = dto.updatedAt
                }
                spotByID[dto.id] = existing
            } else {
                let sp = FishingSpot(
                    id: dto.id,
                    name: dto.name,
                    latitude: dto.latitude,
                    longitude: dto.longitude,
                    terrain: SpotTerrainType(rawValue: dto.terrainRaw) ?? .fishCage,
                    depthNote: dto.depthNote,
                    notes: dto.notes,
                    isFavorite: dto.isFavorite,
                    location: matchedLoc,
                    createdAt: dto.createdAt,
                    updatedAt: dto.updatedAt
                )
                context.insert(sp)
                existingSpots.append(sp)
                spotByID[sp.id] = sp
                spotByKey[key] = sp
                addedSpots += 1
            }
        }

        // 4. Merge Trips
        let existingTrips = (try? context.fetch(FetchDescriptor<FishingTrip>())) ?? []
        var tripByID = Dictionary(uniqueKeysWithValues: existingTrips.map { ($0.id, $0) })

        for dto in package.trips where !deletedTrips.contains(dto.id) {
            let normLoc = dto.locationName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let matchedLoc = dto.locationID.flatMap { locationByID[$0] } ?? locationByName[normLoc]
            let matchedSpot = dto.spotID.flatMap { spotByID[$0] }

            if let existing = tripByID[dto.id] {
                if dto.updatedAt > existing.updatedAt {
                    existing.title = dto.title
                    existing.startDate = dto.startDate
                    existing.endDate = dto.endDate
                    existing.locationName = dto.locationName
                    existing.spotName = dto.spotName
                    existing.latitude = dto.latitude
                    existing.longitude = dto.longitude
                    existing.notes = dto.notes
                    existing.baitUsed = dto.baitUsed
                    existing.speciesRaw = dto.speciesRaw
                    existing.catchCount = dto.catchCount
                    existing.totalWeightKg = dto.totalWeightKg
                    existing.rating = dto.rating
                    existing.waterClarityRaw = dto.waterClarityRaw
                    existing.lunarDateSnapshot = dto.lunarDateSnapshot
                    existing.tideCategorySnapshot = dto.tideCategorySnapshot
                    existing.location = matchedLoc ?? existing.location
                    existing.spot = matchedSpot ?? existing.spot
                    existing.updatedAt = dto.updatedAt
                    updatedTrips += 1
                }
            } else {
                let trip = FishingTrip(
                    id: dto.id,
                    title: dto.title,
                    startDate: dto.startDate,
                    endDate: dto.endDate,
                    locationName: dto.locationName,
                    spotName: dto.spotName,
                    latitude: dto.latitude,
                    longitude: dto.longitude,
                    notes: dto.notes,
                    baitUsed: dto.baitUsed,
                    species: dto.speciesRaw.split(separator: ",").map(String.init),
                    catchCount: dto.catchCount,
                    totalWeightKg: dto.totalWeightKg,
                    rating: dto.rating,
                    waterClarity: WaterClarity(rawValue: dto.waterClarityRaw) ?? .crystal,
                    lunarDateSnapshot: dto.lunarDateSnapshot,
                    tideCategorySnapshot: dto.tideCategorySnapshot,
                    location: matchedLoc,
                    spot: matchedSpot,
                    createdAt: dto.createdAt,
                    updatedAt: dto.updatedAt
                )
                context.insert(trip)
                tripByID[trip.id] = trip
                addedTrips += 1
            }
        }

        // 5. Merge Photos (hydrating both SwiftData externalStorage AND local Documents/CatchPhotos cache)
        let existingPhotos = (try? context.fetch(FetchDescriptor<CatchPhoto>())) ?? []
        var photoByID = Dictionary(uniqueKeysWithValues: existingPhotos.map { ($0.id, $0) })

        for dto in package.photos where !deletedPhotos.contains(dto.id) {
            guard let parentTrip = tripByID[dto.tripID] else { continue }
            let thumbName = dto.thumbnailFileName.isEmpty ? "\(dto.id.uuidString)_thumb.jpg" : dto.thumbnailFileName
            let fullName = dto.imageFileName.isEmpty ? "\(dto.id.uuidString)_full.jpg" : dto.imageFileName

            if let tData = dto.thumbnailData {
                PhotoStorageService.shared.writeRawFileData(tData, named: thumbName)
            }
            if let fData = dto.imageData {
                PhotoStorageService.shared.writeRawFileData(fData, named: fullName)
            }

            if let existing = photoByID[dto.id] {
                if existing.thumbnailData == nil, let tData = dto.thumbnailData {
                    existing.thumbnailData = tData
                }
                if existing.imageData == nil, let fData = dto.imageData {
                    existing.imageData = fData
                }
                if existing.caption.isEmpty && !dto.caption.isEmpty {
                    existing.caption = dto.caption
                }
                if existing.trip == nil {
                    existing.trip = parentTrip
                }
            } else {
                let photo = CatchPhoto(
                    id: dto.id,
                    imageFileName: fullName,
                    thumbnailFileName: thumbName,
                    caption: dto.caption,
                    species: dto.species,
                    weightKg: dto.weightKg,
                    capturedAt: dto.capturedAt,
                    imageData: dto.imageData,
                    thumbnailData: dto.thumbnailData,
                    trip: parentTrip
                )
                context.insert(photo)
                if parentTrip.photos == nil {
                    parentTrip.photos = [photo]
                } else {
                    parentTrip.photos?.append(photo)
                }
                photoByID[photo.id] = photo
                addedPhotos += 1
            }
        }

        SampleDataSeeder.deduplicateLocationsAndSpotsIfNeeded(context: context)
        try? context.save()

        lastSyncDate = Date()
        lastErrorMessage = nil

        var parts: [String] = []
        if addedTrips > 0 { parts.append("+\(addedTrips) chuyến đi") }
        if updatedTrips > 0 { parts.append("cập nhật \(updatedTrips) chuyến") }
        if addedPhotos > 0 { parts.append("+\(addedPhotos) ảnh") }
        if addedSpots > 0 { parts.append("+\(addedSpots) điểm câu") }

        let summary: String
        if parts.isEmpty {
            summary = "Đã đồng bộ mới nhất với \(sourceLabel)"
        } else {
            summary = "Đồng bộ từ \(sourceLabel): " + parts.joined(separator: ", ")
        }
        lastSyncSummary = summary
        return summary
    }

    // MARK: - Tombstone Persistence

    private func loadTombstones(key: String) -> Set<UUID> {
        let raw = UserDefaults.standard.stringArray(forKey: key) ?? []
        return Set(raw.compactMap(UUID.init(uuidString:)))
    }

    private func appendTombstone(_ id: UUID, key: String) {
        var set = loadTombstones(key: key)
        set.insert(id)
        UserDefaults.standard.set(set.map(\.uuidString), forKey: key)
    }

    private func mergeTombstones(_ incoming: [UUID], key: String) -> Set<UUID> {
        var set = loadTombstones(key: key)
        for id in incoming { set.insert(id) }
        UserDefaults.standard.set(set.map(\.uuidString), forKey: key)
        return set
    }
}
