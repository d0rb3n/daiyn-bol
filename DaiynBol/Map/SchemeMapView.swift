import SwiftUI

/// What part of the city is visible: centre in map metres + zoom in points per metre.
struct SchemeCamera: Equatable {
    var center: CGPoint
    var scale: CGFloat

    static let minScale: CGFloat = 0.008   // whole city and suburbs
    static let maxScale: CGFloat = 0.6     // a few blocks
    static let detailScale: CGFloat = 0.045 // from here markers get icons

    static let almaty = SchemeCamera(center: Geo.project(lat: 43.245, lon: 76.905), scale: 0.0175)

    func clamped() -> SchemeCamera {
        SchemeCamera(center: center, scale: min(max(scale, Self.minScale), Self.maxScale))
    }

    func toScreen(_ p: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: size.width / 2 + (p.x - center.x) * scale,
                y: size.height / 2 + (p.y - center.y) * scale)
    }

    func toMap(_ s: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: center.x + (s.x - size.width / 2) / scale,
                y: center.y + (s.y - size.height / 2) / scale)
    }
}

enum MapSelection: Identifiable, Equatable {
    case point(ReceptionPoint)
    case pharmacy(Pharmacy)

    var id: String {
        switch self {
        case .point(let p): "p\(p.id)"
        case .pharmacy(let p): "ph\(p.id)"
        }
    }
}

