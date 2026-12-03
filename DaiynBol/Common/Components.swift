import SwiftUI

/// Strip shown at the top of every tab: is there internet, and how old is the data.
/// Transparency: the user always sees which official list the app relies on.
struct DataStatusBar: View {
    @EnvironmentObject private var net: Connectivity

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(net.isOnline ? Palette.ok : Palette.signal)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            MetaLabel(text: L10n.tr(net.isOnline ? "status.online" : "status.offline"))
            Spacer(minLength: 8)
            MetaLabel(text: L10n.tr("status.dataDate"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Palette.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

/// A calm seismogram line: the visual motif of the app.
/// Low amplitude on purpose — it should read as "prepared", not "panic".
struct SeismogramLine: View {
    var color: Color = Palette.red
    var drawn: CGFloat = 1

    var body: some View {
        SeismogramShape()
            .trim(from: 0, to: drawn)
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}

private struct SeismogramShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let mid = rect.midY
        let steps = 120
        p.move(to: CGPoint(x: rect.minX, y: mid))
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let x = rect.minX + t * rect.width
            // small noise everywhere, one short burst a bit left of centre
            let burst = exp(-pow((t - 0.42) * 9, 2))
            let wobble = sin(t * 95) * 0.06 + sin(t * 37) * 0.04
            let y = mid - (wobble + burst * sin(t * 160) * 0.9) * rect.height / 2
            p.addLine(to: CGPoint(x: x, y: y))
        }
        return p
    }
}

/// Placeholder for tabs that come in later stages.
struct ComingSoonView: View {
    let icon: String
    let titleKey: String
    let bodyKey: String

    var body: some View {
        VStack(spacing: 0) {
            DataStatusBar()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: icon)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(Palette.red)
                        .accessibilityHidden(true)
                    T(titleKey)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Palette.ink)
                    T(bodyKey)
                        .font(.body)
                        .foregroundStyle(Palette.inkSoft)
                    MetaLabel(text: L10n.tr("common.inProgress"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
        }
        .background(Palette.paper)
    }
}
