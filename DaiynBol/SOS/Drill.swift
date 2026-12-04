import AVFoundation
import SwiftUI
import UIKit
import UserNotifications

/// Practice alarm ("учебная тревога"). The user starts it, may close the app or lock
/// the phone, and after the delay the phone rings. When they switch it off, the app
/// opens the map at the nearest point.
///
/// How it reaches a locked phone:
/// - iOS 26 and later: a system alarm (AlarmKit), like the Clock app. It fills the lock
///   screen and rings even on silent mode and in Focus, also when the app is closed.
///   "Открыть" opens our full alarm (flashing screen, flashlight), "Отключить" opens
///   the map. See DrillAlarmKit.swift.
/// - Older iOS: local notifications with a siren sound; tapping one opens the full alarm.
/// An app in the background cannot flash the torch or the screen itself, on any iOS.
/// Everything stays on this phone; nothing is sent anywhere.
@MainActor
final class Drill: NSObject, ObservableObject {
    /// Created at launch, before iOS hands over a tapped notification or alarm button.
    static let shared = Drill()

    enum Phase: Equatable {
        case idle
        case waiting(until: Date)
        case alarm(since: Date)
    }

    @Published private(set) var phase: Phase = .idle
    /// Set when the alarm is switched off; the map shows the nearest point and clears it.
    @Published var wantsNearest = false
    /// No permission for alarms or notifications: the drill works only while the app is open.
    @Published private(set) var permissionDenied = false

    static let delays = [10, 30, 60]
    /// A notification sound plays at most 30 s, so a few follow each other.
    private static let repeats = 4
    private static let repeatEvery: TimeInterval = 30
    private static let ids = (0..<repeats).map { "drill.\($0)" }

    /// The system alarm rings by itself (iOS 26+). Otherwise notifications are used.
    static var usesSystemAlarm: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    let signal = DrillSignal()
    /// Fires the alarm on time while the app stays open.
    private var timer: Task<Void, Never>?
    /// The scheduled system alarm, if any.
    private var systemAlarmID: UUID?

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    var isAlarm: Bool {
        if case .alarm = phase { return true }
        return false
    }

    // MARK: Control

