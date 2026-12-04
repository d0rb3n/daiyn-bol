import MapKit
import SwiftUI

enum MapMode { case scheme, apple }

/// Map tab: offline scheme (or Apple Maps when online), filters, controls,
/// and the "nearest point" card under the map.
struct MapScreen: View {
    private let data = MapData.shared

    @EnvironmentObject private var location: LocationService
    @EnvironmentObject private var connectivity: Connectivity
    @ObservedObject private var drill = Drill.shared

    @State private var camera = SchemeCamera.almaty
    @State private var applePosition: MapCameraPosition = .automatic
    @State private var mode: MapMode = .scheme
    @State private var mapSize = CGSize(width: 393, height: 450)
    @State private var categories: Set<PointCategory> = Set(PointCategory.allCases)
    @State private var showPharmacies = false
    @State private var selection: MapSelection?
    @State private var showList = false
    @State private var showLegend = false

    @State private var manualOrigin: CGPoint?
    @State private var picking = false
    @State private var centerWhenLocated = false
    @State private var showLocationOff = false
    /// A point the user tapped. Until then (and after "show nearest") the card,
    /// the dashed line and the arrow lead to the nearest point.
    @State private var chosen: ReceptionPoint?

    private var visiblePoints: [ReceptionPoint] {
        data.mappedPoints.filter { categories.contains($0.category) }
    }

    /// Manual spot wins over GPS: the user chose it on purpose.
    private var origin: Origin? {
        if let manualOrigin { return Origin(position: manualOrigin, source: .manual, accuracy: nil) }
        guard let loc = location.location else { return nil }
        return Origin(position: Geo.project(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude),
                      source: .gps, accuracy: CGFloat(loc.horizontalAccuracy))
    }

    /// Origin only when it is inside the city (otherwise distances are useless).
    private var usableOrigin: Origin? {
        guard let origin, !origin.isFarFromAlmaty else { return nil }
        return origin
    }

    private var nearest: NearbyPoint? {
        usableOrigin.flatMap { data.nearest(to: $0.position, count: 1).first }
    }

    /// Where the card and the line lead: the chosen point, or else the nearest.
    private var target: NearbyPoint? {
        if let chosen, let o = usableOrigin, let pos = chosen.position {
            return NearbyPoint(point: chosen, distance: pos.distance(to: o.position))
        }
        return nearest
    }

    private var isChosen: Bool {
        guard let chosen, let target else { return false }
        return target.point.id == chosen.id && chosen.id != nearest?.point.id
    }

