import Foundation

enum TipKind: String, Codable, CaseIterable {
    case homme, hobby, photo

    var title: String {
        switch self {
        case .homme: return "Astuce d'homme"
        case .hobby: return "Hobby à tester"
        case .photo: return "Idée photo aesthetic"
        }
    }
    var symbol: String {
        switch self {
        case .homme: return "comb.fill"
        case .hobby: return "guitars.fill"
        case .photo: return "camera.aperture"
        }
    }
}

struct Tip: Codable, Identifiable, Equatable {
    let id: String
    let kind: TipKind
    let category: String
    let text: String
}

/// Idée générée par l'IA quand il veut « une autre idée » (réponse JSON décodée).
struct GeneratedTip: Decodable {
    var theme: String
    var idee: String
}

/// Une astuce, un hobby et une idée photo différents chaque jour, sans serveur.
struct DailyTips {
    let tips: [Tip]

    static func loadBundled() -> DailyTips {
        guard let url = Bundle.main.url(forResource: "tips", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Tip].self, from: data) else { return DailyTips(tips: []) }
        return DailyTips(tips: list)
    }

    func tip(_ kind: TipKind, for day: Date = Date(), offset: Int = 0, calendar: Calendar = .current) -> Tip? {
        let list = tips.filter { $0.kind == kind }
        guard !list.isEmpty else { return nil }
        let n = (calendar.ordinality(of: .day, in: .era, for: day) ?? 0) + offset
        return list[((n % list.count) + list.count) % list.count]
    }

    @MainActor
    static func generate(_ kind: TipKind) async throws -> Tip {
        let ask: String
        switch kind {
        case .homme:
            ask = "Donne une astuce pratique d'hygiène, de soin (peau, barbe, cheveux crépus ou bouclés), d'odeur, de style ou de rangement pour un jeune homme. Exacte, simple, sans produit de marque."
        case .hobby:
            ask = "Propose un hobby original à tester pour un étudiant en génie logiciel qui joue du clavier à l'église, vit à Ottawa-Gatineau et aime apprendre. Peu coûteux."
        case .photo:
            ask = "Propose une idée de photo à la direction artistique aesthetic, inspirée des tendances TikTok, Instagram et Pinterest : sujet, lumière, cadrage, retouche. Responsable : pas de personnes sans leur accord, pas de lieu dangereux."
        }
        let g = try await LocalAI.json(GeneratedTip.self,
                                       instructions: "Tu es Ola, un ami bienveillant et stylé. Réponds en français, concret et court.",
                                       prompt: ask + " Deux ou trois phrases, avec un premier pas faisable aujourd'hui.",
                                       schema: #"{"theme": "un ou deux mots", "idee": "..."}"#)
        return Tip(id: "ia-\(UUID().uuidString.prefix(6))", kind: kind,
                   category: TextTools.truncate(g.theme, to: 30), text: TextTools.truncate(g.idee, to: 400))
    }
}
