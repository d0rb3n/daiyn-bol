import SwiftUI
import UIKit

// MARK: - Card that starts the drill

/// Shown on the "Готовность" tab.
struct DrillCard: View {
    @ObservedObject private var drill = Drill.shared
    @State private var delay = Drill.delays[0]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MetaLabel(text: L10n.tr("drill.title"))
            T("drill.intro")
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            switch drill.phase {
            case .waiting(let until):
                waiting(until: until)
            default:
                idle
            }

            if drill.permissionDenied {
                VStack(alignment: .leading, spacing: 6) {
                    T("drill.notifOff")
                        .font(.footnote)
                        .foregroundStyle(Palette.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(L10n.tr("drill.openSettings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.footnote.weight(.semibold))
                }
            }

            T("drill.real")
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.line))
    }

    private var idle: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker(L10n.tr("drill.delay"), selection: $delay) {
                ForEach(Drill.delays, id: \.self) { s in
                    Text(verbatim: Self.delayText(s)).tag(s)
                }
            }
            .pickerStyle(.segmented)

            Button {
                Task { await drill.start(after: delay) }
            } label: {
                Label(L10n.tr("drill.start"), systemImage: "bell.and.waves.left.and.right.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CompactButtonStyle(filled: true))

            T(Drill.usesSystemAlarm ? "drill.lockHint.alarm" : "drill.lockHint")
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func waiting(until: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let left = max(0, Int(until.timeIntervalSince(ctx.date).rounded(.up)))
                Text(verbatim: L10n.tr("drill.countdown", left))
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(Palette.red)
            }
            T(Drill.usesSystemAlarm ? "drill.lockHint.alarm" : "drill.lockHint")
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button(L10n.tr("drill.cancel"), role: .cancel) { drill.cancel() }
                .buttonStyle(CompactButtonStyle(filled: false))
        }
    }

    static func delayText(_ s: Int) -> String {
        s < 60 ? L10n.tr("drill.sec", s) : L10n.tr("drill.min", s / 60)
    }
}

// MARK: - The alarm screen

/// Full screen while the alarm sounds. Says plainly that this is a drill.
struct DrillAlarmView: View {
    @ObservedObject private var drill = Drill.shared
    @ObservedObject private var signal = Drill.shared.signal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Red and black both keep white text readable.
    private var background: Color {
        (signal.isLit || reduceMotion) ? Color(red: 0.72, green: 0.07, blue: 0.07) : .black
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(verbatim: L10n.tr("drill.alarm.tag"))
                .font(.footnote.monospaced().weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.white, lineWidth: 1.5))

            VStack(alignment: .leading, spacing: 8) {
                T("drill.alarm.title")
                    .font(.system(size: 40, weight: .black))
                    .accessibilityAddTraits(.isHeader)
                T("drill.alarm.note")
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 12) {
                Step(number: 1, key: "drill.alarm.step1")
                Step(number: 2, key: "drill.alarm.step2")
                Step(number: 3, key: "drill.alarm.step3")
            }

            Spacer(minLength: 0)

            if case .alarm(let since) = drill.phase {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let s = max(0, Int(ctx.date.timeIntervalSince(since)))
                    Text(verbatim: L10n.tr("drill.alarm.elapsed", String(format: "%d:%02d", s / 60, s % 60)))
                        .font(.subheadline.monospacedDigit())
                }
            }

            Button {
                drill.stop()
            } label: {
                Text(verbatim: L10n.tr("drill.alarm.stop"))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityHint(L10n.tr("drill.alarm.stop.hint"))
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(background.ignoresSafeArea())
        .animation(.linear(duration: 0.08), value: signal.isLit)
    }

    private struct Step: View {
        let number: Int
        let key: String

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: "\(number)")
                    .font(.headline.monospacedDigit())
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.2), in: Circle())
                T(key)
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
