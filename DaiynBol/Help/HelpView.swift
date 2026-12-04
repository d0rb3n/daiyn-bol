import SwiftUI

/// "Помощь" tab: what to do now, emergency numbers, first aid, myths.
/// Everything here works without internet.
struct HelpView: View {
    var body: some View {
        VStack(spacing: 0) {
            DataStatusBar()
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    nowSection
                    numbersSection
                    firstAidSection
                    mythsSection
                    T("help.disclaimer")
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
        }
        .background(Palette.paper)
        .navigationDestination(for: Guide.self) { GuideView(guide: $0) }
    }

    // MARK: Earthquake

    private var nowSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            MetaLabel(text: L10n.tr("help.section.quake"))
            NavigationLink(value: HelpContent.shaking) {
                BigGuideCard(guide: HelpContent.shaking, filled: true)
            }
            NavigationLink(value: HelpContent.after) {
                BigGuideCard(guide: HelpContent.after, filled: false)
            }
            NavigationLink(value: HelpContent.trapped) {
                BigGuideCard(guide: HelpContent.trapped, filled: false)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Numbers

    private var numbersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            MetaLabel(text: L10n.tr("help.section.numbers"))
            Card {
                ForEach(Array(HelpContent.numbers.enumerated()), id: \.element.id) { i, n in
                    if i > 0 { Divider().overlay(Palette.line).padding(.leading, 76) }
                    NumberRow(number: n)
                }
            }
            T("help.numbers.footer")
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: First aid

    private var firstAidSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            MetaLabel(text: L10n.tr("help.section.firstAid"))
            Card {
                ForEach(Array(HelpContent.firstAid.enumerated()), id: \.element.id) { i, g in
                    if i > 0 { Divider().overlay(Palette.line).padding(.leading, 56) }
                    NavigationLink(value: g) {
                        ListRow(symbol: g.symbol, titleKey: g.titleKey)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Myths

    private var mythsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            MetaLabel(text: L10n.tr("help.section.myths"))
            Card {
                NavigationLink {
                    MythsView()
                } label: {
                    ListRow(symbol: "questionmark.bubble", titleKey: "myths.title")
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Pieces

private struct BigGuideCard: View {
    let guide: Guide
    let filled: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: guide.symbol)
                .font(.title2.weight(.semibold))
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                T(guide.titleKey)
                    .font(.title3.weight(.bold))
                T(guide.introKey)
                    .font(.subheadline)
                    .opacity(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(filled ? Palette.onRed : Palette.ink)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .background(filled ? Palette.red : Palette.surface,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(filled ? Color.clear : Palette.line))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// White rounded block that groups rows.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.line))
    }
}

private struct ListRow: View {
    let symbol: String
    let titleKey: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.red)
                .frame(width: 26)
                .accessibilityHidden(true)
            T(titleKey)
                .font(.body)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Palette.inkSoft)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Emergency number: the whole row calls it.
struct NumberRow: View {
    let number: HelpContent.Number

    var body: some View {
        Button {
            Phone.call(number.number)
        } label: {
            HStack(spacing: 14) {
                Text(verbatim: number.number)
                    .font(.title2.monospacedDigit().weight(.bold))
                    .foregroundStyle(Palette.red)
                    .frame(minWidth: 48, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    T(number.titleKey)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    T(number.noteKey)
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "phone.fill")
                    .foregroundStyle(Palette.red)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.tr("help.call.a11y", number.number, L10n.tr(number.titleKey)))
        .accessibilityAddTraits(.isButton)
    }
}

enum Phone {
    /// Opens the iPhone dialer; iOS itself asks before calling. Nothing is sent anywhere else.
    static func call(_ number: String) {
        guard let url = URL(string: "tel://\(number)") else { return }
        UIApplication.shared.open(url)
    }
}
