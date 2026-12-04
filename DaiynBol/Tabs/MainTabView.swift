import SwiftUI

struct MainTabView: View {
    @ObservedObject private var drill = Drill.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            TabScreen(titleKey: "tab.map") {
                MapScreen()
            }
            .tabItem { Label(L10n.tr("tab.map"), systemImage: "map") }
            .tag(0)

            TabScreen(titleKey: "tab.prepare") {
                PrepareView()
            }
            .tabItem { Label(L10n.tr("tab.prepare"), systemImage: "checklist") }
            .tag(1)

            TabScreen(titleKey: "tab.help") {
                HelpView()
            }
            .tabItem { Label(L10n.tr("tab.help"), systemImage: "cross.case") }
            .tag(2)

            TabScreen(titleKey: "tab.sos") {
                SOSView()
            }
            .tabItem { Label(L10n.tr("tab.sos"), systemImage: "sos") }
            .tag(3)
        }
        // Practice alarm: full screen while it sounds, then the map with the nearest point.
        .fullScreenCover(isPresented: .constant(drill.isAlarm)) {
            DrillAlarmView()
        }
        .onChange(of: drill.wantsNearest) { _, wants in
            if wants { tab = 0 }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { drill.appBecameActive() }
            if phase == .background { drill.appWentToBackground() }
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
