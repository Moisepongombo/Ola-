import Foundation

/// Une réponse de l'IA = du texte libre + des balises :
/// <msg style="Taquine" meca="Boomerang">message à envoyer</msg>
/// <appris>règle retenue</appris>, <gagnant situation="…">message qui a marché</gagnant>,
/// <transcription>contenu lu dans l'image</transcription>
struct ParsedReply: Equatable {
    enum Segment: Equatable {
        case text(String)
        case message(text: String, style: String, mechanic: String)
    }
    var segments: [Segment] = []
    var learned: [String] = []
    var winners: [(situation: String, text: String)] = []
    var transcription: String = ""
    var tasks: [(title: String, when: String, daily: Bool)] = []
    var reflections: [String] = []

    static func == (a: ParsedReply, b: ParsedReply) -> Bool {
        a.segments == b.segments && a.learned == b.learned && a.transcription == b.transcription
            && a.winners.map(\.text) == b.winners.map(\.text)
    }

    var messages: [String] {
        segments.compactMap { if case let .message(t, _, _) = $0 { return t } else { return nil } }
    }

    /// Texte complet lisible (pour copier toute la réponse).
    var plainText: String {
        segments.map {
            switch $0 {
            case .text(let t): return t.trimmingCharacters(in: .whitespacesAndNewlines)
            case .message(let t, _, _): return t
            }
        }.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
}

enum ReplyParser {
    static func parse(_ raw: String) -> ParsedReply {
        var out = ParsedReply()
        var t = raw

        t = extract(t, tag: "transcription") { _, body in out.transcription = body }
        t = extract(t, tag: "appris") { _, body in if !body.isEmpty { out.learned.append(body) } }
        t = extract(t, tag: "gagnant") { attrs, body in
            if !body.isEmpty { out.winners.append((attribute("situation", in: attrs), body)) }
        }
        t = extract(t, tag: "suite") { _, _ in }
        t = extract(t, tag: "tache") { attrs, body in
            let daily = ["oui", "true", "1"].contains(attribute("chaqueJour", in: attrs).lowercased())
            out.tasks.append((body, attribute("quand", in: attrs), daily))
        }
        t = extract(t, tag: "reflexion") { _, body in if !body.isEmpty { out.reflections.append(body) } }

        // Pendant l'écriture : on cache une balise de service pas encore fermée.
        if let r = t.range(of: #"<(transcription|appris|gagnant|suite|tache|reflexion)[\s\S]*$"#, options: .regularExpression) {
            t.removeSubrange(r)
        }
        if let r = t.range(of: #"<[a-z]*$"#, options: .regularExpression) { t.removeSubrange(r) }

        // Découpe texte / cartes de messages.
        let pattern = #"<msg([^>]*)>([\s\S]*?)(</msg>|$)"#
        guard let re = try? NSRegularExpression(pattern: pattern) else {
            out.segments = [.text(t)]; return out
        }
        let ns = t as NSString
        var cursor = 0
        for m in re.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            if m.range.location > cursor {
                let chunk = ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
                if !chunk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { out.segments.append(.text(chunk)) }
            }
            let attrs = ns.substring(with: m.range(at: 1))
            let body = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !body.isEmpty {
                out.segments.append(.message(text: body,
                                             style: attribute("style", in: attrs),
                                             mechanic: attribute("meca", in: attrs)))
            }
            cursor = m.range.location + m.range.length
        }
        if cursor < ns.length {
            let rest = ns.substring(from: cursor)
            if !rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { out.segments.append(.text(rest)) }
        }
        return out
    }

    private static func extract(_ text: String, tag: String, _ found: (String, String) -> Void) -> String {
        let pattern = "<\(tag)([^>]*)>([\\s\\S]*?)</\(tag)>"
        guard let re = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            found(ns.substring(with: m.range(at: 1)),
                  ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return re.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "")
    }

    static func attribute(_ name: String, in attrs: String) -> String {
        guard let r = attrs.range(of: "\(name)=\"([^\"]*)\"", options: .regularExpression) else { return "" }
        let match = String(attrs[r])
        return String(match.dropFirst(name.count + 2).dropLast())
    }
}
