import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Projection

/// Simple local projection for one city: degrees → metres from a fixed origin.
/// At Almaty's size (~40 km) the distortion is far below what a scheme map shows.
enum Geo {
    static let originLat = 43.25
    static let originLon = 76.92
    static let metresPerDegLon = 111_320.0 * cos(originLat * .pi / 180)
    static let metresPerDegLat = 110_540.0

    /// x grows to the east, y grows to the south (screen-like).
    static func project(lat: Double, lon: Double) -> CGPoint {
        CGPoint(x: (lon - originLon) * metresPerDegLon,
                y: -(lat - originLat) * metresPerDegLat)
    }

    static func unproject(_ p: CGPoint) -> (lat: Double, lon: Double) {
        (lat: originLat - Double(p.y) / metresPerDegLat,
         lon: originLon + Double(p.x) / metresPerDegLon)
    }
}

// MARK: - Models

/// How the coordinates of an official point were obtained (shown to the user).
enum CoordQuality: String {
    case osm, address, street, none

    var isApproximate: Bool { self == .street }
}

/// Groups used for filters, colours and marker icons.
enum PointCategory: String, CaseIterable, Identifiable {
    case school, kindergarten, education, venue

    var id: String { rawValue }

    init(kind: String) {
        switch kind {
        case "school": self = .school
        case "kindergarten": self = .kindergarten
        case "college", "university": self = .education
        default: self = .venue
        }
    }

    var titleKey: String { "category.\(rawValue)" }

    var symbol: String {
        switch self {
        case .school: "book.fill"
        case .kindergarten: "figure.and.child.holdinghands"
        case .education: "building.columns.fill"
        case .venue: "sportscourt.fill"
        }
    }

    /// Marker colours: each ≥ 3:1 against the map background (WCAG non-text contrast).
    var color: Color {
        switch self {
        case .school: Color.dynamic(light: 0xA3201B, dark: 0xFF7A6B)
        case .kindergarten: Color.dynamic(light: 0xB4500C, dark: 0xF59E57)
        case .education: Color.dynamic(light: 0x1D4E89, dark: 0x7EB0F0)
        case .venue: Color.dynamic(light: 0x1F6F3A, dark: 0x6CCB8A)
        }
    }
}

struct ReceptionPoint: Identifiable, Hashable {
    let id: Int
    let name: String
    let address: String
    let district: String
    let category: PointCategory
    let quality: CoordQuality
    let lat: Double?
    let lon: Double?
    /// Position in map metres; nil when no coordinates were found.
    let position: CGPoint?
}

struct Pharmacy: Identifiable, Hashable {
    let id: Int
    let name: String
    let hours: String
    let address: String
    let lat: Double
    let lon: Double
    let position: CGPoint
}

struct RoadLabel {
    let names: [AppLanguage: String]
    let rank: Int
    let anchor: CGPoint
    let angle: CGFloat
}

// MARK: - Bundled data

/// Loads the open data shipped inside the app (no network) once, and
/// pre-builds the map geometry in metres so drawing stays fast.
final class MapData {
    static let shared = MapData()

    let points: [ReceptionPoint]
    let pharmacies: [Pharmacy]
    /// Road paths by rank: 0 = trunk, 1 = primary, 2 = secondary.
    let roads: [Path]
    let rivers: Path
    let labels: [RoadLabel]
    let sourceNote: String

    var mappedPoints: [ReceptionPoint] { points.filter { $0.position != nil } }
    var unmappedPoints: [ReceptionPoint] { points.filter { $0.position == nil } }

