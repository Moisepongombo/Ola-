import SwiftUI
import SwiftData

/// Journal privé : réflexions, humeur, et une question du jour pour réfléchir.
struct JournalView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @Query(sort: \JournalEntry.createdAt, order: .reverse) private var entries: [JournalEntry]
    @State private var editing: JournalEntry?
    @State private var creating = false
    @State private var search = ""

    static let prompts = [
        "Qu'est-ce qui t'a fait sourire aujourd'hui ?",
        "De quoi es-tu fier cette semaine, même un petit truc ?",
        "Qu'est-ce que tu ferais si tu étais sûr de ne pas échouer ?",
        "Quelle personne aimerais-tu remercier, et pourquoi ?",
        "Qu'as-tu appris aujourd'hui (en cours, au travail, sur toi) ?",
        "Qu'est-ce qui te prend de l'énergie en ce moment ? Qu'est-ce qui t'en donne ?",
        "Où veux-tu être dans un an ? Quel petit pas cette semaine ?",
        "Quelle prière ou quelle pensée t'accompagne aujourd'hui ?"
    ]

    private var todayPrompt: String {
        let n = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return Self.prompts[n % Self.prompts.count]
    }

    private var filtered: [JournalEntry] {
        search.isEmpty ? entries : entries.filter { $0.text.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Question du jour", systemImage: "quote.bubble").font(.caption.weight(.semibold)).foregroundStyle(.purple)
                        Text(todayPrompt).font(.headline)
                        Button("Répondre") { creating = true }.font(.subheadline.weight(.semibold))
                    }
                    .padding(.vertical, 4)
                }
                ForEach(filtered) { e in
                    Button { editing = e } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Text(e.mood).font(.title2)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(e.text).lineLimit(3).foregroundStyle(.primary)
                                Text(e.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Supprimer", systemImage: "trash") }
                        Button { services.openChat(.ola, starter: "J'aimerais en parler : « \(TextTools.truncate(e.text, to: 600)) »") } label: {
                            Label("En parler", systemImage: "bubble.left")
                        }.tint(.indigo)
                    }
                }
            }
            .searchable(text: $search, prompt: "Rechercher dans le journal")
            .navigationTitle("Journal")
            .toolbar { Button { creating = true } label: { Image(systemName: "square.and.pencil") }.accessibilityLabel("Nouvelle réflexion") }
            .sheet(isPresented: $creating) { JournalEditor(entry: nil, prompt: todayPrompt) }
            .sheet(item: $editing) { JournalEditor(entry: $0, prompt: nil) }
        }
    }
}

struct JournalEditor: View {
    let entry: JournalEntry?
    let prompt: String?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var mood = "🙂"
    private let moods = ["😄", "🙂", "😐", "😔", "😤", "🙏", "💭", "🔥"]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if let prompt, entry == nil { Text(prompt).font(.headline).foregroundStyle(.purple) }
                HStack {
                    ForEach(moods, id: \.self) { m in
                        Button(m) { mood = m }
                            .font(.title2)
                            .padding(4)
                            .background(mood == m ? Color.purple.opacity(0.2) : .clear, in: .circle)
                            .accessibilityLabel("Humeur \(m)")
                    }
                }
                TextEditor(text: $text)
                    .padding(8)
                    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 12))
            }
            .padding()
            .navigationTitle(entry == nil ? "Nouvelle réflexion" : "Réflexion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let entry { text = entry.text; mood = entry.mood }
                else if let prompt { text = prompt + "\n\n" }
            }
        }
    }

    private func save() {
        let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(20_000))
        if let entry {
            entry.text = clean; entry.mood = mood; entry.updatedAt = Date()
        } else {
            context.insert(JournalEntry(text: clean, mood: mood))
        }
        try? context.save()
        dismiss()
    }
}
