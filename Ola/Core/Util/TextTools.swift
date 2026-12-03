import Foundation

/// Outils de texte partagés : normalisation, mots, bigrammes.
enum TextTools {
    static let stopwords: Set<String> = [
        "les", "des", "une", "est", "que", "qui", "pas", "pour", "dans", "sur", "avec", "son", "ses",
        "mais", "elle", "lui", "moi", "toi", "tes", "mes", "ton", "mon", "ta", "ma", "sa", "ce", "cet",
        "cette", "aux", "par", "plus", "tout", "tous", "comme", "fait", "faire", "bien", "alors", "donc",
        "quoi", "ça", "ca", "suis", "tu", "il", "je", "on", "nous", "vous", "ils", "elles", "et", "ou",
        "de", "du", "la", "le", "un", "a", "au", "en", "y", "ne", "se", "si", "the", "and"
    ]

    /// Minuscules, sans accents, seulement lettres et chiffres.
    static func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr"))
            .lowercased()
    }

    static func words(_ text: String) -> [String] {
        normalize(text)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    /// Mots utiles pour la recherche (sans mots vides, au moins 3 lettres).
    static func keywords(_ text: String) -> [String] {
        words(text).filter { $0.count >= 3 && !stopwords.contains($0) }
    }

    static func bigrams(_ text: String) -> Set<String> {
        let w = words(text)
        guard w.count >= 2 else { return [] }
        return Set((1..<w.count).map { w[$0 - 1] + " " + w[$0] })
    }

    static func sameText(_ a: String, _ b: String) -> Bool {
        words(a) == words(b)
    }

    static func truncate(_ text: String, to max: Int) -> String {
        text.count <= max ? text : String(text.prefix(max)) + "…"
    }
}