    var body: some View {
        VStack(spacing: 0) {
            DataStatusBar()
            filterBar
            ZStack(alignment: .topTrailing) {
                mapLayer
                    .background(GeometryReader { g in
                        Color.clear
                            .onAppear { mapSize = g.size }
                            .onChange(of: g.size) { _, new in mapSize = new }
                    })
                mapControls
                    .padding(12)
            }
            .overlay(alignment: .topLeading) {
                modeSwitch.padding(12)
            }
            NearestCard(origin: origin,
                        nearest: target,
                        isChosen: isChosen,
                        picking: picking,
                        waitingForGPS: location.isAllowed && location.location == nil && manualOrigin == nil,
                        onUseGPS: locateMe,
                        onPick: { selection = nil; picking = true },
                        onCancelPick: { picking = false },
                        onClearManual: { manualOrigin = nil },
                        onShow: { focus(on: $0) },
                        onBackToNearest: backToNearest,
                        onMore: { showList = true })
        }
        .background(Palette.paper)
        .onAppear {
            location.start()
            showNearestAfterDrill()
        }
        .onChange(of: drill.wantsNearest) { _, _ in showNearestAfterDrill() }
        .onDisappear { location.stop() }
        .onChange(of: location.location) { _, _ in
            if centerWhenLocated, manualOrigin == nil, origin != nil {
                centerWhenLocated = false
                showOriginAndNearest()
            }
        }
        .onChange(of: selection) { _, sel in
            // Tapping a point on the map (or in the list) makes it the target.
            if case .point(let p) = sel { chosen = p }
        }
        .onChange(of: connectivity.isOnline) { _, online in
            if !online, mode == .apple { mode = .scheme }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showList = true
                } label: {
                    Label(L10n.tr("map.list"), systemImage: "list.bullet")
                }
            }
        }
        .sheet(item: $selection) { sel in
            Group {
                switch sel {
                case .point(let p): PointDetailView(point: p, distanceText: distanceText(to: p))
                case .pharmacy(let ph): PharmacyDetailView(pharmacy: ph)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        .sheet(isPresented: $showList) {
            PointListView(origin: usableOrigin?.position) { point in
                showList = false
                focus(on: point)
            }
        }
        .sheet(isPresented: $showLegend) {
            LegendView()
                .presentationDetents([.medium, .large])
        }
        .alert(L10n.tr("location.off.title"), isPresented: $showLocationOff) {
            Button(L10n.tr("location.openSettings")) { LocationService.openSystemSettings() }
            Button(L10n.tr("nearest.pickOnMap")) { picking = true }
            Button(L10n.tr("common.cancel"), role: .cancel) {}
        } message: {
            T("location.off.body")
        }
    }

    // MARK: Map

    @ViewBuilder
    private var mapLayer: some View {
        switch mode {
        case .scheme:
            SchemeMapView(data: data,
                          points: visiblePoints,
                          showPharmacies: showPharmacies,
                          selectedID: selection?.id,
                          camera: $camera,
                          origin: origin,
                          routeTarget: target?.point.position,
                          picking: picking,
                          onPick: setManualOrigin,
                          onSelect: { selection = $0 })
        case .apple:
            AppleMapView(points: visiblePoints,
                         pharmacies: showPharmacies ? data.pharmacies : [],
                         position: $applePosition,
                         selectedID: appleSelection,
                         origin: origin,
                         routeTarget: target?.point.position,
                         picking: picking,
                         onPick: setManualOrigin,
                         onCameraChange: { camera = SchemeCamera(region: $0, size: mapSize) })
        }
    }

    /// Apple Maps selects by MapSelection.id; the sheet works with MapSelection.
    private var appleSelection: Binding<String?> {
        Binding(
            get: { selection?.id },
            set: { id in
                guard let id else { selection = nil; return }
                if id.hasPrefix("ph"), let n = Int(id.dropFirst(2)),
                   let ph = data.pharmacies.first(where: { $0.id == n }) {
                    selection = .pharmacy(ph)
                } else if id.hasPrefix("p"), let n = Int(id.dropFirst(1)),
                          let p = data.points.first(where: { $0.id == n }) {
                    selection = .point(p)
                }
            })
    }

    private var modeSwitch: some View {
        HStack(spacing: 0) {
            ModeButton(title: L10n.tr("map.mode.scheme"), isOn: mode == .scheme, enabled: true) {
                mode = .scheme
            }
            ModeButton(title: "Apple Maps", isOn: mode == .apple, enabled: connectivity.isOnline) {
                applePosition = .region(camera.region(in: mapSize))
                mode = .apple
            }
            .accessibilityHint(connectivity.isOnline ? "" : L10n.tr("map.mode.needsInternet"))
        }
        .padding(3)
        .background(Palette.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.line))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }

    // MARK: Location

    private func locateMe() {
        chosen = nil
        manualOrigin = nil
        picking = false
        if location.isDenied {
            showLocationOff = true
            return
        }
        if location.isUndecided { location.requestPermission() }
        location.start()
        if origin != nil {
            showOriginAndNearest()
        } else {
            centerWhenLocated = true
        }
    }

    private func setManualOrigin(_ p: CGPoint) {
        manualOrigin = p
        chosen = nil
        picking = false
        showOriginAndNearest()
    }

    /// Fit the user and the nearest point on screen together.
    private func showOriginAndNearest() {
        guard let o = usableOrigin else { return }
        var cam: SchemeCamera
        if let target = nearest?.point.position {
            let dx = max(abs(target.x - o.position.x), 1)
            let dy = max(abs(target.y - o.position.y), 1)
            let fit = min(mapSize.width * 0.55 / dx, mapSize.height * 0.55 / dy)
            cam = SchemeCamera(center: CGPoint(x: (o.position.x + target.x) / 2, y: (o.position.y + target.y) / 2),
                               scale: min(fit, 0.25)).clamped()
        } else {
            cam = SchemeCamera(center: o.position, scale: 0.1)
        }
        move(to: cam)
    }

    /// After a practice alarm: show where the user is and the nearest point.
    private func showNearestAfterDrill() {
        guard drill.wantsNearest else { return }
        drill.wantsNearest = false
        chosen = nil
        selection = nil
        if manualOrigin != nil { showOriginAndNearest() } else { locateMe() }
    }

    private func backToNearest() {
        chosen = nil
        selection = nil
        showOriginAndNearest()
    }

    private func move(to cam: SchemeCamera) {
        withAnimation(.easeInOut(duration: 0.35)) {
            camera = cam
            if mode == .apple { applePosition = .region(cam.region(in: mapSize)) }
        }
    }

    private func distanceText(to point: ReceptionPoint) -> String? {
        guard let o = usableOrigin, let pos = point.position else { return nil }
        return L10n.tr(o.source == .gps ? "point.distanceFromYou" : "point.distanceFromSpot",
                       Distance.text(pos.distance(to: o.position)))
    }

    // MARK: Filters

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PointCategory.allCases) { cat in
                    FilterChip(title: L10n.tr(cat.titleKey), symbol: cat.symbol, color: cat.color,
                               isOn: categories.contains(cat)) {
                        if categories.contains(cat) { categories.remove(cat) } else { categories.insert(cat) }
                    }
                }
                FilterChip(title: L10n.tr("category.pharmacy"), symbol: "cross.fill",
                           color: Palette.pharmacy,
                           isOn: showPharmacies) {
                    showPharmacies.toggle()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Palette.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
    }

    // MARK: Controls

    private var mapControls: some View {
        VStack(spacing: 0) {
            if mode == .scheme {
                MapControlButton(symbol: "plus", label: L10n.tr("map.zoomIn")) { zoom(by: 2) }
                Divider()
                MapControlButton(symbol: "minus", label: L10n.tr("map.zoomOut")) { zoom(by: 0.5) }
                Divider()
            }
            MapControlButton(symbol: origin?.source == .gps ? "location.fill" : "location",
                             label: L10n.tr("map.locate"), action: locateMe)
            Divider()
            MapControlButton(symbol: "scope", label: L10n.tr("map.reset")) { move(to: .almaty) }
            Divider()
            MapControlButton(symbol: "info.circle", label: L10n.tr("map.legend")) { showLegend = true }
        }
        .frame(width: 48)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.line))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        .padding(.top, mode == .apple ? 44 : 0) // leave room for Apple's compass
    }

    private func zoom(by factor: CGFloat) {
        withAnimation(.easeInOut(duration: 0.25)) {
            camera = SchemeCamera(center: camera.center, scale: camera.scale * factor).clamped()
        }
    }

    private func focus(on point: ReceptionPoint) {
        guard let pos = point.position else { return }
        // The detail card covers the lower half of the map, so put the point
        // in the upper part of the visible area instead of the exact centre.
        let scale = max(camera.scale, 0.12)
        let offset = mapSize.height * 0.22
        move(to: SchemeCamera(center: CGPoint(x: pos.x, y: pos.y + offset / scale), scale: scale))
        categories.insert(point.category)
        selection = .point(point)
    }
}

