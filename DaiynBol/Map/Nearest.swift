import CoreLocation
import SwiftUI

// MARK: - Where "you" are

/// The place we measure from: GPS, or a spot the user tapped on the map
/// (for people without GPS permission, or checking a relative's address).
struct Origin: Equatable {
    enum Source { case gps, manual }
    let position: CGPoint
    let source: Source
    /// GPS accuracy in metres (nil for a manual spot).
    let accuracy: CGFloat?

    /// Farther than this from the city centre, "nearest point" is meaningless.
    var isFarFromAlmaty: Bool {
        position.distance(to: SchemeCamera.almaty.center) > 45_000
    }
}

struct NearbyPoint: Identifiable {
    let point: ReceptionPoint
    let distance: CGFloat // metres, straight line
    var id: Int { point.id }
}

extension MapData {
    /// Closest official points, all categories (filters do not hide the nearest one).
    func nearest(to origin: CGPoint, count: Int) -> [NearbyPoint] {
        var result = mappedPoints.compactMap { p -> NearbyPoint? in
            guard let pos = p.position else { return nil }
            return NearbyPoint(point: p, distance: pos.distance(to: origin))
        }
        result.sort { $0.distance < $1.distance }
        return Array(result.prefix(count))
    }
}

// MARK: - Distance and direction in words

enum Distance {
    /// "650 м" / "2,4 км" in the app language.
    static func text(_ metres: CGFloat) -> String {
        if metres < 1000 {
            let rounded = max(10, Int((metres / 10).rounded()) * 10)
            return L10n.tr("map.m", rounded)
        }
        let km = Double(metres) / 1000
        let number = km.formatted(.number.precision(.fractionLength(km < 10 ? 1 : 0))
            .locale(L10n.language.locale))
        return L10n.tr("dist.km", number)
    }

    /// Walking time estimate: 4.5 km/h, plus 30 % because streets are not straight.
    static func walkMinutes(_ metres: CGFloat) -> Int {
        max(1, Int((metres * 1.3 / 75).rounded(.up)))
    }

    /// Compass bearing from a to b in degrees (0 = north, 90 = east).
    static func bearing(from a: CGPoint, to b: CGPoint) -> Double {
        // Map y grows to the south, so north is -y.
        let deg = atan2(Double(b.x - a.x), Double(a.y - b.y)) * 180 / .pi
        return deg < 0 ? deg + 360 : deg
    }

    /// "на северо-восток" — eight directions, said in words.
    static func directionKey(_ bearing: Double) -> String {
        let keys = ["dir.n", "dir.ne", "dir.e", "dir.se", "dir.s", "dir.sw", "dir.w", "dir.nw"]
        return keys[Int(((bearing + 22.5).truncatingRemainder(dividingBy: 360)) / 45)]
    }
}

// MARK: - Card under the map

/// Bottom panel of the map tab. Answers one question: where is the nearest point?
struct NearestCard: View {
    let origin: Origin?
    let nearest: NearbyPoint?
    /// true when `nearest` is a point the user chose, not the nearest one.
    var isChosen = false
    let picking: Bool
    let waitingForGPS: Bool
    var onUseGPS: () -> Void
    var onPick: () -> Void
    var onCancelPick: () -> Void
    var onClearManual: () -> Void
    var onShow: (ReceptionPoint) -> Void
    var onBackToNearest: () -> Void = {}
    var onMore: () -> Void

