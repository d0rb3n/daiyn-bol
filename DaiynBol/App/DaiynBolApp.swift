import SwiftUI

@main
struct DaiynBolApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var connectivity = Connectivity()
    @StateObject private var location = LocationService()

    init() {
        // Become the notification delegate before iOS delivers a tapped drill alarm.
        _ = Drill.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(connectivity)
                .environmentObject(location)
        }
    }
}

/// Shows onboarding on first launch, then the main tabs.
struct RootView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Group {
            if settings.onboardingDone {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        // Rebuild every view when the language changes, so all strings update at once.
        .id(settings.language)
        .environment(\.locale, settings.language.locale)
        .tint(Palette.red)
        // In-app text size, bold text and contrast (Settings → Display).
        .onAppear { settings.applyDisplay() }
    }
}
