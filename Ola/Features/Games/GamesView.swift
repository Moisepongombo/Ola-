import SwiftUI

/// Les jeux : certains fonctionnent sans IA (pendu, vrai ou faux de la bibliothèque),
/// d'autres lancent une conversation de jeu avec Ola ou Rebond.
struct GamesView: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        NavigationStack {
            List {
                Section("Jeux rapides") {
                    NavigationLink { TrueFalseGame() } label: {
                        Label("Vrai ou faux ?", systemImage: "checkmark.circle.badge.questionmark")
                    }
                    NavigationLink { HangmanGame() } label: {
                        Label("Le pendu", systemImage: "character.textbox")
                    }
                }
                Section("Jouer avec Ola") {
                    gameButton("20 questions", "brain.head.profile", .ola,
                               "Jouons aux 20 questions : tu penses à un personnage célèbre (africain si possible), je pose des questions fermées et tu réponds par oui ou non. Commence !")
                    gameButton("Histoire dont je suis le héros", "book.fill", .ola,
                               "Raconte-moi une histoire interactive courte dont je suis le héros, dans l'univers de mon choix. Après chaque passage, propose 3 choix numérotés. Demande-moi d'abord l'univers.")
                    gameButton("Quiz culture générale", "graduationcap.fill", .ola,
                               "Fais-moi un quiz de culture générale de 5 questions, une à la fois, avec 3 choix. Mélange Afrique, histoire, sciences, économie et tech. Donne la bonne réponse et une anecdote après chacune de mes réponses.")
                    gameButton("Devinettes", "questionmark.bubble.fill", .ola,
                               "Pose-moi une devinette drôle. Attends ma réponse avant de donner la solution, puis enchaîne avec une autre.")
                }
                Section("Jouer avec Rebond") {
                    gameButton("Duel de disquettes", "flame.fill", .rebond,
                               "Lance un duel de disquettes : donne-moi une situation de drague réaliste (story, appli, rencontre en vrai), j'écris ma réponse, tu la notes sur 10 avec un conseil précis, puis tu proposes la tienne. Une situation à la fois.")
                }
            }
            .navigationTitle("Jeux")
        }
    }

    private func gameButton(_ title: String, _ symbol: String, _ mode: ChatMode, _ starter: String) -> some View {
        Button { services.openChat(mode, starter: starter) } label: {
            Label { Text(title).foregroundStyle(.primary) } icon: { Image(systemName: symbol).foregroundStyle(.blue) }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Vrai ou faux

struct TrueFalseQuestion: Decodable {
    var affirmation: String
    var estVraie: Bool
    var explication: String
}

struct TrueFalseGame: View {
    @Environment(AppServices.self) private var services
    @State private var statement = ""
    @State private var isTrue = true
    @State private var explanation = ""
    @State private var answered: Bool?
    @State private var score = 0
    @State private var total = 0
    @State private var loading = false
    @State private var fromAI = false

    var body: some View {
        VStack(spacing: 22) {
            Text("Score : \(score) / \(total)").font(.headline)
            Text(statement.isEmpty ? "…" : statement)
                .font(.title3.weight(.semibold)).multilineTextAlignment(.center).padding()
                .frame(maxWidth: .infinity, minHeight: 160)
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 20))
            if let answered {
                Text(answered == isTrue ? "Bravo ! 🎉" : "Raté 😅").font(.title2.weight(.bold))
                Text(explanation).multilineTextAlignment(.center).foregroundStyle(.secondary)
                if fromAI { Text("Question inventée par l'IA : elle peut se tromper.").font(.caption2).foregroundStyle(.secondary) }
                Button("Question suivante") { next() }.buttonStyle(.borderedProminent)
            } else {
                HStack(spacing: 16) {
                    Button("Vrai") { answer(true) }.buttonStyle(.borderedProminent).tint(.green)
                    Button("Faux") { answer(false) }.buttonStyle(.borderedProminent).tint(.red)
                }
                .font(.title3.weight(.semibold))
                .disabled(loading || statement.isEmpty)
            }
            if loading { ProgressView() }
            Spacer()
        }
        .padding()
        .navigationTitle("Vrai ou faux ?")
        .onAppear { if statement.isEmpty { next() } }
    }

    private func answer(_ v: Bool) {
        answered = v
        total += 1
        if v == isTrue { score += 1 }
    }

    /// Une question sur deux vient de l'IA (si disponible), les autres de la bibliothèque vérifiée.
    private func next() {
        answered = nil
        if services.modelStatus.isReady && total % 2 == 1 {
            loading = true
            Task {
                if let q = try? await LocalAI.json(TrueFalseQuestion.self,
                        instructions: "Tu crées des questions vrai/faux fiables en français, sur l'histoire, l'Afrique, les sciences, l'économie, la technologie ou la psychologie. N'invente pas de faits : si tu n'es pas certain, choisis un fait très connu.",
                        prompt: "Nouvelle question différente de : \(statement)",
                        schema: #"{"affirmation": "...", "estVraie": true, "explication": "..."}"#,
                        temperature: 0.7) {
                    statement = q.affirmation; isTrue = q.estVraie; explanation = q.explication; fromAI = true
                } else { fromLibrary() }
                loading = false
            }
        } else { fromLibrary() }
    }

    /// Bibliothèque vérifiée : les vraies affirmations viennent des faits intégrés,
    /// les fausses (idées reçues) sont écrites à la main avec leur correction.
    private func fromLibrary() {
        fromAI = false
        if Bool.random(), let f = TrueFalseGame.falseOnes.randomElement() {
            statement = f.0; isTrue = false; explanation = f.1
        } else {
            let fact = services.facts.facts.randomElement()
            statement = fact?.text ?? "Le fleuve Congo est le plus profond du monde."
            isTrue = true
            explanation = "C'est vrai ! (\(fact?.category ?? "Nature"))"
        }
    }

    static let falseOnes: [(String, String)] = [
        ("La Grande Muraille de Chine est visible à l'œil nu depuis la Lune.", "Faux : elle est bien trop étroite pour être vue de la Lune à l'œil nu."),
        ("On n'utilise que 10 % de notre cerveau.", "Faux : l'imagerie montre que presque toutes les zones du cerveau sont actives au cours d'une journée."),
        ("Le Sahara est le plus grand désert du monde.", "Faux : c'est l'Antarctique (un désert froid). Le Sahara est le plus grand désert chaud."),
        ("Les chauves-souris sont aveugles.", "Faux : elles voient, et beaucoup utilisent en plus l'écholocation."),
        ("Napoléon était exceptionnellement petit.", "Faux : il mesurait environ 1,69 m, dans la moyenne de son époque."),
        ("La capitale de l'Australie est Sydney.", "Faux : c'est Canberra."),
        ("Les poissons rouges ont une mémoire de 3 secondes.", "Faux : des expériences montrent qu'ils retiennent des choses pendant des mois."),
        ("Le Nil traverse la RDC.", "Faux : le Nil traverse notamment l'Ouganda, le Soudan du Sud, le Soudan et l'Égypte. Le grand fleuve de la RDC, c'est le Congo."),
        ("L'Afrique est un pays.", "Faux : c'est un continent de 54 pays reconnus par l'ONU."),
        ("Le premier iPhone est sorti en 2010.", "Faux : il est sorti en 2007.")
    ]
}