    @EnvironmentObject private var location: LocationService

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if picking {
                pickingContent
            } else if let origin, origin.isFarFromAlmaty {
                farContent
            } else if let origin, let nearest {
                nearestContent(origin: origin, nearest: nearest)
            } else if waitingForGPS {
                waitingContent
            } else {
                emptyContent
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface)
        .overlay(alignment: .top) { Rectangle().fill(Palette.line).frame(height: 1) }
    }

    // MARK: States

    private func nearestContent(origin: Origin, nearest: NearbyPoint) -> some View {
        let bearing = Distance.bearing(from: origin.position, to: nearest.point.position ?? origin.position)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                MetaLabel(text: L10n.tr(isChosen ? "nearest.chosen" : "nearest.title") + " · "
                          + L10n.tr(origin.source == .gps ? "nearest.byGPS" : "nearest.byManual"))
                Spacer()
                if origin.source == .manual {
                    Button(L10n.tr("nearest.clearManual"), action: onClearManual)
                        .font(.footnote.weight(.semibold))
                }
            }
            Button { onShow(nearest.point) } label: {
                HStack(spacing: 14) {
                    DirectionArrow(bearing: bearing, color: nearest.point.category.color)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: nearest.point.name)
                            .font(.headline)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(verbatim: L10n.tr("nearest.distance", Distance.text(nearest.distance))
                             + " · " + L10n.tr(Distance.directionKey(bearing)))
                            .font(.subheadline)
                            .foregroundStyle(Palette.ink)
                        Text(verbatim: L10n.tr("nearest.walk", Distance.walkMinutes(nearest.distance)))
                            .font(.subheadline)
                            .foregroundStyle(Palette.inkSoft)
                        if nearest.point.quality.isApproximate {
                            T("list.approximate")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Palette.red)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Palette.inkSoft)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(L10n.tr("nearest.show.hint"))

            HStack(spacing: 16) {
                if isChosen {
                    Button(L10n.tr("nearest.backToNearest"), action: onBackToNearest)
                }
                Button(L10n.tr("nearest.more"), action: onMore)
                if origin.source == .gps {
                    Button(L10n.tr("nearest.pickOnMap"), action: onPick)
                }
            }
            .font(.footnote.weight(.semibold))
            .multilineTextAlignment(.leading)
        }
    }

    private var pickingContent: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "hand.tap")
                .font(.title3)
                .foregroundStyle(Palette.red)
                .accessibilityHidden(true)
            T("nearest.pick.prompt")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
            Button(L10n.tr("common.cancel"), action: onCancelPick)
                .font(.subheadline.weight(.semibold))
        }
    }

    private var farContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            T("nearest.far")
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
            Button(L10n.tr("nearest.pickOnMap"), action: onPick)
                .font(.subheadline.weight(.semibold))
        }
    }

    private var waitingContent: some View {
        HStack(spacing: 10) {
            ProgressView()
            T("nearest.waiting")
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
            Button(L10n.tr("nearest.pickOnMap"), action: onPick)
                .font(.footnote.weight(.semibold))
        }
    }

    private var emptyContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            T("nearest.empty.title")
                .font(.headline)
                .foregroundStyle(Palette.ink)
            T(location.isDenied ? "nearest.gpsOff" : "nearest.empty.body")
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if !location.isDenied {
                    Button(action: onUseGPS) {
                        Label(L10n.tr("nearest.useGPS"), systemImage: "location.fill")
                    }
                    .buttonStyle(CompactButtonStyle(filled: true))
                }
                Button(action: onPick) {
                    Label(L10n.tr("nearest.pickOnMap"), systemImage: "hand.tap")
                }
                .buttonStyle(CompactButtonStyle(filled: location.isDenied))
            }
        }
    }
}

/// Arrow that points to the target. With a compass (real iPhone) it turns with
/// the phone; without one it points relative to north, like the map.
private struct DirectionArrow: View {
    let bearing: Double
    let color: Color
    @EnvironmentObject private var location: LocationService

    var body: some View {
        CompassArrow(bearing: bearing, color: color, compass: location.compass)
    }
}

private struct CompassArrow: View {
    let bearing: Double
    let color: Color
    @ObservedObject var compass: Compass
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        let angle = bearing - (compass.heading ?? 0)
        let mono = settings.monoIcons
        Image(systemName: "location.north.fill")
            .font(.title3.weight(.bold))
            .foregroundStyle(mono ? Palette.paper : .white)
            .rotationEffect(.degrees(angle))
            .animation(.easeOut(duration: 0.2), value: angle)
            .frame(width: 48, height: 48)
            .background(mono ? Palette.ink : color, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Smaller button for the card (the big PrimaryButtonStyle is for onboarding).
struct CompactButtonStyle: ButtonStyle {
    var filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(filled ? Palette.onRed : Palette.red)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(filled ? Palette.red : Color.clear))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Palette.red, lineWidth: filled ? 0 : 1.5))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