    private init() {
        // Points (GeoJSON)
        var pts: [ReceptionPoint] = []
        var source = ""
        if let url = Bundle.main.url(forResource: "points", withExtension: "geojson"),
           let data = try? Data(contentsOf: url),
           let json = try? JSONDecoder().decode(GeoJSONCollection.self, from: data) {
            source = json.metadata?.source ?? ""
            for f in json.features {
                let p = f.properties
                let coords = f.geometry?.coordinates
                let lat = coords.map { $0[1] }
                let lon = coords.map { $0[0] }
                pts.append(ReceptionPoint(
                    id: Int(p.id) ?? 0,
                    name: p.name,
                    address: p.address,
                    district: p.district,
                    category: PointCategory(kind: p.kind),
                    quality: CoordQuality(rawValue: p.method) ?? .none,
                    lat: lat, lon: lon,
                    position: (lat != nil && lon != nil) ? Geo.project(lat: lat!, lon: lon!) : nil))
            }
        }
        points = pts
        sourceNote = source

        // Map layers
        var roadPaths = [Path(), Path(), Path()]
        var riverPath = Path()
        var pharm: [Pharmacy] = []
        var labelCandidates: [String: (len: CGFloat, label: RoadLabel)] = [:]

        if let url = Bundle.main.url(forResource: "map_layers", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let layers = try? JSONDecoder().decode(MapLayersFile.self, from: data) {
            for road in layers.roads {
                let projected = road.p.map { Geo.project(lat: $0[0], lon: $0[1]) }
                guard projected.count > 1 else { continue }
                let rank = min(max(road.k, 0), 2)
                roadPaths[rank].addLines(projected)

                // Keep the longest stretch of each named street for its label.
                guard !road.n.isEmpty else { continue }
                var length: CGFloat = 0
                for i in 1..<projected.count { length += projected[i].distance(to: projected[i - 1]) }
                if let existing = labelCandidates[road.n], existing.len >= length { continue }
                let mid = projected.count / 2
                let a = projected[max(mid - 1, 0)], b = projected[min(mid + 1, projected.count - 1)]
                var angle = atan2(b.y - a.y, b.x - a.x)
                if angle > .pi / 2 { angle -= .pi }
                if angle < -.pi / 2 { angle += .pi }
                let names: [AppLanguage: String] = [
                    .ru: road.n,
                    .kk: road.nk.isEmpty ? road.n : road.nk,
                    .en: road.ne.isEmpty ? road.n : road.ne,
                ]
                labelCandidates[road.n] = (length, RoadLabel(names: names, rank: rank,
                                                             anchor: projected[mid], angle: angle))
            }
            for river in layers.rivers {
                let projected = river.p.map { Geo.project(lat: $0[0], lon: $0[1]) }
                if projected.count > 1 { riverPath.addLines(projected) }
            }
            for (i, ph) in layers.pharmacies.enumerated() {
                pharm.append(Pharmacy(id: i, name: ph.n, hours: ph.h, address: ph.a,
                                      lat: ph.lat, lon: ph.lon,
                                      position: Geo.project(lat: ph.lat, lon: ph.lon)))
            }
        }
        roads = roadPaths
        rivers = riverPath
        pharmacies = pharm
        // Long streets first, so they win when labels collide.
        labels = labelCandidates.values.sorted { $0.len > $1.len }.map(\.label)
    }
}

// MARK: - File formats

private struct GeoJSONCollection: Decodable {
    struct Metadata: Decodable { let source: String? }
    struct Geometry: Decodable { let coordinates: [Double] }
    struct Properties: Decodable {
        let id: String
        let district: String
        let name: String
        let address: String
        let kind: String
        let method: String
    }
    struct Feature: Decodable {
        let geometry: Geometry?
        let properties: Properties
    }
    let metadata: Metadata?
    let features: [Feature]
}

private struct MapLayersFile: Decodable {
    struct Line: Decodable {
        let k: Int
        let n: String
        let nk: String
        let ne: String
        let p: [[Double]]
    }
    struct PharmacyItem: Decodable {
        let lat: Double
        let lon: Double
        let n: String
        let h: String
        let a: String
    }
    let roads: [Line]
    let rivers: [Line]
    let pharmacies: [PharmacyItem]
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        hypot(x - other.x, y - other.y)
    }
}
