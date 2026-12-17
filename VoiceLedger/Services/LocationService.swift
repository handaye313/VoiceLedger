import CoreLocation
import Foundation

/// 经纬度快照。
struct Coordinate: Equatable {
    let latitude: Double
    let longitude: Double

    var displayText: String {
        String(format: "%.6f, %.6f", latitude, longitude)
    }
}

/// 单次定位服务：为每笔账单采集当前经纬度。
/// 定位失败或超时返回 nil，不影响记账流程。
@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<Coordinate?, Never>?
    private var timeoutTask: Task<Void, Never>?
    private(set) var lastCoordinate: Coordinate?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    var isAuthorized: Bool {
        let status = manager.authorizationStatus
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }

    var isDenied: Bool {
        let status = manager.authorizationStatus
        return status == .denied || status == .restricted
    }

    /// 首次需要定位时申请「使用期间」权限。
    func requestAuthorizationIfNeeded() {
        guard manager.authorizationStatus == .notDetermined else { return }
        manager.requestWhenInUseAuthorization()
    }

    /// 请求一次定位。超时或失败时回退到上一次成功定位（若有）。
    func requestCoordinate(timeout: TimeInterval = 3) async -> Coordinate? {
        guard isAuthorized else { return lastCoordinate }
        // 已有请求在进行中，直接返回缓存，避免并发请求。
        guard continuation == nil else { return lastCoordinate }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()

            timeoutTask?.cancel()
            timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.finish(with: nil)
            }
        }
    }

    func cancel() {
        timeoutTask?.cancel()
        timeoutTask = nil
        manager.stopUpdatingLocation()
        finish(with: nil)
    }

    private func finish(with coordinate: Coordinate?) {
        guard let continuation else { return }
        self.continuation = nil
        timeoutTask?.cancel()
        timeoutTask = nil

        if let coordinate {
            lastCoordinate = coordinate
        }
        continuation.resume(returning: coordinate ?? lastCoordinate)
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let coordinate = Coordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        Task { @MainActor [weak self] in
            self?.finish(with: coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.finish(with: nil)
        }
    }
}
