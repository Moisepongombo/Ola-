import Foundation
import SwiftData

/// Mode démo pour les captures d'écran automatiques.
/// Il n'existe QUE dans les compilations de test (DEBUG) : la version installée sur l'iPhone
/// (Release) ne contient pas ce code, donc impossible de contourner Face ID avec.
enum DemoMode {
    #if DEBUG
    static let isOn = ProcessInfo.processInfo.arguments.contains("-demo")
    #else
    static let isOn = false
    #endif

    static func argument(after flag: String) -> String? {
        guard isOn else { return nil }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static func has(_ flag: String) -> Bool {
        isOn && ProcessInfo.processInfo.arguments.contains(flag)
    }

    static var initialTab: AppTab {
        switch argument(after: "-tab") {
        case "chat": return .chat
        case "journal": return .journal
        case "games": return .games
        case "tasks": return .tasks
        default: return .today
        }
    }

    #if DEBUG
    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        guard isOn else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Conversation>())) ?? 0
        guard existing == 0 else { return }

        AppSettings.firstName = "Moise"

        let coach = Conversation(mode: .rebond)
        coach.title = "Elle sort jamais de chez elle 😂"
        context.insert(coach)
        let u1 = ChatMessage(role: .user, text: "Elle m'a répondu « je sors jamais de chez moi » 😂 je réponds quoi ?")
        u1.conversation = coach
        u1.createdAt = Date().addingTimeInterval(-120)
        context.insert(u1)
        let a1 = ChatMessage(role: .assistant, text: """
        Elle te tend une perche, **c'est bon signe** : elle plaisante sur elle-même et elle attend ta réaction.

        - Son intérêt : **7/10**, elle rit et elle relance.
        - La meilleure accroche : ses propres mots, « je sors jamais ».

        <msg style="Taquine" meca="Boomerang">tu sors jamais ? parfait, comme ça je sais où te trouver</msg>
        <msg style="Directe" meca="Objection retournée">alors je vais devoir te faire sortir. café samedi ?</msg>

        Laquelle te ressemble le plus ?
        """)
        a1.conversation = coach
        a1.createdAt = Date().addingTimeInterval(-60)
        a1.updatedMemory = true
        context.insert(a1)

        let friend = Conversation(mode: .ola)
        friend.title = "Un fait fou sur l'Afrique"
        friend.updatedAt = Date().addingTimeInterval(-3_600)
        context.insert(friend)
        let u2 = ChatMessage(role: .user, text: "Raconte-moi un fait fou sur l'Afrique")
        u2.conversation = friend
        context.insert(u2)
        let a2 = ChatMessage(role: .assistant, text: "En 1324, **Mansa Moussa**, empereur du Mali, a fait le pèlerinage à La Mecque avec tellement d'or qu'il en aurait fait baisser le cours au Caire pendant des années. Tu veux que je t'en raconte un autre ?")
        a2.conversation = friend
        context.insert(a2)

        context.insert(JournalEntry(text: "Aujourd'hui j'ai enfin fini mon labo de génie logiciel. Fier de moi.", mood: "😄"))
        context.insert(JournalEntry(text: "Je veux être plus patient avec moi-même cette semaine.", mood: "🙏"))

        let cal = Calendar.current
        context.insert(TaskItem(title: "Appeler maman", dueDate: cal.date(bySettingHour: 18, minute: 0, second: 0, of: Date())))
        context.insert(TaskItem(title: "Répétition clavier à l'église", dueDate: cal.date(bySettingHour: 19, minute: 30, second: 0, of: Date())))
        context.insert(TaskItem(title: "Boire 6 verres d'eau", dueDate: cal.date(bySettingHour: 9, minute: 0, second: 0, of: Date()), repeatsDaily: true))

        context.insert(MemoryItem(kind: .rule, mode: .rebond, text: "Il préfère les messages de moins de 12 mots"))
        try? context.save()
    }
    #endif
}