/// The offline scheme of Almaty, drawn from bundled OpenStreetMap data.
/// Everything is drawn in one Canvas, so 384 points + 13k road vertices stay smooth.
struct SchemeMapView: View {
    let data: MapData
    let points: [ReceptionPoint]
    let showPharmacies: Bool
    let selectedID: String?
    @Binding var camera: SchemeCamera
    /// Where the user is (GPS) or the spot they chose by hand.
    var origin: Origin? = nil
    /// Nearest point: a dashed straight line is drawn to it.
    var routeTarget: CGPoint? = nil
    /// When true, the next tap sets the manual location instead of selecting.
    var picking: Bool = false
    var onPick: (CGPoint) -> Void = { _ in }
    var onSelect: (MapSelection?) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var settings: AppSettings
    @State private var dragAnchor: CGPoint?
    @State private var pinchStart: SchemeCamera?

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            Canvas { ctx, size in
                draw(in: &ctx, size: size)
            } symbols: {
                ForEach(PointCategory.allCases) { cat in
                    Image(systemName: cat.symbol)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .tag(cat.rawValue)
                }
                Image(systemName: "cross.fill")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(.white)
                    .tag("pharmacy")
                // Black pictograms for the "black icons" mode (big and small zoom).
                ForEach(PointCategory.allCases) { cat in
                    Image(systemName: cat.symbol)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.black)
                        .tag("mono-" + cat.rawValue)
                    Image(systemName: cat.symbol)
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(.black)
                        .tag("mono-s-" + cat.rawValue)
                }
                Image(systemName: "cross.fill")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(.black)
                    .tag("mono-pharmacy")
                Image(systemName: "figure.stand")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.dynamic(light: 0xFFFFFF, dark: 0x151311))
                    .tag("manual")
            }
            .background(mapBackground)
            .contentShape(Rectangle())
            .gesture(panGesture(size: size).simultaneously(with: zoomGesture(size: size)))
            .onTapGesture(coordinateSpace: .local) { location in
                if picking {
                    onPick(camera.toMap(location, in: size))
                } else {
                    onSelect(hitTest(location, size: size))
                }
            }
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(L10n.tr("map.a11y.label", points.count))
        .accessibilityHint(L10n.tr("map.a11y.hint"))
    }

    // MARK: Gestures

    private func panGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                guard pinchStart == nil else { dragAnchor = nil; return }
                if dragAnchor == nil {
                    // Remember where the drag started in map metres, so pan stays exact
                    // even after a pinch interrupted it.
                    dragAnchor = CGPoint(x: camera.center.x + value.translation.width / camera.scale,
                                         y: camera.center.y + value.translation.height / camera.scale)
                }
                guard let a = dragAnchor else { return }
                camera.center = CGPoint(x: a.x - value.translation.width / camera.scale,
                                        y: a.y - value.translation.height / camera.scale)
            }
            .onEnded { _ in dragAnchor = nil }
    }

    private func zoomGesture(size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinchStart == nil { pinchStart = camera }
                guard let start = pinchStart else { return }
                // Keep the map point under the fingers in place while zooming.
                let anchor = value.startLocation
                let world = start.toMap(anchor, in: size)
                let scale = min(max(start.scale * value.magnification, SchemeCamera.minScale), SchemeCamera.maxScale)
                camera = SchemeCamera(
                    center: CGPoint(x: world.x - (anchor.x - size.width / 2) / scale,
                                    y: world.y - (anchor.y - size.height / 2) / scale),
                    scale: scale)
            }
            .onEnded { _ in
                pinchStart = nil
                dragAnchor = nil
            }
    }

    // MARK: Hit testing

    private func hitTest(_ location: CGPoint, size: CGSize) -> MapSelection? {
        let radius: CGFloat = 24 // generous touch target
        var best: (d: CGFloat, sel: MapSelection)?
        for p in points {
            guard let pos = p.position else { continue }
            let d = camera.toScreen(pos, in: size).distance(to: location)
            if d < radius, d < (best?.d ?? .infinity) { best = (d, .point(p)) }
        }
        if best == nil, showPharmacies {
            for ph in data.pharmacies {
                let d = camera.toScreen(ph.position, in: size).distance(to: location)
                if d < radius * 0.8, d < (best?.d ?? .infinity) { best = (d, .pharmacy(ph)) }
            }
        }
        return best?.sel
    }

    // MARK: Drawing

    private var isDark: Bool { colorScheme == .dark }
    private var mapBackground: Color { Color.dynamic(light: 0xEFE8DE, dark: 0x1A1816) }

    private func draw(in ctx: inout GraphicsContext, size: CGSize) {
        let s = camera.scale
        let transform = CGAffineTransform(translationX: size.width / 2, y: size.height / 2)
            .scaledBy(x: s, y: s)
            .translatedBy(x: -camera.center.x, y: -camera.center.y)

        // Rivers
        ctx.stroke(data.rivers.applying(transform),
                   with: .color(Color.dynamic(light: 0x7FA7C9, dark: 0x3E6A8F)),
                   style: StrokeStyle(lineWidth: s > 0.05 ? 2 : 1.2, lineCap: .round, lineJoin: .round))

        // Roads: casing first, then fill, minor roads below major ones.
        let roadFill = Color.dynamic(light: 0xFFFFFF, dark: 0x3A3631, hcDark: 0x5A534B)
        let roadCasing = Color.dynamic(light: 0xCFC3B3, dark: 0x0E0D0C, hcLight: 0x8A7F73, hcDark: 0x000000)
        let widths: [CGFloat] = [
            s > 0.05 ? 5 : 3.2,
            s > 0.05 ? 4 : 2.4,
            s > 0.05 ? 2.6 : 1.1,
        ]
        for rank in [2, 1, 0] {
            if rank == 2 && s < 0.012 { continue }
            let path = data.roads[rank].applying(transform)
            ctx.stroke(path, with: .color(roadCasing),
                       style: StrokeStyle(lineWidth: widths[rank] + 1.4, lineCap: .round, lineJoin: .round))
            ctx.stroke(path, with: .color(roadFill),
                       style: StrokeStyle(lineWidth: widths[rank], lineCap: .round, lineJoin: .round))
        }

        drawLabels(in: &ctx, size: size)

        // Pharmacies (reference layer, small and below official points)
        if showPharmacies {
            let mono = settings.monoIcons
            let r: CGFloat = s > SchemeCamera.detailScale ? 7 : (mono ? 4 : 3)
            for ph in data.pharmacies {
                let p = camera.toScreen(ph.position, in: size)
                guard p.x > -20, p.y > -20, p.x < size.width + 20, p.y < size.height + 20 else { continue }
                let rect = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
                let square = Path(roundedRect: rect, cornerRadius: r * 0.35)
                if mono {
                    ctx.fill(square, with: .color(.white))
                    ctx.stroke(square, with: .color(.black), lineWidth: 1.2)
                } else {
                    ctx.fill(square, with: .color(Palette.pharmacy))
                }
                if s > SchemeCamera.detailScale,
                   let sym = ctx.resolveSymbol(id: mono ? "mono-pharmacy" : "pharmacy") {
                    ctx.draw(sym, at: p)
                }
            }
        }

        drawRoute(in: &ctx, size: size)

        // Official reception points
        let detailed = s > SchemeCamera.detailScale
        var selectedPoint: (CGPoint, ReceptionPoint)?
        for pt in points {
            guard let pos = pt.position else { continue }
            let p = camera.toScreen(pos, in: size)
            guard p.x > -30, p.y > -30, p.x < size.width + 30, p.y < size.height + 30 else { continue }
            if selectedID == "p\(pt.id)" { selectedPoint = (p, pt); continue }
            drawMarker(pt, at: p, detailed: detailed, selected: false, in: &ctx)
        }
        if let (p, pt) = selectedPoint {
            drawMarker(pt, at: p, detailed: true, selected: true, in: &ctx)
        }

        drawOrigin(in: &ctx, size: size)
        drawScaleBar(in: &ctx, size: size)
    }

    /// Straight dashed line from the user to the nearest point ("по прямой").
    private func drawRoute(in ctx: inout GraphicsContext, size: CGSize) {
        guard let origin, let target = routeTarget, !origin.isFarFromAlmaty else { return }
        var line = Path()
        line.move(to: camera.toScreen(origin.position, in: size))
        line.addLine(to: camera.toScreen(target, in: size))
        let ink = Color.dynamic(light: 0x1B1714, dark: 0xF2EDE6)
        ctx.stroke(line, with: .color(Color.dynamic(light: 0xFFFFFF, dark: 0x151311)),
                   style: StrokeStyle(lineWidth: 5, lineCap: .round))
        ctx.stroke(line, with: .color(ink),
                   style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [6, 5]))
    }

    /// GPS: blue dot with accuracy circle. Manual: dark marker with a person.
    private func drawOrigin(in ctx: inout GraphicsContext, size: CGSize) {
        guard let origin else { return }
        let p = camera.toScreen(origin.position, in: size)
        let outline = Color.dynamic(light: 0xFFFFFF, dark: 0x151311)
        switch origin.source {
        case .gps:
            let blue = Color.dynamic(light: 0x0A6CFF, dark: 0x4C9BFF)
            if let acc = origin.accuracy {
                let r = acc * camera.scale
                if r > 12 {
                    let rect = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
                    ctx.fill(Path(ellipseIn: rect), with: .color(blue.opacity(0.12)))
                    ctx.stroke(Path(ellipseIn: rect), with: .color(blue.opacity(0.35)), lineWidth: 1)
                }
            }
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 10, y: p.y - 10, width: 20, height: 20)),
                     with: .color(outline))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)),
                     with: .color(blue))
        case .manual:
            let ink = Color.dynamic(light: 0x1B1714, dark: 0xF2EDE6)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)),
                     with: .color(outline))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 14, y: p.y - 14, width: 28, height: 28)),
                     with: .color(ink))
            if let sym = ctx.resolveSymbol(id: "manual") { ctx.draw(sym, at: p) }
        }
    }

    private func drawMarker(_ pt: ReceptionPoint, at p: CGPoint, detailed: Bool, selected: Bool,
                            in ctx: inout GraphicsContext) {
        let mono = settings.monoIcons
        // In "black icons" mode: white disc, black ring, black pictogram — the
        // pictogram stays visible even zoomed out, so no colour is needed at all.
        let color = mono ? Color.black : pt.category.color
        let r: CGFloat = selected ? 16 : (detailed ? 11 : (mono ? 7.5 : 4.5))
        let rect = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
        let outline = Color.dynamic(light: 0xFFFFFF, dark: 0x151311)

        if selected {
            let halo = rect.insetBy(dx: -6, dy: -6)
            ctx.fill(Path(ellipseIn: halo), with: .color(color.opacity(mono ? 0.3 : 0.25)))
        }
        if mono {
            ctx.fill(Path(ellipseIn: rect), with: .color(.white))
            ctx.stroke(Path(ellipseIn: rect), with: .color(.black), lineWidth: selected ? 2 : 1.4)
        } else {
            ctx.fill(Path(ellipseIn: rect.insetBy(dx: -1.5, dy: -1.5)), with: .color(outline))
            ctx.fill(Path(ellipseIn: rect), with: .color(color))
        }

        if pt.quality.isApproximate {
            // Approximate location: dashed ring, so it is not shown by colour alone.
            let ring = Color.dynamic(light: 0x000000, dark: 0xFFFFFF)
            ctx.stroke(Path(ellipseIn: rect.insetBy(dx: -4, dy: -4)), with: .color(mono ? ring : color),
                       style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
        }
        let symbolID = mono ? (detailed ? "mono-" : "mono-s-") + pt.category.rawValue : pt.category.rawValue
        if detailed || mono, let sym = ctx.resolveSymbol(id: symbolID) {
            ctx.draw(sym, at: p)
        }
    }

    private func drawLabels(in ctx: inout GraphicsContext, size: CGSize) {
        let s = camera.scale
        guard s > 0.03 else { return }
        let maxRank = s > 0.09 ? 2 : (s > 0.05 ? 1 : 0)
        var taken: [CGRect] = []
        var drawn = 0
        let ink = Color.dynamic(light: 0x4A423A, dark: 0xC9BFB3, hcLight: 0x1B1714, hcDark: 0xF2EDE6)
        for label in data.labels where label.rank <= maxRank {
            let p = camera.toScreen(label.anchor, in: size)
            guard p.x > 0, p.y > 0, p.x < size.width, p.y < size.height else { continue }
            let name = label.names[settings.language] ?? label.names[.ru] ?? ""
            let text = ctx.resolve(Text(verbatim: name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ink))
            let tsize = text.measure(in: CGSize(width: 300, height: 30))
            // Axis-aligned box around the rotated label, used for collision checks.
            let w = abs(tsize.width * cos(label.angle)) + abs(tsize.height * sin(label.angle))
            let h = abs(tsize.width * sin(label.angle)) + abs(tsize.height * cos(label.angle))
            let box = CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h).insetBy(dx: -6, dy: -6)
            if taken.contains(where: { $0.intersects(box) }) { continue }
            taken.append(box)
            var layer = ctx
            layer.translateBy(x: p.x, y: p.y)
            layer.rotate(by: .radians(label.angle))
            // Halo so names stay readable over roads.
            let halo = ctx.resolve(Text(verbatim: name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(mapBackground))
            for dx in [-1.0, 1.0] { for dy in [-1.0, 1.0] { layer.draw(halo, at: CGPoint(x: dx, y: dy)) } }
            layer.draw(text, at: .zero)
            drawn += 1
            if drawn > 40 { break }
        }
    }

    private func drawScaleBar(in ctx: inout GraphicsContext, size: CGSize) {
        // Pick a round distance that is ~70–120 pt long.
        let candidates: [CGFloat] = [50, 100, 200, 500, 1000, 2000, 5000, 10000]
        let metres = candidates.first { $0 * camera.scale >= 70 } ?? 10000
        let length = metres * camera.scale
        let origin = CGPoint(x: 16, y: size.height - 24)
        var bar = Path()
        bar.move(to: CGPoint(x: origin.x, y: origin.y - 5))
        bar.addLine(to: origin)
        bar.addLine(to: CGPoint(x: origin.x + length, y: origin.y))
        bar.addLine(to: CGPoint(x: origin.x + length, y: origin.y - 5))
        let ink = Color.dynamic(light: 0x1B1714, dark: 0xF2EDE6)
        ctx.stroke(bar, with: .color(ink), lineWidth: 2)
        let label = metres >= 1000 ? L10n.tr("map.km", Int(metres / 1000)) : L10n.tr("map.m", Int(metres))
        ctx.draw(Text(verbatim: label).font(.caption2.monospaced().weight(.semibold)).foregroundStyle(ink),
                 at: CGPoint(x: origin.x + length + 6, y: origin.y - 3), anchor: .leading)
    }
}
