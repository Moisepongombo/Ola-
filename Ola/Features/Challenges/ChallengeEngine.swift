import Foundation
import SwiftData

struct Challenge: Codable, Identifiable, Equatable {
    let id: String
    let category: String
    let text: String
}

/// Défi inventé par l'IA (réponse JSON décodée).
struct GeneratedChallenge: Decodable {
    var categorie: String
    var defi: String
}

/// Choisit le défi du jour : stable pour la journée, jamais le même que les 30 derniers jours.
struct ChallengeEngine {
    let library: [Challenge]

    static func loadBundled() -> ChallengeEngine {
        guard let url = Bundle.main.url(forResource: "challenges", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Challenge].self, from: data), !list.isEmpty else {
            return ChallengeEngine(library: [Challenge(id: "c0", category: "Fou rire", text: "Fais rire quelqu'un aujourd'hui.")])
        }
        return ChallengeEngine(library: list)
    }

    func pick(dayKey: String, recentIDs: Set<String>, reroll: Int = 0) -> Challenge {
        let pool = library.filter { !recentIDs.contains($0.id) }
        let candidates = pool.isEmpty ? library : pool
        var hash: UInt64 = 1469598103934665603
        for b in (dayKey + "#\(reroll)").utf8 { hash = (hash ^ UInt64(b)) &* 1099511628211 }
        return candidates[Int(hash % UInt64(candidates.count))]
    }

    /// Nombre de jours consécutifs avec un défi réussi (en finissant hier ou aujourd'hui).
    static func streak(records: [ChallengeRecord], today: Date = Date(), calendar: Calendar = .current) -> Int {
        let done = Set(records.filter { $0.completedAt != nil }.map(\.dayKey))
        var day = today
        if !done.contains(DayKey.of(day, calendar: calendar)) {
            guard let y = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        var count = 0
        while done.contains(DayKey.of(day, calendar: calendar)) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }
}

@MainActor
enum ChallengeStore {
    static func today(context: ModelContext, engine: ChallengeEngine, now: Date = Date()) -> ChallengeRecord {
        let key = DayKey.of(now)
        let desc = FetchDescriptor<ChallengeRecord>(predicate: #Predicate { $0.dayKey == key })
        if let existing = try? context.fetch(desc).first { return existing }
        let recent = recentIDs(context: context)
        let record = ChallengeRecord(dayKey: key, challenge: engine.pick(dayKey: key, recentIDs: recent))
        context.insert(record)
        try? context.save()
        return record
    }

    static func recentIDs(context: ModelContext, days: Int = 30) -> Set<String> {
        var desc = FetchDescriptor<ChallengeRecord>(sortBy: [SortDescriptor(\.dayKey, order: .reverse)])
        desc.fetchLimit = days
        return Set(((try? context.fetch(desc)) ?? []).map(\.challengeID))
    }

    static func reroll(_ record: ChallengeRecord, context: ModelContext, engine: ChallengeEngine) {
        guard record.rerolls < 2, record.completedAt == nil else { return }
        record.rerolls += 1
        var recent = recentIDs(context: context)
        recent.insert(record.challengeID)
        let next = engine.pick(dayKey: record.dayKey, recentIDs: recent, reroll: record.rerolls)
        record.challengeID = next.id
        record.text = next.text
        record.category = next.category
        try? context.save()
    }

    static func surprise(_ record: ChallengeRecord, context: ModelContext) async throws {
        guard record.rerolls < 2, record.completedAt == nil else { return }
        let g = try await LocalAI.json(GeneratedChallenge.self,
            instructions: "Tu inventes des défis du jour drôles, originaux et bienveillants pour un jeune adulte. Jamais dangereux, illégal, gênant pour les autres ou payant. En français.",
            prompt: "Invente un défi du jour inattendu, faisable aujourd'hui, en une ou deux phrases. Évite ce thème déjà proposé : \(record.text)",
            schema: #"{"categorie": "Fou rire", "defi": "..."}"#)
        record.rerolls += 1
        record.challengeID = "ia-\(UUID().uuidString.prefix(8))"
        record.text = TextTools.truncate(g.defi, to: 280)
        record.category = TextTools.truncate(g.categorie, to: 30)
        try? context.save()
    }

    static func complete(_ record: ChallengeRecord, context: ModelContext) {
        guard record.completedAt == nil else { return }
        record.completedAt = Date()
        AppSettings.challengePoints += 10
        try? context.save()
    }
}