    func start(after seconds: Int) async {
        cancel()
        // Ask for permission first, so the time spent on the system prompt does not eat the delay.
        var scheduled = false
        var fireAt = Date.now.addingTimeInterval(Double(seconds))
        if #available(iOS 26.0, *), await DrillSystemAlarm.authorize() {
            fireAt = Date.now.addingTimeInterval(Double(seconds))
            systemAlarmID = await DrillSystemAlarm.schedule(at: fireAt)
            scheduled = systemAlarmID != nil
        }
        if !scheduled {
            scheduled = await scheduleNotifications(after: seconds)
            fireAt = Date.now.addingTimeInterval(Double(seconds))
        }
        permissionDenied = !scheduled
        phase = .waiting(until: fireAt)
        startTimer(until: fireAt)
    }

    /// Cancel a drill that has not gone off yet.
    func cancel() {
        timer?.cancel()
        timer = nil
        clearNotifications()
        clearSystemAlarm()
        if case .waiting = phase { phase = .idle }
    }

    /// The user switched the alarm off in the app: stop it and show the nearest point.
    func stop() {
        signal.stop()
        clearSystemAlarm()
        phase = .idle
        wantsNearest = true
    }

    /// "Отключить" on the system alarm screen: the app opens on the map.
    func stoppedBySystemAlarm() {
        signal.stop()
        timer?.cancel()
        timer = nil
        systemAlarmID = nil
        phase = .idle
        wantsNearest = true
    }

    /// "Открыть" on the system alarm screen, or a tapped notification: the full alarm.
    func openedFromAlert() {
        beginAlarm()
    }

    /// While the app is in the background the system alarm or the notifications take over.
    func appWentToBackground() {
        timer?.cancel()
        timer = nil
    }

    func appBecameActive() {
        guard case .waiting(let until) = phase else { return }
        guard until <= .now else {
            startTimer(until: until)
            return
        }
        if #available(iOS 26.0, *), let id = systemAlarmID {
            // Give a tapped alarm button a moment to report what the user chose.
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                guard case .waiting = self.phase else { return }
                if DrillSystemAlarm.isRinging(id: id) {
                    self.beginAlarm()     // opened the app from the home screen while it rings
                } else {
                    self.phase = .idle    // switched off on the lock screen
                    self.systemAlarmID = nil
                }
            }
        } else {
            beginAlarm()
        }
    }

    private func startTimer(until fireAt: Date) {
        timer?.cancel()
        timer = Task { [weak self] in
            let wait = max(0, fireAt.timeIntervalSinceNow)
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            if UIApplication.shared.applicationState == .active { self?.beginAlarm() }
        }
    }

    func beginAlarm() {
        guard !isAlarm else { return }
        timer?.cancel()
        timer = nil
        clearNotifications()
        clearSystemAlarm()   // our own screen and siren take over
        phase = .alarm(since: .now)
        signal.start()
    }

    // MARK: System alarm and notifications

    private func clearSystemAlarm() {
        guard let id = systemAlarmID else { return }
        systemAlarmID = nil
        if #available(iOS 26.0, *) { DrillSystemAlarm.cancel(id: id) }
    }

    private func scheduleNotifications(after seconds: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        for (i, id) in Self.ids.enumerated() {
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: Double(seconds) + Double(i) * Self.repeatEvery, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: Self.content(), trigger: trigger))
        }
        return true
    }

    private func clearNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.ids)
        center.removeDeliveredNotifications(withIdentifiers: Self.ids)
    }

    private static func content() -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = L10n.tr("drill.notif.title")
        c.body = L10n.tr("drill.notif.body")
        c.sound = UNNotificationSound(named: UNNotificationSoundName("drill_siren.caf"))
        c.interruptionLevel = .timeSensitive
        return c
    }
}

extension Drill: UNUserNotificationCenterDelegate {
    // Completion-handler versions on purpose: iOS calls these off the main thread and
    // requires the handler to be called on the main thread ("Call must be made on main
    // thread" crash with the async versions on a real iPhone).

    /// The drill fires while the app is open: show the alarm instead of a banner.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler:
                                            @escaping (UNNotificationPresentationOptions) -> Void) {
        let isDrill = notification.request.identifier.hasPrefix("drill.")
        DispatchQueue.main.async {
            if isDrill { MainActor.assumeIsolated { Drill.shared.openedFromAlert() } }
            completionHandler(isDrill ? [] : [.banner, .sound])
        }
    }

    /// The user tapped the notification (also after iOS closed the app).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let isDrill = response.notification.request.identifier.hasPrefix("drill.")
        DispatchQueue.main.async {
            if isDrill { MainActor.assumeIsolated { Drill.shared.openedFromAlert() } }
            completionHandler()
        }
    }
}

// MARK: - Siren, light, vibration

/// The alarm itself, while the app is open: screen and flashlight blink once a second
/// (well under 3 flashes a second, WCAG 2.3.1), the phone vibrates, the siren plays
/// even on silent mode.
@MainActor
final class DrillSignal: ObservableObject {
    @Published private(set) var isLit = false
    private var task: Task<Void, Never>?
    private var player: AVAudioPlayer?

    func start() {
        guard task == nil else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default) // plays on silent mode
        try? session.setActive(true)
        if let url = Bundle.main.url(forResource: "drill_siren", withExtension: "caf") {
            player = try? AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = -1
            player?.volume = 1
            player?.play()
        }
        task = Task { [weak self] in
            var on = true
            while let self, !Task.isCancelled {
                self.isLit = on
                Torch.set(on)
                if on { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
                on.toggle()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        isLit = false
        Torch.set(false)
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
