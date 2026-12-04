import SwiftUI

/// Numbered steps, large and calm, with call buttons and the source at the end.
struct GuideView: View {
    let guide: Guide

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    T(guide.titleKey)
                        .font(.title.weight(.bold))
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    T(guide.introKey)
                        .font(.body)
                        .foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(guide.steps.enumerated()), id: \.element.id) { i, step in
                        StepRow(index: i + 1, step: step, guide: guide,
                                isLast: i == guide.steps.count - 1)
                    }
                }

                HStack(spacing: 10) {
                    ForEach(guide.callNumbers, id: \.self) { n in
                        Button {
                            Phone.call(n)
                        } label: {
                            Label(L10n.tr("help.call", n), systemImage: "phone.fill")
                        }
                        .buttonStyle(CompactButtonStyle(filled: n == guide.callNumbers.first))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    MetaLabel(text: L10n.tr("help.sources"))
                    ForEach(guide.sources, id: \.self) { key in
                        T(key)
                            .font(.footnote)
                            .foregroundStyle(Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Palette.paper)
        .navigationTitle(L10n.tr(guide.titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct StepRow: View {
    let index: Int
    let step: GuideStep
    let guide: Guide
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Text(verbatim: "\(index)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(Palette.onRed)
                    .frame(width: 32, height: 32)
                    .background(Palette.red, in: Circle())
                if !isLast {
                    Rectangle().fill(Palette.line).frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    T(guide.key(step))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: step.symbol)
                        .foregroundStyle(Palette.inkSoft)
                        .accessibilityHidden(true)
                }
                if step.hasNote {
                    T(guide.key(step) + ".note")
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 5)
            .padding(.bottom, isLast ? 0 : 22)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.tr("help.step.a11y", index) + ". " + L10n.tr(guide.key(step))
                            + (step.hasNote ? ". " + L10n.tr(guide.key(step) + ".note") : ""))
    }
}

/// Common beliefs that can hurt, with what to do instead.
struct MythsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                T("myths.intro")
                    .font(.body)
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(HelpContent.myths, id: \.self) { id in
                    VStack(alignment: .leading, spacing: 10) {
                        Label {
                            T("myth.\(id)")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Palette.inkSoft)
                        } icon: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.inkSoft)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L10n.tr("myths.a11y.myth") + ": " + L10n.tr("myth.\(id)"))
                        Label {
                            T("myth.\(id).fact")
                                .font(.body)
                                .foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.ok)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L10n.tr("myths.a11y.fact") + ": " + L10n.tr("myth.\(id).fact"))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.line))
                }
                VStack(alignment: .leading, spacing: 4) {
                    MetaLabel(text: L10n.tr("help.sources"))
                    T("source.dchs").font(.footnote).foregroundStyle(Palette.inkSoft)
                    T("source.usgs").font(.footnote).foregroundStyle(Palette.inkSoft)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
        .background(Palette.paper)
        .navigationTitle(L10n.tr("myths.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
