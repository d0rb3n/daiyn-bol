import SwiftUI

/// Card for one official reception point: what it is, where, and how sure we are.
struct PointDetailView: View {
    let point: ReceptionPoint
    var distanceText: String? = nil
    @EnvironmentObject private var connectivity: Connectivity

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: point.category.symbol)
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(point.category.color, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        MetaLabel(text: L10n.tr(point.category.titleKey))
                        MetaLabel(text: districtLabel(point.district))
                    }
                }

                Text(verbatim: point.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)

                Label {
                    Text(verbatim: point.address)
                } icon: {
                    Image(systemName: "mappin.and.ellipse")
                }
                .foregroundStyle(Palette.ink)

                if let distanceText {
                    Label {
                        Text(verbatim: distanceText)
                    } icon: {
                        Image(systemName: "figure.walk")
                    }
                    .foregroundStyle(Palette.ink)
                }

                QualityNote(quality: point.quality)

                if point.position != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            ExternalMaps.openWalkingRoute(to: point)
                        } label: {
                            Label(L10n.tr("point.openInMaps"), systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        }
                        .buttonStyle(CompactButtonStyle(filled: true))
                        T(connectivity.isOnline ? "point.openInMaps.note" : "point.openInMaps.offline")
                            .font(.caption)
                            .foregroundStyle(Palette.inkSoft)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    T("point.whatHappens.title").font(.headline)
                    T("point.whatHappens.body")
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    MetaLabel(text: L10n.tr("point.source"))
                    T("point.nameNote")
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                }

                ReportErrorLink(subject: "№\(point.id) \(point.name)")
            }
            .padding(20)
        }
        .background(Palette.paper)
    }
}

/// Exact / by address / approximate — said in words, with an icon.
struct QualityNote: View {
    let quality: CoordQuality

    var body: some View {
        let (icon, key, tint): (String, String, Color) = {
            switch quality {
            case .osm: ("checkmark.seal.fill", "quality.osm", Palette.ok)
            case .address: ("checkmark.circle", "quality.address", Palette.ok)
            case .street: ("exclamationmark.triangle.fill", "quality.street", Palette.onSignal)
            case .none: ("questionmark.circle", "quality.none", Palette.onSignal)
            }
        }()
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint).accessibilityHidden(true)
            T(key)
                .font(.subheadline)
                .foregroundStyle(quality.isApproximate || quality == .none ? Palette.onSignal : Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(
            (quality.isApproximate || quality == .none ? Palette.signal.opacity(0.85) : Palette.surface),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Opens a pre-filled GitHub issue (needs internet). Only the point is sent — nothing about the user.
struct ReportErrorLink: View {
    let subject: String

    var body: some View {
        if let url = issueURL {
            Link(destination: url) {
                Label(L10n.tr("point.report"), systemImage: "exclamationmark.bubble")
                    .font(.subheadline.weight(.medium))
            }
            .frame(minHeight: 44)
        }
    }

    private var issueURL: URL? {
        var c = URLComponents(string: "https://github.com/d0rb3n/daiyn-bol/issues/new")
        c?.queryItems = [URLQueryItem(name: "title", value: "Ошибка в данных: \(subject)")]
        return c?.url
    }
}

struct PharmacyDetailView: View {
    let pharmacy: Pharmacy

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                MetaLabel(text: L10n.tr("category.pharmacy"))
                Text(verbatim: pharmacy.name.isEmpty ? L10n.tr("pharmacy.unnamed") : pharmacy.name)
                    .font(.title3.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                if !pharmacy.address.isEmpty {
                    Label { Text(verbatim: pharmacy.address) } icon: { Image(systemName: "mappin.and.ellipse") }
                }
                if !pharmacy.hours.isEmpty {
                    Label { Text(verbatim: pharmacy.hours) } icon: { Image(systemName: "clock") }
                }
                T("pharmacy.note")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }
            .foregroundStyle(Palette.ink)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.paper)
    }
}

/// Text alternative to the map: every official point, searchable, by district.
/// Also lists the points we could not place on the map, so nothing is hidden.
struct PointListView: View {
    /// When known, the closest points are listed first with distances.
    var origin: CGPoint? = nil
    var onSelect: (ReceptionPoint) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    private let data = MapData.shared

    private var filtered: [ReceptionPoint] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return data.points }
        return data.points.filter {
            $0.name.lowercased().contains(q) || $0.address.lowercased().contains(q)
                || $0.district.lowercased().contains(q) || "\($0.id)" == q
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let origin, query.isEmpty {
                    Section {
                        ForEach(data.nearest(to: origin, count: 5)) { n in
                            Button { onSelect(n.point) } label: {
                                PointRow(point: n.point, distance: Distance.text(n.distance))
                            }
                        }
                    } header: {
                        T("list.nearby")
                    }
                }
                let mapped = filtered.filter { $0.position != nil }
                let districts = Dictionary(grouping: mapped, by: \.district).sorted { $0.key < $1.key }
                ForEach(districts, id: \.key) { district, items in
                    Section {
                        ForEach(items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { p in
                            Button { onSelect(p) } label: { PointRow(point: p) }
                        }
                    } header: {
                        Text(verbatim: districtLabel(district))
                    }
                }
                let unmapped = filtered.filter { $0.position == nil }
                if !unmapped.isEmpty {
                    Section {
                        ForEach(unmapped) { PointRow(point: $0) }
                    } header: {
                        T("list.unmapped")
                    } footer: {
                        T("list.unmapped.footer")
                    }
                }
            }
            .searchable(text: $query, prompt: L10n.tr("list.search"))
            .navigationTitle(L10n.tr("list.title", data.points.count))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
    }
}

private struct PointRow: View {
    let point: ReceptionPoint
    var distance: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: point.category.symbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(point.category.color, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: point.name)
                    .font(.body)
                    .foregroundStyle(Palette.ink)
                if let distance {
                    Text(verbatim: L10n.tr("nearest.distance", distance))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                }
                Text(verbatim: point.address)
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
                if point.quality.isApproximate {
                    T("list.approximate")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.red)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// "Бостандыкский" → "Бостандыкский район" / "Бостандық ауданы" / "Bostandyk district".
func districtLabel(_ district: String) -> String {
    L10n.tr("point.district", L10n.tr("district.\(district)"))
}
