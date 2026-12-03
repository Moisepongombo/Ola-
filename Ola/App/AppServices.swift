import Foundation
import Observation

/// Bibliothèques chargées une fois au démarrage et partagées par tous les écrans.
@MainActor
@Observable
final class AppServices {
    let facts = FactLibrary.loadBundled()
    let tips = DailyTips.loadBundled()
    let challenges = ChallengeEngine.loadBundled()
    let examples = ExampleRetriever.loadBundled()
    @ObservationIgnored lazy var copyGuard = CopyGuard(examples: examples.examples)
    /// État du cerveau d'Ola (observé : l'interface se met à jour pendant le téléchargement).
    var modelStatus: ModelStatus { ModelManager.shared.status }

    /// Conversation à ouvrir (depuis le journal ou un jeu).
    var pendingChat: (mode: ChatMode, starter: String)?
    var selectedTab: AppTab = DemoMode.initialTab
    var showSettings = false
    /// Premier message envoyé automatiquement à l'ouverture d'une conversation.
    var pendingStarters: [UUID: String] = [:]

    func refreshStatus() { ModelManager.shared.refresh() }

    /// Reprogramme toutes les notifications (limite iOS de 64 en attente).
    func rescheduleAll() async {
        await Reminders.scheduleDailyChallenge()
        await Reminders.scheduleWorldNotifications(library: facts)
    }

    func openChat(_ mode: ChatMode, starter: String) {
        pendingChat = (mode, starter)
        selectedTab = .chat
    }
}

enum AppTab: Hashable { case today, chat, journal, games, tasks }
