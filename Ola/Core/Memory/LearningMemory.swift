import Foundation
import SwiftData

/// La mémoire qui apprend : règles, messages gagnants, messages à éviter.
/// Tout est stocké dans la base locale chiffrée.
@MainActor
enum LearningMemory {
    static let maxRules = 30
    static let maxWinners = 60
    static let maxAvoid = 40

    static func items(_ kind: MemoryKind, mode: ChatMode? = nil, context: ModelContext) -> [MemoryItem] {
        let raw = kind.rawValue
        let desc = FetchDescriptor<MemoryItem>(predicate: #Predicate { $0.kindRaw == raw },
                                               sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        let all = (try? context.fetch(desc)) ?? []
        guard let mode else { return all }
        return all.filter { $0.mode == mode }
    }

    @discardableResult
    static func learn(_ kind: MemoryKind, mode: ChatMode, text: String, situation: String = "", context: ModelContext) -> Bool {
        let clean = TextTools.truncate(text.trimmingCharacters(in: .whitespacesAndNewlines), to: 300)
        guard !clean.isEmpty, !violatesSafety(clean) else { return false }
        let existing = items(kind, context: context)
        if existing.contains(where: { TextTools.sameText($0.text, clean) }) { return false }
        // Un message ne peut pas être à la fois « gagnant » et « à éviter ».
        if kind == .winner { forget(.avoid, text: clean, context: context) }
        if kind == .avoid { forget(.winner, text: clean, context: context) }
        context.insert(MemoryItem(kind: kind, mode: mode, text: clean,
                                  situation: TextTools.truncate(situation, to: 160)))
        trim(kind, context: context)
        try? context.save()
        return true
    }

    static func forget(_ kind: MemoryKind, text: String, context: ModelContext) {
        for item in items(kind, context: context) where TextTools.sameText(item.text, text) {
            context.delete(item)
        }
        try? context.save()
    }

    private static func trim(_ kind: MemoryKind, context: ModelContext) {
        let limit = kind == .rule ? maxRules : kind == .winner ? maxWinners : maxAvoid
        let all = items(kind, context: context)
        if all.count > limit { all.suffix(from: limit).forEach(context.delete) }
    }

    /// Garde-fou : on refuse d'apprendre des règles dangereuses, même si l'IA les propose.
    static func violatesSafety(_ text: String) -> Bool {
        let t = TextTools.normalize(text)
        let banned = ["insiste", "insister", "culpabil", "rabaiss", "jalou", "sexuel", "sexualis",
                      "ignore son refus", "ignorer son refus", "mentir", "manipul", "harcel", "mineur"]
        return banned.contains { t.contains($0) }
    }

    /// Bloc de mémoire injecté dans les consignes (court, pour la petite fenêtre du modèle).
    static func promptBlock(mode: ChatMode, context: ModelContext) -> String {
        let rules = items(.rule, mode: mode, context: context).prefix(10)
        var parts: [String] = []
        if !rules.isEmpty {
            parts.append("CE QUE TU AS APPRIS AVEC LUI (priorité) :\n" + rules.map { "- \($0.text)" }.joined(separator: "\n"))
        }
        if mode == .rebond {
            let wins = items(.winner, mode: .rebond, context: context).prefix(4)
            if !wins.isEmpty {
                parts.append("MESSAGES QUI ONT MARCHÉ (inspire-toi du ton, ne recopie pas) :\n" + wins.map { "- « \($0.text) »" }.joined(separator: "\n"))
            }
            let bad = items(.avoid, mode: .rebond, context: context).prefix(4)
            if !bad.isEmpty {
                parts.append("MESSAGES QU'IL N'A PAS AIMÉS (évite ce genre) :\n" + bad.map { "- « \($0.text) »" }.joined(separator: "\n"))
            }
        }
        return parts.joined(separator: "\n\n")
    }

    /// Quand il y a beaucoup de règles, l'IA les fusionne en une liste courte (par personnalité).
    static func consolidateIfNeeded(context: ModelContext) async {
        for mode in ChatMode.allCases {
            let rules = items(.rule, mode: mode, context: context)
            guard rules.count >= 15 else { continue }
            let prompt = rules.map { "- \($0.text)" }.joined(separator: "\n")
            guard let merged = try? await LocalAI.text(
                instructions: "Tu fusionnes des règles de style apprises par un assistant. Garde au plus 10 règles courtes, sans doublon ni contradiction (la plus récente gagne). Une règle par ligne, commençant par « - ».",
                prompt: prompt) else { continue }
            let lines = merged.split(separator: "\n")
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "-•* ").union(.whitespaces)) }
                .filter { !$0.isEmpty && !violatesSafety($0) }
            guard lines.count >= 3 else { continue }
            rules.forEach(context.delete)
            for line in lines.prefix(10) { context.insert(MemoryItem(kind: .rule, mode: mode, text: line)) }
            try? context.save()
        }
    }
}
