import MapKit
import SwiftUI

/// Online mode: the same official points over Apple Maps.
/// Only used when the user switches to it and there is internet; Apple then
/// receives the map area being viewed (said openly in the data map).
struct AppleMapView: View {
    let points: [ReceptionPoint]
    /// Empty when the pharmacy filter is off.
    let pharmacies: [Pharmacy]
    @Binding var position: MapCameraPosition
    /// The same ids as MapSelection.id: "p12" for a point, "ph3" for a pharmacy.
    @Binding var selectedID: String?
    var origin: Origin?
    var routeTarget: CGPoint?
    var picking: Bool
    var onPick: (CGPoint) -> Void
    var onCameraChange: (MKCoordinateRegion) -> Void
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        MapReader { proxy in
            Map(position: $position, selection: $selectedID) {
                UserAnnotation()

                // Pharmacies first, so official points are drawn above them.
                ForEach(pharmacies) { ph in
                    Marker(ph.name.isEmpty ? L10n.tr("pharmacy.unnamed") : ph.name,
                           systemImage: "cross.fill",
                           coordinate: CLLocationCoordinate2D(latitude: ph.lat, longitude: ph.lon))
                        .tint(settings.monoIcons ? Color.black : Palette.pharmacy)
                        .tag("ph\(ph.id)")
                }

                ForEach(points) { p in
                    if let lat = p.lat, let lon = p.lon {
                        Marker(p.name, systemImage: p.category.symbol,
                               coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
                            .tint(settings.monoIcons ? Color.black : p.category.color)
                            .tag("p\(p.id)")
                    }
                }

                if let origin, let target = routeTarget, !origin.isFarFromAlmaty {
                    MapPolyline(coordinates: [coordinate(origin.position), coordinate(target)])
                        .stroke(Palette.ink, style: StrokeStyle(lineWidth: 2.5, dash: [6, 5]))
                }

                if let origin, origin.source == .manual {
                    Annotation(L10n.tr("map.you"), coordinate: coordinate(origin.position)) {
                        Image(systemName: "figure.stand")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Palette.paper)
                            .frame(width: 28, height: 28)
                            .background(Palette.ink, in: Circle())
                            .overlay(Circle().strokeBorder(Palette.paper, lineWidth: 2))
                    }
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            // User dot in the same blue as on the scheme (markers keep their own colours).
            .tint(Color.dynamic(light: 0x0A6CFF, dark: 0x4C9BFF))
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                onCameraChange(context.region)
            }
            .overlay {
                // While choosing a spot, a transparent layer takes the tap.
                if picking {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { location in
                            if let c = proxy.convert(location, from: .local) {
                                onPick(Geo.project(lat: c.latitude, lon: c.longitude))
                            }
                        }
                }
            }
        }
    }

    private func coordinate(_ p: CGPoint) -> CLLocationCoordinate2D {
        let g = Geo.unproject(p)
        return CLLocationCoordinate2D(latitude: g.lat, longitude: g.lon)
    }
}

extension SchemeCamera {
    /// The same view of the city as an Apple Maps region.
    func region(in size: CGSize) -> MKCoordinateRegion {
        let c = Geo.unproject(center)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: c.lat, longitude: c.lon),
            latitudinalMeters: Double(size.height / scale),
            longitudinalMeters: Double(size.width / scale))
    }

    /// Back from Apple Maps to the scheme, keeping the same area.
    init(region: MKCoordinateRegion, size: CGSize) {
        let metresTall = region.span.latitudeDelta * Geo.metresPerDegLat
        self.init(center: Geo.project(lat: region.center.latitude, lon: region.center.longitude),
                  scale: size.height / CGFloat(max(metresTall, 1)))
        self = self.clamped()
    }
}

/// Opens Apple Maps with a walking route to the point (needs internet there).
enum ExternalMaps {
    static func openWalkingRoute(to point: ReceptionPoint) {
        guard let lat = point.lat, let lon = point.lon else { return }
        let item = MKMapItem(placemark: MKPlacemark(
            coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon)))
        item.name = point.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}
