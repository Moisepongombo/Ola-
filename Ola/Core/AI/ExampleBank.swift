import Foundation

/// Un exemple de la banque Rebond (même format que dans le prototype web).
struct RebondExample: Codable, Equatable {
    let cat: String
    let contexte: String
    let conversation: String
    let taquine: String
    let directe: String
    let detendue: String
    let lecon: String

    var searchableText: String { [cat, contexte, conversation, lecon].joined(separator: " ") }
    var lines: [String] { [taquine, directe, detendue] }
}

/// « RAG léger » : on ne donne au modèle que les 3 exemples les plus proches de la situation,
/// classés par score TF-IDF (mots en commun pondérés par leur rareté).
/// La fenêtre du modèle local est petite : on ne peut pas tout lui envoyer.
struct ExampleRetriever {
    let examples: [RebondExample]
    private let docs: [[String: Int]]
    private let idf: [String: Double]

    init(examples: [RebondExample]) {
        self.examples = examples
        var df: [String: Int] = [:]
        var docs: [[String: Int]] = []
        for ex in examples {
            var tf: [String: Int] = [:]
            for w in TextTools.keywords(ex.searchableText) { tf[w, default: 0] += 1 }
            for w in tf.keys { df[w, default: 0] += 1 }
            docs.append(tf)
        }
        let n = Double(max(examples.count, 1))
        self.docs = docs
        self.idf = df.mapValues { log((n + 1) / (Double($0) + 1)) + 1 }
    }

    static func loadBundled() -> ExampleRetriever {
        guard let url = Bundle.main.url(forResource: "rebond_examples", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([RebondExample].self, from: data) else {
            return ExampleRetriever(examples: [])
        }
        return ExampleRetriever(examples: list)
    }

    /// Les k exemples les plus pertinents pour la requête, en écartant ceux jugés « Bof ».
    func top(for query: String, k: Int = 3, excluding avoided: [String] = []) -> [RebondExample] {
        let q = Set(TextTools.keywords(query))
        guard !q.isEmpty else { return Array(examples.shuffled().prefix(k)) }
        let scored = examples.indices.map { i -> (Int, Double) in
            let score = q.reduce(0.0) { acc, w in
                acc + (docs[i][w].map { Double($0) * (idf[w] ?? 1) } ?? 0)
            }
            return (i, score)
        }
        .filter { pair in !avoided.contains { TextTools.sameText($0, examples[pair.0].taquine) } }
        .sorted { $0.1 > $1.1 }
        let best = scored.prefix(k).filter { $0.1 > 0 }.map { examples[$0.0] }
        if best.count >= k { return best }
        let filler = examples.shuffled().filter { !best.contains($0) }.prefix(k - best.count)
        return best + filler
    }
}

/// Détecte une réponse recopiée d'un exemple (au moins la moitié des paires de mots identiques).
struct CopyGuard {
    private let corpus: [Set<String>]

    init(examples: [RebondExample], extra: [String] = []) {
        corpus = (examples.flatMap(\.lines) + extra)
            .map(TextTools.bigrams)
            .filter { $0.count >= 2 }
    }

    func isCopied(_ text: String) -> Bool {
        let b = TextTools.bigrams(text)
        guard b.count >= 3 else { return false }
        return corpus.contains { c in
            Double(b.intersection(c).count) / Double(b.count) >= 0.5
        }
    }
}
