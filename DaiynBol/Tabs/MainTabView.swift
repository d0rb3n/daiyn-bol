import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            TabScreen(titleKey: "tab.map") {
                ComingSoonView(icon: "map", titleKey: "map.soon.title", bodyKey: "map.soon.body")
            }
            .tabItem { Label(L10n.tr("tab.map"), systemImage: "map") }

            TabScreen(titleKey: "tab.prepare") {
                ComingSoonView(icon: "checklist", titleKey: "prepare.soon.title", bodyKey: "prepare.soon.body")
            }
            .tabItem { Label(L10n.tr("tab.prepare"), systemImage: "checklist") }

            TabScreen(titleKey: "tab.help") {
                ComingSoonView(icon: "cross.case", titleKey: "help.soon.title", bodyKey: "help.soon.body")
            }
            .tabItem { Label(L10n.tr("tab.help"), systemImage: "cross.case") }

            TabScreen(titleKey: "tab.sos") {
                ComingSoonView(icon: "sos", titleKey: "sos.soon.title", bodyKey: "sos.soon.body")
            }
            .tabItem { Label(L10n.tr("tab.sos"), systemImage: "sos") }
        }
    }
}

/// Navigation wrapper shared by all tabs: title + settings button.
struct TabScreen<Content: View>: View {
    let titleKey: String
    @ViewBuilder let content: Content
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(L10n.tr(titleKey))
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(Palette.surface, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel(L10n.tr("settings.title"))
                    }
                }
                .sheet(isPresented: $showSettings) {
                    SettingsView()
                }
        }
    }
}
