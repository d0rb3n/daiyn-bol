import SwiftUI

/// Map tab: offline scheme, category filters, zoom controls, list and legend.
struct MapScreen: View {
    private let data = MapData.shared

    @State private var camera = MapCamera.almaty
    @State private var categories: Set<PointCategory> = Set(PointCategory.allCases)
    @State private var showPharmacies = false
    @State private var selection: MapSelection?
    @State private var showList = false
    @State private var showLegend = false

    private var visiblePoints: [ReceptionPoint] {
        data.mappedPoints.filter { categories.contains($0.category) }
    }

    var body: some View {
        VStack(spacing: 0) {
            DataStatusBar()
            filterBar
            ZStack(alignment: .topTrailing) {
                SchemeMapView(data: data,
                              points: visiblePoints,
                              showPharmacies: showPharmacies,
                              selectedID: selection?.id,
                              camera: $camera,
                              onSelect: { selection = $0 })
                mapControls
                    .padding(12)
            }
        }
        .background(Palette.paper)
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
                case .point(let p): PointDetailView(point: p)
                case .pharmacy(let ph): PharmacyDetailView(pharmacy: ph)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        .sheet(isPresented: $showList) {
            PointListView { point in
                showList = false
                focus(on: point)
            }
        }
        .sheet(isPresented: $showLegend) {
            LegendView()
                .presentationDetents([.medium])
        }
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
                           color: Color.dynamic(light: 0x0F766E, dark: 0x4FD1C5),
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
            MapControlButton(symbol: "plus", label: L10n.tr("map.zoomIn")) { zoom(by: 2) }
            Divider()
            MapControlButton(symbol: "minus", label: L10n.tr("map.zoomOut")) { zoom(by: 0.5) }
            Divider()
            MapControlButton(symbol: "scope", label: L10n.tr("map.reset")) {
                withAnimation(.easeInOut(duration: 0.3)) { camera = .almaty }
            }
            Divider()
            MapControlButton(symbol: "info.circle", label: L10n.tr("map.legend")) { showLegend = true }
        }
        .frame(width: 48)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.line))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }

    private func zoom(by factor: CGFloat) {
        withAnimation(.easeInOut(duration: 0.25)) {
            camera = MapCamera(center: camera.center, scale: camera.scale * factor).clamped()
        }
    }

    private func focus(on point: ReceptionPoint) {
        guard let pos = point.position else { return }
        // The detail card covers the lower half of the map, so put the point
        // in the upper part of the visible area instead of the exact centre.
        let scale = max(camera.scale, 0.12)
        withAnimation(.easeInOut(duration: 0.35)) {
            camera = MapCamera(center: CGPoint(x: pos.x, y: pos.y + 170 / scale), scale: scale)
        }
        categories.insert(point.category)
        selection = .point(point)
    }
}

private struct FilterChip: View {
    let title: String
    let symbol: String
    let color: Color
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption.weight(.bold))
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
                            Image(systemName: cat.symbol)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(cat.color, in: Circle())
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
                        Image(systemName: "cross.fill")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Color.dynamic(light: 0x0F766E, dark: 0x4FD1C5),
                                        in: RoundedRectangle(cornerRadius: 6))
                    }
                } footer: {
                    T("legend.pharmacy.footer")
                }
            }
            .navigationTitle(L10n.tr("map.legend"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
