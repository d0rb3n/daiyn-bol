import SwiftUI

/// First launch: 1) language  2) what we do NOT collect  3) location, optional.
/// No step is a trap: every choice can be changed later in Settings.
struct OnboardingView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @AppStorage("onboarding.step") private var step = 0

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                Group {
                    switch step {
                    case 0: languageStep
                    case 1: privacyStep
                    default: locationStep
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .animation(.easeOut(duration: 0.2), value: step)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if step > 0 {
                    Button {
                        step -= 1
                    } label: {
                        Label(L10n.tr("common.back"), systemImage: "chevron.left")
                            .font(.body.weight(.medium))
                    }
                    .frame(minHeight: 44)
                }
                Spacer()
                MetaLabel(text: L10n.tr("onb.step", step + 1, 3))
            }
            .frame(minHeight: 44)

            // Full header only on the first screen; later steps keep it compact
            // so the action button stays visible without scrolling.
            SeismogramLine()
                .frame(height: step == 0 ? 36 : 20)

            if step == 0 {
                Text(verbatim: "Дайын бол")
                    .font(.largeTitle.weight(.heavy))
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                T("onb.tagline")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    // MARK: Step 1 — language

    private var languageStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Shown in all three languages at once, because the user hasn't chosen yet.
            Text(verbatim: "Тілді таңдаңыз · Выберите язык · Choose language")
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .padding(.bottom, 4)

            ForEach(AppLanguage.allCases) { lang in
                Button {
                    settings.language = lang
                    step = 1
                } label: {
                    HStack {
                        Text(verbatim: lang.nativeName)
                        Spacer()
                        if settings.language == lang {
                            Image(systemName: "checkmark")
                                .accessibilityHidden(true)
                        }
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .environment(\.locale, lang.locale)
                .accessibilityAddTraits(settings.language == lang ? .isSelected : [])
            }
        }
    }

    // MARK: Step 2 — privacy

    private var privacyStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            T("onb.privacy.title")
                .font(.title2.weight(.bold))
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                PromiseRow(isNo: true, key: "onb.privacy.noData")
                PromiseRow(isNo: true, key: "onb.privacy.noAccount")
                PromiseRow(isNo: true, key: "onb.privacy.noSend")
                PromiseRow(isNo: false, key: "onb.privacy.onPhone")
                PromiseRow(isNo: false, key: "onb.privacy.offline", last: true)
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            DisclaimerNote()

            Button(L10n.tr("onb.privacy.agree")) { step = 2 }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
        }
    }

    // MARK: Step 3 — location (optional)

    private var locationStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            T("onb.location.title")
                .font(.title2.weight(.bold))
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            T("onb.location.why")
                .foregroundStyle(Palette.ink)
            T("onb.location.optional")
                .foregroundStyle(Palette.inkSoft)

            if location.isUndecided {
                Button(L10n.tr("onb.location.allow")) {
                    location.requestPermission()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
                Button(L10n.tr("onb.location.later")) { finish() }
                    .buttonStyle(SecondaryButtonStyle())
            } else {
                Label(L10n.tr(location.isAllowed ? "location.allowed" : "location.denied"),
                      systemImage: location.isAllowed ? "location.fill" : "location.slash")
                    .foregroundStyle(Palette.inkSoft)
                    .padding(.top, 8)
                Button(L10n.tr("onb.finish")) { finish() }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private func finish() {
        step = 0
        settings.onboardingDone = true
    }
}

private struct PromiseRow: View {
    let isNo: Bool
    let key: String
    var last = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: isNo ? "xmark" : "checkmark")
                .font(.body.weight(.bold))
                .foregroundStyle(isNo ? Palette.red : Palette.ok)
                .frame(width: 20)
                .accessibilityHidden(true)
            T(key)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(Palette.line).frame(height: 1).padding(.leading, 48) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Not an official app — in danger call 112". Shown in onboarding and in About.
struct DisclaimerNote: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(Palette.onSignal)
                .accessibilityHidden(true)
            T("common.disclaimer")
                .font(.subheadline)
                .foregroundStyle(Palette.onSignal)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Palette.signal.opacity(0.9), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