// MARK: - Pendu (100 % hors ligne)

struct HangmanGame: View {
    static let words = ["KINSHASA", "OTTAWA", "CLAVIER", "RUMBA", "LUMUMBA", "TOMBOUCTOU", "ALGORITHME", "BASSE", "SAVANE",
                        "BAOBAB", "GATINEAU", "PYRAMIDE", "ZIMBABWE", "LINGALA", "SWAHILI", "ECONOMIE", "PSYCHOLOGIE",
                        "SATELLITE", "ORCHESTRE", "MANUSCRIT", "ELEPHANT", "CHOCOLAT", "AVENTURE", "PHOTOGRAPHIE",
                        "RESEAU", "BATTERIE", "COBALT", "FLEUVE", "MONTAGNE", "GALAXIE", "MELODIE", "SOURIRE"]
    @State private var word = HangmanGame.words.randomElement() ?? "ANGE"
    @State private var guessed: Set<Character> = []
    private let maxErrors = 7
    private var errors: Int { guessed.filter { !word.contains($0) }.count }
    private var won: Bool { word.allSatisfy { guessed.contains($0) } }
    private var lost: Bool { errors >= maxErrors }

    var body: some View {
        VStack(spacing: 24) {
            Text(String(repeating: "❤️", count: max(0, maxErrors - errors)) + String(repeating: "🖤", count: min(errors, maxErrors)))
            Text(word.map { guessed.contains($0) || lost ? String($0) : "_" }.joined(separator: " "))
                .font(.system(.largeTitle, design: .monospaced).weight(.bold))
                .minimumScaleFactor(0.5).lineLimit(1)
            if won { Text("Gagné ! 🎉").font(.title.weight(.bold)) }
            if lost { Text("Perdu… le mot était \(word)").font(.title3) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ"), id: \.self) { c in
                    Button(String(c)) { guessed.insert(c) }
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(guessed.contains(c) ? Color.gray.opacity(0.2) : Color.indigo.opacity(0.15), in: .rect(cornerRadius: 8))
                        .disabled(guessed.contains(c) || won || lost)
                }
            }
            if won || lost {
                Button("Nouveau mot") {
                    word = HangmanGame.words.filter { $0 != word }.randomElement() ?? "ANGE"
                    guessed = []
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .padding()
        .navigationTitle("Le pendu")
    }
}
