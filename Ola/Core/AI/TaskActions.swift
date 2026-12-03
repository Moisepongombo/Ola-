import Foundation
import SwiftData

/// Actions qu'Ola peut déclencher avec des balises dans sa réponse :
/// <tache quand="AAAA-MM-JJ HH:mm" chaqueJour="non">Appeler maman</tache>
/// <reflexion>texte à garder dans le journal</reflexion>
/// Elles ne touchent que les données locales et sont ignorées quand une image est jointe
/// (un texte caché dans une capture ne peut pas créer de tâches).
@MainActor
enum TaskActions {
    static func apply(_ parsed: ParsedReply, context: ModelContext) -> [String] {
        var done: [String] = []
        for t in parsed.tasks.prefix(3) {
            let title = TextTools.truncate(t.title.trimmingCharacters(in: .whitespacesAndNewlines), to: 120)
            guard !title.isEmpty else { continue }
            let date = parseDate(t.when)
            let item = TaskItem(title: title, dueDate: date, repeatsDaily: t.daily)
            context.insert(item)
            Task { await Reminders.schedule(item) }
            done.append("Tâche ajoutée : \(title)")
        }
        for r in parsed.reflections.prefix(2) {
            let clean = TextTools.truncate(r.trimmingCharacters(in: .whitespacesAndNewlines), to: 4_000)
            guard !clean.isEmpty else { continue }
            context.insert(JournalEntry(text: clean, mood: "💭"))
            done.append("Réflexion gardée dans le journal")
        }
        if !done.isEmpty { try? context.save() }
        return done
    }

    /// Accepte « AAAA-MM-JJ HH:mm » ou « HH:mm » (aujourd'hui, ou demain si l'heure est passée).
    static func parseDate(_ raw: String, now: Date = Date()) -> Date? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd HH:mm"
        if let d = f.date(from: s) { return d }
        f.dateFormat = "HH:mm"
        if let t = f.date(from: s) {
            let cal = Calendar.current
            let hm = cal.dateComponents([.hour, .minute], from: t)
            guard var d = cal.date(bySettingHour: hm.hour ?? 9, minute: hm.minute ?? 0, second: 0, of: now) else { return nil }
            if d <= now { d = cal.date(byAdding: .day, value: 1, to: d) ?? d }
            return d
        }
        return nil
    }
}
