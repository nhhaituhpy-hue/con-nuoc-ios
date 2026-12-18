import Foundation
import CoreLocation
import Observation

@MainActor
@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    var currentCoordinate: CLLocationCoordinate2D?
    var authorizationStatus: CLAuthorizationStatus
    var isLocating: Bool = false
    var statusMessage: String?

    private var oneShotContinuation: CheckedContinuation<CLLocationCoordinate2D?, Never>?

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestPermissionIfNeeded() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    func requestCurrentCoordinate() async -> CLLocationCoordinate2D? {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            statusMessage = "Chưa cấp quyền vị trí. Vui lòng bật Định vị trong Cài đặt iPhone."
            return nil
        }

        isLocating = true
        statusMessage = "Đang lấy tọa độ GPS chính xác..."

        return await withCheckedContinuation { continuation in
            self.oneShotContinuation?.resume(returning: nil)
            self.oneShotContinuation = continuation
            if status == .notDetermined {
                self.manager.requestWhenInUseAuthorization()
            } else {
                self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                if self.isLocating {
                    self.manager.requestLocation()
                }
            } else if status == .denied || status == .restricted {
                self.isLocating = false
                self.statusMessage = "Quyền vị trí bị từ chối."
                self.oneShotContinuation?.resume(returning: nil)
                self.oneShotContinuation = nil
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let coord = locations.last?.coordinate
        Task { @MainActor in
            self.isLocating = false
            self.currentCoordinate = coord
            self.statusMessage = coord != nil ? "Đã ghim tọa độ GPS hiện tại" : nil
            self.oneShotContinuation?.resume(returning: coord)
            self.oneShotContinuation = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLocating = false
            self.statusMessage = "Không thể lấy GPS lúc này. Bạn có thể chạm trực tiếp trên bản đồ để ghim."
            self.oneShotContinuation?.resume(returning: nil)
            self.oneShotContinuation = nil
        }
    }
}
