import Foundation
import UserNotifications

/// Notifications 100 % locales (programmées dans l'iPhone, aucun serveur).
/// iOS garde au maximum 64 notifications en attente : on reprogramme à chaque ouverture.
enum Reminders {
    static let center = UNUserNotificationCenter.current()
    static let challengeID = "defi-du-jour"
    static let worldHours = [8, 12, 21]

    @discardableResult
    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    // MARK: Tâches

    static func schedule(_ task: TaskItem) async {
        center.removePendingNotificationRequests(withIdentifiers: [task.notificationID])
        guard let due = task.dueDate, !task.isDone else { return }
        guard await requestPermission() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Petit rappel d'Ola"
        // Par défaut, le contenu n'apparaît pas sur l'écran verrouillé.
        content.body = AppSettings.showNotificationDetails ? task.title : "Tu as une tâche prévue maintenant."
        content.sound = .default

        let cal = Calendar.current
        let trigger: UNCalendarNotificationTrigger
        if task.repeatsDaily {
            trigger = UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.hour, .minute], from: due), repeats: true)
        } else {
            guard due > Date() else { return }
            trigger = UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: due), repeats: false)
        }
        try? await center.add(UNNotificationRequest(identifier: task.notificationID, content: content, trigger: trigger))
    }

    static func cancel(_ task: TaskItem) {
        center.removePendingNotificationRequests(withIdentifiers: [task.notificationID])
    }

    // MARK: Défi du jour

    static func scheduleDailyChallenge() async {
        center.removePendingNotificationRequests(withIdentifiers: [challengeID])
        guard AppSettings.challengeReminderOn, await requestPermission() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Ton défi du jour est prêt 😄"
        content.body = "Ouvre Ola pour le découvrir. Pas de pression, juste du fun."
        content.sound = .default
        var dc = DateComponents()
        dc.hour = AppSettings.challengeReminderMinutes / 60
        dc.minute = AppSettings.challengeReminderMinutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: challengeID, content: content, trigger: trigger))
    }

    // MARK: Le monde : un fait à 8 h, 12 h et 21 h + rappel du briefing

    /// Programme les 7 prochains jours (21 notifications) avec des faits différents.
    static func scheduleWorldNotifications(library: FactLibrary, now: Date = Date()) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("monde-") }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard WorldSettings.notificationsOn, await requestPermission() else { return }

        let cal = Calendar.current
        for dayOffset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            for (slot, hour) in worldHours.enumerated() {
                guard let fire = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day), fire > now else { continue }
                let fact = library.fact(for: day, slot: slot)
                let content = UNMutableNotificationContent()
                let label = hour == 8 ? "Briefing du matin" : hour == 12 ? "Briefing de midi" : "Briefing du soir"
                content.title = WorldSettings.newsOn ? "\(label) · Le savais-tu ?" : "Le savais-tu ? · \(fact.category)"
                content.body = fact.text + (WorldSettings.newsOn ? "\nTon résumé du monde t'attend dans Ola." : "")
                content.sound = .default
                content.userInfo = ["route": "monde"]
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire), repeats: false)
                let id = "monde-\(DayKey.of(day))-\(hour)"
                try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }

    static func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}
