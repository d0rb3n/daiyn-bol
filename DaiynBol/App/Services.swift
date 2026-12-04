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

/// Location permission and the user's position.
/// GPS works without internet. The position is kept in memory only:
/// it is never saved and never sent anywhere.
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var status: CLAuthorizationStatus
    @Published private(set) var location: CLLocation?
    /// Compass lives in its own object, so frequent heading updates redraw only
    /// the small arrow, not the whole map.
    let compass = Compass()
    private let manager: CLLocationManager
    private var wantsUpdates = false

    override init() {
        let manager = CLLocationManager()
        self.manager = manager
        self.status = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.headingFilter = 5
    }

    var isAllowed: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }
    var isUndecided: Bool { status == .notDetermined }
    var isDenied: Bool { status == .denied || status == .restricted }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    /// Start GPS while the map is on screen. Does nothing without permission.
    func start() {
        wantsUpdates = true
        guard isAllowed else { return }
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { manager.startUpdatingHeading() }
    }

    /// Stop GPS and forget the last position.
    func stop() {
        wantsUpdates = false
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
        location = nil
        compass.heading = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if isAllowed, wantsUpdates { start() }
        if !isAllowed { location = nil }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last, last.horizontalAccuracy >= 0 else { return }
        location = last
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        compass.heading = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No fix yet (e.g. indoors). Keep waiting; the UI shows "searching".
    }

    /// iOS does not let apps revoke permission themselves, so we open the
    /// app's page in iOS Settings where the user can switch it off.
    static func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

/// Which way the top of the phone points, in degrees from true north.
final class Compass: ObservableObject {
    @Published var heading: CLLocationDirection?
}
