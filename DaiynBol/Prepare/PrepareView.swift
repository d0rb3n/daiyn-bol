import SwiftUI

/// "Готовность" tab: the emergency bag checklist.
/// Marks are kept only on this phone (see the data map in Settings).
struct PrepareView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var confirmReset = false

    private var packedCount: Int {
        GoBag.essentials.filter { settings.packed.contains($0.id) }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            DataStatusBar()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    DrillCard()
                    header
                    ForEach(GoBag.groups) { group in
                        GroupSection(group: group)
                    }
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
        }
        .background(Palette.paper)
        .sensoryFeedback(.selection, trigger: settings.packed)
        .confirmationDialog(L10n.tr("bag.reset.title"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(L10n.tr("bag.reset.confirm"), role: .destructive) { settings.packed = [] }
            Button(L10n.tr("common.cancel"), role: .cancel) {}
        }
    }

    // MARK: Header

    private var header: some View {
        let total = GoBag.essentials.count
        let done = packedCount == total
        return VStack(alignment: .leading, spacing: 12) {
            MetaLabel(text: L10n.tr("bag.title"))
            Text(verbatim: done ? L10n.tr("bag.progress.done") : L10n.tr("bag.progress", packedCount, total))
                .font(.title2.weight(.bold))
                .foregroundStyle(done ? Palette.ok : Palette.ink)
            ProgressBar(value: CGFloat(packedCount) / CGFloat(max(total, 1)), done: done)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Tip(symbol: "person.2", key: "bag.tip.each")
                Tip(symbol: "door.left.hand.open", key: "bag.tip.door")
            }
            .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 14) {
            Tip(symbol: "calendar", key: "bag.tip.check")
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    OfficialTag()
                    T("bag.source.tag")
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
                T("bag.source")
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
            }
            if !settings.packed.isEmpty {
                Button(L10n.tr("bag.reset"), role: .destructive) { confirmReset = true }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - Pieces

private struct GroupSection: View {
    let group: GoBagGroup
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        let done = group.items.filter { settings.packed.contains($0.id) }.count
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: group.symbol)
                    .foregroundStyle(Palette.red)
                    .accessibilityHidden(true)
                T(group.titleKey)
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(verbatim: "\(done)/\(group.items.count)")
                    .font(.footnote.monospacedDigit().weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
                    .accessibilityHidden(true)
            }
            if group.isPersonal {
                T("bag.group.personal.note")
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Rectangle().fill(Palette.line).frame(height: 1).padding(.leading, 52)
                    }
                    ItemRow(item: item)
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.line))
        }
    }
}

private struct ItemRow: View {
    let item: GoBagItem
    @EnvironmentObject private var settings: AppSettings

    private var isPacked: Bool { settings.packed.contains(item.id) }

    var body: some View {
        Button {
            if isPacked { settings.packed.remove(item.id) } else { settings.packed.insert(item.id) }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                CheckBox(isOn: isPacked)
                VStack(alignment: .leading, spacing: 4) {
                    T(item.titleKey)
                        .font(.body)
                        .foregroundStyle(isPacked ? Palette.inkSoft : Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if item.hasNote {
                        T(item.noteKey)
                            .font(.footnote)
                            .foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if item.official {
                    OfficialTag()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(L10n.tr(isPacked ? "bag.a11y.packed" : "bag.a11y.notPacked"))
        .accessibilityAddTraits(isPacked ? .isSelected : [])
    }
}

private struct CheckBox: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(isOn ? Palette.red : Palette.inkSoft, lineWidth: 2)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isOn ? Palette.red : Color.clear))
            if isOn {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(Palette.onRed)
            }
        }
        .frame(width: 24, height: 24)
        .padding(.top, 1)
        .animation(.easeOut(duration: 0.15), value: isOn)
        .accessibilityHidden(true)
    }
}

/// Small "МЧС" tag: this item is in the official recommendation.
private struct OfficialTag: View {
    var body: some View {
        Text(verbatim: L10n.tr("bag.officialTag"))
            .font(.caption2.monospaced().weight(.bold))
            .foregroundStyle(Palette.red)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Palette.red.opacity(0.6)))
            .accessibilityLabel(L10n.tr("bag.officialTag.a11y"))
    }
}

private struct Tip: View {
    let symbol: String
    let key: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
                .frame(width: 20)
                .accessibilityHidden(true)
            T(key)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ProgressBar: View {
    let value: CGFloat
    let done: Bool

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.line)
                Capsule()
                    .fill(done ? Palette.ok : Palette.red)
                    .frame(width: value > 0 ? max(8, g.size.width * value) : 0)
                    .animation(.easeOut(duration: 0.25), value: value)
            }
        }
        .frame(height: 8)
    }
}
