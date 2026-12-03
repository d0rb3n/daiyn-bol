import SwiftUI

/// Transparency screen: where every piece of data comes from, how fresh it is,
/// how coordinates were made, and under which licences everything is shared.
struct AboutDataView: View {
    var body: some View {
        List {
            Section {
                InfoBlock(titleKey: "about.points.title", bodyKey: "about.points.body")
                InfoBlock(titleKey: "about.coords.title", bodyKey: "about.coords.body")
                Link(destination: URL(string: "https://open-almaty.kz/zhiznennye-situatsii/zhitelyam/prochee/prochee/adresa-punktov-priema-postradavshego-naseleniya-ostavshegosya-bez-krova")!) {
                    Label(L10n.tr("about.points.link"), systemImage: "arrow.up.right.square")
                }
            } header: {
                T("about.section.data")
            }

            Section {
                InfoBlock(titleKey: "about.map.title", bodyKey: "about.map.body")
                Link(destination: URL(string: "https://www.openstreetmap.org/copyright")!) {
                    Label {
                        Text(verbatim: "© OpenStreetMap contributors")
                    } icon: {
                        Image(systemName: "arrow.up.right.square")
                    }
                }
            } header: {
                T("about.section.map")
            }

            Section {
                InfoBlock(titleKey: "about.noai.title", bodyKey: "about.noai.body")
            }

            Section {
                LicenseRow(what: "about.license.code", license: "Apache-2.0")
                LicenseRow(what: "about.license.content", license: "CC BY 4.0")
                LicenseRow(what: "about.license.data", license: "ODbL 1.0")
            } header: {
                T("about.section.licenses")
            } footer: {
                T("about.license.footer")
            }

            Section {
                DisclaimerNote()
                    .listRowInsets(EdgeInsets())
            }
        }
        .navigationTitle(L10n.tr("settings.about"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct InfoBlock: View {
    let titleKey: String
    let bodyKey: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            T(titleKey).font(.headline)
            T(bodyKey).font(.subheadline).foregroundStyle(Palette.inkSoft)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct LicenseRow: View {
    let what: String
    let license: String

    var body: some View {
        HStack {
            T(what)
            Spacer()
            Text(verbatim: license)
                .font(.body.monospaced())
                .foregroundStyle(Palette.inkSoft)
        }
        .accessibilityElement(children: .combine)
    }
}
