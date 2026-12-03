import CoreLocation
import Network
import UIKit

/// Tells the UI whether the phone currently has internet. It only reads the
/// network state; nothing is sent anywhere.
final class Connectivity: ObservableObject {
    @Published private(set) var isOnline = false
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async { self?.isOnline = (path.status == .satisfied) }
        }
        monitor.start(queue: DispatchQueue(label: "connectivity"))
    }

    deinit { monitor.cancel() }
}

/// Location permission and (from stage 3) the user's position.
/// GPS works without internet. The position is kept in memory only.
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var status: CLAuthorizationStatus
    private let manager: CLLocationManager

    override init() {
        let manager = CLLocationManager()
        self.manager = manager
        self.status = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    var isAllowed: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }
    var isUndecided: Bool { status == .notDetermined }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
    }

    /// iOS does not let apps revoke permission themselves, so we open the
    /// app's page in iOS Settings where the user can switch it off.
    static func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
