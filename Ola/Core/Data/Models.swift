import Foundation
import SwiftData

/// Les deux personnalités de l'app.
enum ChatMode: String, Codable, CaseIterable, Identifiable {
    case ola      // l'assistant personnel : discussions, faits, jeux, tâches, réflexions
    case rebond    // le coach de drague

    var id: String { rawValue }
    var title: String { self == .ola ? "Ola" : "Rebond" }
    var subtitle: String { self == .ola ? "Discuter de tout, réfléchir, jouer, s'organiser" : "Coach drague : analyse, conseils, messages" }
    var symbol: String { self == .ola ? "sparkles" : "heart.text.square" }
}

enum MessageRole: String, Codable { case user, assistant }

@Model
final class Conversation {
    var id: UUID = UUID()
    var title: String = "Nouvelle conversation"
    var modeRaw: String = ChatMode.ola.rawValue
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.conversation)
    var messages: [ChatMessage] = []

    init(mode: ChatMode) {
        self.modeRaw = mode.rawValue
    }

    var mode: ChatMode { ChatMode(rawValue: modeRaw) ?? .ola }
    var sortedMessages: [ChatMessage] { messages.sorted { $0.createdAt < $1.createdAt } }
}

@Model
final class ChatMessage {
    var id: UUID = UUID()
    var roleRaw: String = MessageRole.user.rawValue
    var text: String = ""
    /// Image réduite (JPEG). Stockée chiffrée avec le reste de la base.
    @Attribute(.externalStorage) var imageData: Data?
    /// Ce que l'IA a lu dans l'image : sert de mémoire pour la suite de la conversation.
    var transcription: String?
    /// Vrai si cette réponse a mis à jour la mémoire.
    var updatedMemory: Bool = false
    var createdAt: Date = Date()
    var conversation: Conversation?

    init(role: MessageRole, text: String, imageData: Data? = nil) {
        self.roleRaw = role.rawValue
        self.text = text
        self.imageData = imageData
    }

    var role: MessageRole { MessageRole(rawValue: roleRaw) ?? .user }
}

@Model
final class JournalEntry {
    var id: UUID = UUID()
    var text: String = ""
    var mood: String = "🙂"
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(text: String, mood: String = "🙂") {
        self.text = text
        self.mood = mood
    }
}

@Model
final class TaskItem {
    var id: UUID = UUID()
    var title: String = ""
    var dueDate: Date?
    var repeatsDaily: Bool = false
    var isDone: Bool = false
    var createdAt: Date = Date()

    init(title: String, dueDate: Date? = nil, repeatsDaily: Bool = false) {
        self.title = title
        self.dueDate = dueDate
        self.repeatsDaily = repeatsDaily
    }

    /// Identifiant de la notification locale liée à la tâche.
    var notificationID: String { "tache-\(id.uuidString)" }
}

@Model
final class ChallengeRecord {
    /// Jour au format AAAA-MM-JJ (heure locale). Un seul défi par jour.
    @Attribute(.unique) var dayKey: String = ""
    var challengeID: String = ""
    var text: String = ""
    var category: String = ""
    var rerolls: Int = 0
    var completedAt: Date?

    init(dayKey: String, challenge: Challenge) {
        self.dayKey = dayKey
        self.challengeID = challenge.id
        self.text = challenge.text
        self.category = challenge.category
    }
}

enum MemoryKind: String, Codable, CaseIterable {
    case rule      // règle apprise (« il préfère les réponses courtes »)
    case winner    // message qui a marché
    case avoid     // message jugé mauvais
}

@Model
final class MemoryItem {
    var id: UUID = UUID()
    var kindRaw: String = MemoryKind.rule.rawValue
    var modeRaw: String = ChatMode.ola.rawValue
    var text: String = ""
    var situation: String = ""
    var createdAt: Date = Date()

    init(kind: MemoryKind, mode: ChatMode, text: String, situation: String = "") {
        self.kindRaw = kind.rawValue
        self.modeRaw = mode.rawValue
        self.text = text
        self.situation = situation
    }

    var kind: MemoryKind { MemoryKind(rawValue: kindRaw) ?? .rule }
    var mode: ChatMode { ChatMode(rawValue: modeRaw) ?? .ola }
}

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Conversation.self, ChatMessage.self, JournalEntry.self,
        TaskItem.self, ChallengeRecord.self, MemoryItem.self, Briefing.self
    ]
}
