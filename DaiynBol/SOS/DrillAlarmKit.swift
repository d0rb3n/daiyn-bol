import AlarmKit
import AppIntents
import SwiftUI

/// The practice alarm as a system alarm (iOS 26+), the same kind the Clock app uses:
/// it fills the lock screen and rings even on silent mode, in Focus and with the app closed.
/// Only an alert, no countdown, so no widget extension is needed.
@available(iOS 26.0, *)
enum DrillSystemAlarm {
    struct Metadata: AlarmMetadata {}

    /// Asks once; false when the user did not allow alarms (the drill then uses notifications).
    static func authorize() async -> Bool {
        let manager = AlarmManager.shared
        var state = manager.authorizationState
        if state == .notDetermined {
            state = (try? await manager.requestAuthorization()) ?? .denied
        }
        return state == .authorized
    }

    static func schedule(at date: Date) async -> UUID? {
        let manager = AlarmManager.shared

        let id = UUID()
        let alert = AlarmPresentation.Alert(
            title: text("drill.system.title"),
            stopButton: AlarmButton(text: text("drill.system.stop"), textColor: .white,
                                    systemImageName: "map.fill"),
            secondaryButton: AlarmButton(text: text("drill.system.open"), textColor: .white,
                                         systemImageName: "light.beacon.max.fill"),
            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes<Metadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: Metadata(),
            tintColor: Palette.red)
        let configuration = AlarmManager.AlarmConfiguration<Metadata>.alarm(
            schedule: .fixed(date),
            attributes: attributes,
            stopIntent: StopDrillIntent(alarmID: id.uuidString),
            secondaryIntent: OpenDrillIntent(alarmID: id.uuidString),
            sound: .named("drill_siren.caf"))
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
            return id
        } catch {
            return nil
        }
    }

    static func cancel(id: UUID) {
        try? AlarmManager.shared.stop(id: id)
        try? AlarmManager.shared.cancel(id: id)
    }

    static func isRinging(id: UUID) -> Bool {
        ((try? AlarmManager.shared.alarms) ?? []).contains { $0.id == id && $0.state == .alerting }
    }

    /// Text in the app's own language (chosen in Settings, not the phone's).
    private static func text(_ key: String) -> LocalizedStringResource {
        LocalizedStringResource(String.LocalizationValue(L10n.tr(key)))
    }
}

/// "Отключить": stop the ringing and open the app on the map with the nearest point.
@available(iOS 26.0, *)
struct StopDrillIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop the practice alarm"
    static let openAppWhenRun = true

    @Parameter(title: "Alarm ID") var alarmID: String

    init(alarmID: String) { self.alarmID = alarmID }
    init() { alarmID = "" }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try? AlarmManager.shared.stop(id: id) }
        await MainActor.run { Drill.shared.stoppedBySystemAlarm() }
        return .result()
    }
}

/// "Открыть": open the app with the full alarm (flashing screen, flashlight, siren).
@available(iOS 26.0, *)
struct OpenDrillIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Open the practice alarm"
    static let openAppWhenRun = true

    @Parameter(title: "Alarm ID") var alarmID: String

    init(alarmID: String) { self.alarmID = alarmID }
    init() { alarmID = "" }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try? AlarmManager.shared.stop(id: id) }
        await MainActor.run { Drill.shared.openedFromAlert() }
        return .result()
    }
}
