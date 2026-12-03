import Foundation

/// Réglages simples (aucune donnée sensible ici : seulement des préférences).
enum AppSettings {
    private static let d = UserDefaults.standard

    static var lockEnabled: Bool {
        get { d.object(forKey: "lockEnabled") as? Bool ?? true }
        set { d.set(newValue, forKey: "lockEnabled") }
    }

    /// Par défaut, les notifications n'affichent pas le contenu sur l'écran verrouillé.
    static var showNotificationDetails: Bool {
        get { d.bool(forKey: "showNotificationDetails") }
        set { d.set(newValue, forKey: "showNotificationDetails") }
    }

    static var firstName: String {
        get { d.string(forKey: "firstName") ?? "" }
        set { d.set(String(newValue.prefix(40)), forKey: "firstName") }
    }

    /// Heure du rappel « défi du jour » (minutes depuis minuit). Par défaut 9 h 00.
    static var challengeReminderMinutes: Int {
        get { d.object(forKey: "challengeReminderMinutes") as? Int ?? 9 * 60 }
        set { d.set(max(0, min(newValue, 24 * 60 - 1)), forKey: "challengeReminderMinutes") }
    }

    static var challengeReminderOn: Bool {
        get { d.bool(forKey: "challengeReminderOn") }
        set { d.set(newValue, forKey: "challengeReminderOn") }
    }

    static var challengePoints: Int {
        get { d.integer(forKey: "challengePoints") }
        set { d.set(newValue, forKey: "challengePoints") }
    }
}

enum DayKey {
    /// Clé du jour au format AAAA-MM-JJ dans le fuseau local de l'iPhone.
    static func of(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