private struct ModeButton: View {
    let title: String
    let isOn: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isOn ? Palette.onRed : Palette.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(isOn ? Palette.red : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct FilterChip: View {
    let title: String
    let symbol: String
    let color: Color
    let isOn: Bool
    let action: () -> Void
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        // Black icons mode: the chip is black and white too, the picture tells the type.
        let color = settings.monoIcons ? Palette.ink : self.color
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(isOn ? Palette.surface : color)
                    .frame(width: 22, height: 22)
                    .background(isOn ? color : Color.clear, in: Circle())
                    .overlay(Circle().strokeBorder(color, lineWidth: isOn ? 0 : 1.5))
                Text(verbatim: title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.ink)
            }
            .padding(.leading, 6)
            .padding(.trailing, 12)
            .frame(minHeight: 44)
            .background(
                Capsule().fill(isOn ? color.opacity(0.12) : Color.clear)
            )
            .overlay(Capsule().strokeBorder(isOn ? color.opacity(0.5) : Palette.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint(L10n.tr("map.filter.hint"))
    }
}

private struct MapControlButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.ink)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// Explains every map symbol in words (meaning is never carried by colour alone).
struct LegendView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(PointCategory.allCases) { cat in
                        Label {
                            T(cat.titleKey)
                        } icon: {
                            CategoryIcon(symbol: cat.symbol, color: cat.color, size: 26)
                        }
                    }
                    Label {
                        T("legend.approximate")
                    } icon: {
                        Circle()
                            .strokeBorder(Palette.inkSoft, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
                            .frame(width: 26, height: 26)
                    }
                } header: {
                    T("legend.points")
                } footer: {
                    T("legend.points.footer")
                }
                Section {
                    Label {
                        T("category.pharmacy")
                    } icon: {
                        CategoryIcon(symbol: "cross.fill", color: Palette.pharmacy, size: 22,
                                     weight: .heavy, rounded: true)
                    }
                } footer: {
                    T("legend.pharmacy.footer")
                }
                Section {
                    Label {
                        T("legend.gps")
                    } icon: {
                        Circle()
                            .fill(Color.dynamic(light: 0x0A6CFF, dark: 0x4C9BFF))
                            .frame(width: 14, height: 14)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 3).frame(width: 20, height: 20))
                            .frame(width: 26, height: 26)
                    }
                    Label {
                        T("legend.manual")
                    } icon: {
                        Image(systemName: "figure.stand")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Palette.paper)
                            .frame(width: 26, height: 26)
                            .background(Palette.ink, in: Circle())
                    }
                    Label {
                        T("legend.line")
                    } icon: {
                        Path { p in
                            p.move(to: CGPoint(x: 1, y: 13))
                            p.addLine(to: CGPoint(x: 25, y: 13))
                        }
                        .stroke(Palette.ink, style: StrokeStyle(lineWidth: 2.5, dash: [5, 4]))
                        .frame(width: 26, height: 26)
                    }
                } header: {
                    T("legend.you")
                }
            }
            .navigationTitle(L10n.tr("map.legend"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
