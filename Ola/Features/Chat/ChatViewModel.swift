import Foundation
import Observation
import SwiftData
import UIKit

/// Cerveau d'une conversation : construit le contexte, appelle l'IA locale, applique la mémoire.
@MainActor
@Observable
final class ChatViewModel {
    let conversation: Conversation
    private let context: ModelContext
    private let services: AppServices

    var streaming: String?          // réponse en cours d'écriture
    var statusLine: String?         // « Analyse l'image… », « Réfléchit… »
    var errorMessage: String?
    private(set) var isBusy = false
    private var task: Task<Void, Never>?

    init(conversation: Conversation, context: ModelContext, services: AppServices) {
        self.conversation = conversation
        self.context = context
        self.services = services
    }

    var messages: [ChatMessage] { conversation.sortedMessages }

    // MARK: Envoi

    func send(text: String, image: UIImage?) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isBusy, !clean.isEmpty || image != nil else { return }
        let small = image.map { ImageTools.downscale($0, maxSide: 1024) }
        let user = ChatMessage(role: .user, text: String(clean.prefix(4_000)),
                               imageData: small.flatMap { ImageTools.cleanJPEG($0) })
        user.conversation = conversation
        context.insert(user)
        if conversation.messages.filter({ $0.role == .user }).count <= 1 {
            conversation.title = clean.isEmpty ? "Analyse d'une image" : TextTools.truncate(clean, to: 42)
        }
        conversation.updatedAt = Date()
        try? context.save()
        run(lastUser: user, image: small)
    }

    func regenerate() {
        guard !isBusy else { return }
        if let last = messages.last, last.role == .assistant {
            context.delete(last); try? context.save()
        }
        guard let user = messages.last, user.role == .user else { return }
        run(lastUser: user, image: user.imageData.flatMap(UIImage.init(data:)))
    }

    func stop() { task?.cancel() }

    // MARK: Génération

    private func run(lastUser: ChatMessage, image: UIImage?) {
        isBusy = true
        errorMessage = nil
        streaming = nil
        statusLine = image != nil ? "Regarde l'image…" : "Réfléchit…"
        let mode = conversation.mode
        let hasImage = image != nil

        task = Task { [weak self] in
            guard let self else { return }
            defer { self.isBusy = false; self.streaming = nil; self.statusLine = nil }
            do {
                // 1. Les « yeux » : lecture de l'image sur l'iPhone (texte, visages, objets, couleurs).
                if let image, (lastUser.transcription ?? "").isEmpty {
                    let description = await ImageReader.describe(image)
                    lastUser.transcription = TextTools.truncate(description, to: 2_500)
                    try? self.context.save()
                }
                if !self.services.modelStatus.isReady { self.statusLine = "Ola se réveille…" } else { self.statusLine = "Réfléchit…" }

                // 2. Le « cerveau » : l'IA locale répond.
                var raw = try await self.generate(mode: mode, historyBudget: nil)
                var parsed = ReplyParser.parse(raw)

                // 3. Anti-copie (Rebond) : si un message ressemble trop à un exemple, on réécrit une fois.
                let copied = parsed.messages.filter { self.services.copyGuard.isCopied($0) }
                if mode == .rebond, !copied.isEmpty, !Task.isCancelled {
                    self.statusLine = "Améliore ses idées…"
                    self.streaming = nil
                    let note = "(Note interne, ne la mentionne pas : ces messages sont recopiés d'exemples, c'est interdit : "
                        + copied.map { "« \($0) »" }.joined(separator: ", ")
                        + ". Réécris ta réponse avec des messages entièrement neufs.)"
                    if let retry = try? await self.generate(mode: mode, historyBudget: nil, extraNote: note) {
                        raw = retry; parsed = ReplyParser.parse(raw)
                    }
                }

                // 4. Mémoire et actions (jamais d'action déclenchée pendant un tour avec image).
                var memory = self.applyLearning(parsed, mode: mode)
                if mode == .ola && !hasImage {
                    memory = !TaskActions.apply(parsed, context: self.context).isEmpty || memory
                }
                let reply = ChatMessage(role: .assistant, text: raw)
                reply.conversation = self.conversation
                reply.updatedMemory = memory
                self.context.insert(reply)
                self.conversation.updatedAt = Date()
                try? self.context.save()
                Task { await LearningMemory.consolidateIfNeeded(context: self.context) }
            } catch let e as LocalAIError {
                if case .cancelled = e {
                    if let partial = self.streaming, !partial.isEmpty { self.saveAssistant(partial + "\n\n*(réponse arrêtée)*") }
                } else if case .contextTooLong = e {
                    if let raw = try? await self.generate(mode: mode, historyBudget: 1_200) {
                        self.saveAssistant(raw)
                    } else { self.errorMessage = e.errorDescription }
                } else {
                    self.errorMessage = e.errorDescription
                }
            } catch {
                self.errorMessage = LocalAIError.from(error).errorDescription
            }
            self.services.refreshStatus()
        }
    }

    private func saveAssistant(_ text: String) {
        let reply = ChatMessage(role: .assistant, text: text)
        reply.conversation = conversation
        context.insert(reply)
        try? context.save()
    }

    private func generate(mode: ChatMode, historyBudget: Int?, extraNote: String? = nil) async throws -> String {
        let instructions = buildInstructions(mode: mode)
        var prompt = buildHistory(budget: historyBudget ?? LocalAI.historyBudget)
        if let extraNote { prompt += "\n\n" + extraNote }
        return try await LocalAI.stream(instructions: instructions, prompt: prompt, imageDescription: nil,
                                        temperature: mode == .rebond ? 0.85 : 0.7) { [weak self] partial in
            self?.statusLine = nil
            self?.streaming = partial
        }
    }

    /// Consignes = personnalité + mémoire + contexte du jour (Ola) ou exemples pertinents (Rebond).
    private func buildInstructions(mode: ChatMode) -> String {
        var parts: [String] = []
        switch mode {
        case .ola:
            parts.append(Prompts.ola(firstName: AppSettings.firstName))
            let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
            let cal = Calendar.current
            let today = tasks.filter { $0.repeatsDaily || ($0.dueDate.map { cal.isDateInToday($0) } ?? false) }
            let challenge = ChallengeStore.today(context: context, engine: services.challenges)
            parts.append(Prompts.dayContext(date: Date(), tasks: today, challenge: challenge.text))
        case .rebond:
            parts.append(Prompts.rebond)
            let query = messages.suffix(4).map { ($0.transcription ?? "") + " " + $0.text }.joined(separator: " ")
            let avoided = LearningMemory.items(.avoid, mode: .rebond, context: context).map(\.text)
            let examples = services.examples.top(for: query, k: 3, excluding: avoided)
            if !examples.isEmpty {
                parts.append("3 EXEMPLES DE NIVEAU (pour le ton et la longueur seulement ; INTERDIT de les recopier, ils parlent d'autres personnes) :\n"
                    + examples.map { "- (\($0.contexte)) → \($0.taquine) / \($0.directe). Leçon : \($0.lecon)" }.joined(separator: "\n"))
            }
        }
        let memory = LearningMemory.promptBlock(mode: mode, context: context)
        if !memory.isEmpty { parts.append(memory) }
        return parts.joined(separator: "\n\n")
    }

    /// Historique récent, du plus ancien au plus récent, dans la limite du budget.
    private func buildHistory(budget: Int) -> String {
        var lines: [String] = []
        var used = 0
        for (i, m) in messages.reversed().enumerated() {
            var line: String
            if m.role == .user {
                var t = m.text
                if m.imageData != nil {
                    t = "[Image envoyée" + (m.transcription.map { " ; contenu lu automatiquement :\n\($0)\n" } ?? "") + "] " + t
                }
                line = "LUI : " + t
            } else {
                // On retire les balises de service pour économiser la place.
                line = "TOI : " + ReplyParser.parse(m.text).plainText
            }
            line = TextTools.truncate(line, to: i == 0 ? 3_200 : 1_200)
            if used + line.count > budget, !lines.isEmpty { break }
            used += line.count
            lines.insert(line, at: 0)
        }
        return lines.joined(separator: "\n\n") + "\n\nTOI :"
    }

    /// La mémoire qui apprend.
    private func applyLearning(_ parsed: ParsedReply, mode: ChatMode) -> Bool {
        var changed = false
        for rule in parsed.learned {
            changed = LearningMemory.learn(.rule, mode: mode, text: rule, context: context) || changed
        }
        for w in parsed.winners {
            changed = LearningMemory.learn(.winner, mode: mode, text: w.text, situation: w.situation, context: context) || changed
        }
        return changed
    }

    /// 👍 / 👎 sur un message proposé.
    func vote(message: String, good: Bool, situation: String) {
        if good {
            LearningMemory.learn(.winner, mode: conversation.mode, text: message, situation: situation, context: context)
        } else {
            LearningMemory.learn(.avoid, mode: conversation.mode, text: message, context: context)
        }
    }

    func voteState(for message: String) -> Bool? {
        if LearningMemory.items(.winner, context: context).contains(where: { TextTools.sameText($0.text, message) }) { return true }
        if LearningMemory.items(.avoid, context: context).contains(where: { TextTools.sameText($0.text, message) }) { return false }
        return nil
    }
}
