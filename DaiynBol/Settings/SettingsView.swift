import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(AppLanguage.allCases) { lang in
                        Button {
                            settings.language = lang
                        } label: {
                            HStack {
                                Text(verbatim: lang.nativeName).foregroundStyle(Palette.ink)
                                Spacer()
                                if settings.language == lang {
                                    Image(systemName: "checkmark").foregroundStyle(Palette.red)
                                }
                            }
                        }
                        .accessibilityAddTraits(settings.language == lang ? .isSelected : [])
                    }
                } header: {
                    T("settings.language")
                }

                Section {
                    ForEach(TextSizeOption.allCases) { option in
                        Button {
                            settings.textSize = option
                        } label: {
                            HStack {
                                T(option.titleKey).foregroundStyle(Palette.ink)
                                Spacer()
                                if settings.textSize == option {
                                    Image(systemName: "checkmark").foregroundStyle(Palette.red)
                                }
                            }
                        }
                        .accessibilityAddTraits(settings.textSize == option ? .isSelected : [])
                    }
                } header: {
                    T("settings.textSize")
                }

                Section {
                    Toggle(isOn: $settings.boldText) {
                        Label(L10n.tr("display.bold"), systemImage: "bold")
                    }
                    Toggle(isOn: $settings.highContrast) {
                        Label(L10n.tr("display.contrast"), systemImage: "circle.lefthalf.filled")
                    }
                    Toggle(isOn: $settings.monoIcons) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                T("display.mono")
                                T("display.mono.note")
                                    .font(.footnote)
                                    .foregroundStyle(Palette.inkSoft)
                            }
                        } icon: {
                            Image(systemName: "book.circle")
                        }
                    }
                } header: {
                    T("settings.display")
                } footer: {
                    T("display.footer")
                }

                Section {
                    HStack {
                        Label(L10n.tr("settings.location"), systemImage: "location")
                        Spacer()
                        T(location.isAllowed ? "location.allowedShort" : "location.deniedShort")
                            .foregroundStyle(Palette.inkSoft)
                    }
                    .accessibilityElement(children: .combine)
                    Button(L10n.tr("settings.location.change")) {
                        LocationService.openSystemSettings()
                    }
                    NavigationLink(L10n.tr("settings.dataMap")) { DataMapView() }
                } header: {
                    T("settings.privacy")
                } footer: {
                    T("settings.location.footer")
                }

                Section {
                    NavigationLink(L10n.tr("settings.about")) { AboutDataView() }
                } footer: {
                    T("common.disclaimer")
                }

                Section {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label(L10n.tr("settings.delete"), systemImage: "trash")
                    }
                } footer: {
                    T("settings.delete.footer")
                }
            }
            .navigationTitle(L10n.tr("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
            .confirmationDialog(L10n.tr("settings.delete.confirmTitle"),
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L10n.tr("settings.delete.confirm"), role: .destructive) {
                    dismiss()
                    settings.deleteAllData()
                }
                Button(L10n.tr("common.cancel"), role: .cancel) {}
            } message: {
                T("settings.delete.message")
            }
        }
    }
}

/// Data map (course component 11): what the app keeps, why, where, how long.
struct DataMapView: View {
    private let rows: [(icon: String, what: String, detail: String)] = [
        ("globe", "datamap.language", "datamap.language.detail"),
        ("location", "datamap.location", "datamap.location.detail"),
        ("checklist", "datamap.checklist", "datamap.checklist.detail"),
        ("mappin.and.ellipse", "datamap.points", "datamap.points.detail"),
        ("map", "datamap.applemaps", "datamap.applemaps.detail"),
    ]

    var body: some View {
        List {
            Section {
                ForEach(rows, id: \.what) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(L10n.tr(row.what), systemImage: row.icon)
                            .font(.headline)
                        T(row.detail)
                            .font(.subheadline)
                            .foregroundStyle(Palette.inkSoft)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            } footer: {
                T("datamap.footer")
            }
        }
        .navigationTitle(L10n.tr("settings.dataMap"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
