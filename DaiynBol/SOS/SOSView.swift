import SwiftUI

/// "SOS" tab. One big button; the signal starts only when the user presses it.
struct SOSView: View {
    @StateObject private var signal = SOSSignal()

    var body: some View {
        VStack(spacing: 0) {
            DataStatusBar()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Button {
                        signal.start()
                    } label: {
                        VStack(spacing: 6) {
                            Text(verbatim: "SOS")
                                .font(.system(size: 56, weight: .black, design: .rounded))
                            T("sos.start")
                                .font(.headline)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(Palette.onRed)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 180)
                        .background(Palette.red, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr("sos.start.a11y"))
                    .accessibilityHint(L10n.tr("sos.start.hint"))

                    VStack(alignment: .leading, spacing: 8) {
                        T("sos.title")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Palette.ink)
                            .accessibilityAddTraits(.isHeader)
                        T("sos.intro")
                            .font(.body)
                            .foregroundStyle(Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        MetaLabel(text: L10n.tr("sos.options"))
                        Card {
                            OptionRow(symbol: "flashlight.on.fill", key: "sos.opt.light", isOn: $signal.useLight)
                            if !SOSSignal.hasTorch {
                                T("sos.noTorch")
                                    .font(.footnote)
                                    .foregroundStyle(Palette.inkSoft)
                                    .padding(.horizontal, 14)
                                    .padding(.bottom, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Divider().overlay(Palette.line).padding(.leading, 54)
                            OptionRow(symbol: "speaker.wave.3.fill", key: "sos.opt.sound", isOn: $signal.useSound)
                            Divider().overlay(Palette.line).padding(.leading, 54)
                            OptionRow(symbol: "iphone.radiowaves.left.and.right", key: "sos.opt.screen",
                                      noteKey: "sos.opt.screen.note", isOn: $signal.useScreen)
                            Divider().overlay(Palette.line).padding(.leading, 54)
                            OptionRow(symbol: "iphone.gen3.radiowaves.left.and.right", key: "sos.opt.vibration",
                                      isOn: $signal.useVibration)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Tip(symbol: "speaker.plus", key: "sos.tip.volume")
                        Tip(symbol: "battery.50", key: "sos.tip.battery")
                        Tip(symbol: "hammer", key: "sos.tip.knock")
                    }

                    Button {
                        Phone.call("112")
                    } label: {
                        Label(L10n.tr("help.call", "112"), systemImage: "phone.fill")
                    }
                    .buttonStyle(CompactButtonStyle(filled: false))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
        }
        .background(Palette.paper)
        .fullScreenCover(isPresented: Binding(get: { signal.isRunning }, set: { if !$0 { signal.stop() } })) {
            SOSActiveView(signal: signal)
        }
    }
}

private struct OptionRow: View {
    let symbol: String
    let key: String
    var noteKey: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbol)
                    .foregroundStyle(Palette.red)
                    .frame(width: 26)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    T(key).foregroundStyle(Palette.ink)
                    if let noteKey {
                        T(noteKey)
                            .font(.footnote)
                            .foregroundStyle(Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .tint(Palette.red)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 52)
    }
}

private struct Tip: View {
    let symbol: String
    let key: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(Palette.inkSoft)
                .frame(width: 22)
                .accessibilityHidden(true)
            T(key)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Signal running

/// Full screen while the signal plays. Lit phases are white, pauses are black,
/// so the screen itself is a light rescuers can see.
private struct SOSActiveView: View {
    @ObservedObject var signal: SOSSignal
    @State private var battery: Float = UIDevice.current.batteryLevel

    var body: some View {
        let lit = signal.isLit
        let fg: Color = lit ? .black : .white
        ZStack {
            (lit ? Color.white : Color.black).ignoresSafeArea()
            VStack(spacing: 20) {
                Spacer()
                Text(verbatim: "SOS")
                    .font(.system(size: 120, weight: .black, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(lit ? Color.black : Color(hex: 0xFF5A4E))
                    .accessibilityHidden(true)
                Text(verbatim: "· · ·  — — —  · · ·")
                    .font(.title2.monospaced().weight(.bold))
                    .foregroundStyle(fg.opacity(0.8))
                    .accessibilityHidden(true)
                if let start = signal.startedAt {
                    TimelineView(.periodic(from: start, by: 1)) { ctx in
                        Text(verbatim: L10n.tr("sos.running", elapsed(from: start, to: ctx.date))
                             + (battery >= 0 ? "  ·  " + L10n.tr("sos.battery", Int(battery * 100)) : ""))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(fg)
                    }
                }
                Spacer()
                Button {
                    Phone.call("112")
                } label: {
                    Label(L10n.tr("help.call", "112"), systemImage: "phone.fill")
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .foregroundStyle(lit ? Color.white : Color.black)
                        .background(lit ? Color.black : Color.white, in: RoundedRectangle(cornerRadius: 16))
                }
                Button {
                    signal.stop()
                } label: {
                    T("sos.stop")
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .foregroundStyle(fg)
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(fg, lineWidth: 2))
                }
                .accessibilityHint(L10n.tr("sos.stop.hint"))
            }
            .padding(24)
        }
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            battery = UIDevice.current.batteryLevel
            UIAccessibility.post(notification: .announcement, argument: L10n.tr("sos.a11y.started"))
        }
        .onDisappear { UIDevice.current.isBatteryMonitoringEnabled = false }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
            battery = UIDevice.current.batteryLevel
        }
        .accessibilityElement(children: .contain)
    }

    private func elapsed(from a: Date, to b: Date) -> String {
        let s = max(0, Int(b.timeIntervalSince(a)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
