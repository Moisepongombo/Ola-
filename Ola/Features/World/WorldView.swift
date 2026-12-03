import SwiftUI
import SwiftData

struct WorldView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @Query(sort: \Briefing.createdAt, order: .reverse) private var briefings: [Briefing]
    @State private var newsOn = WorldSettings.newsOn
    @State private var notifOn = WorldSettings.notificationsOn
    @State private var working = false
    @State private var error: String?
    @State private var category: String = "Tous"

    var body: some View {
        List {
            Section {
                Toggle("Un fait à 8 h, 12 h et 21 h", isOn: $notifOn)
                    .onChange(of: notifOn) { _, v in
                        WorldSettings.notificationsOn = v
                        Task { await Reminders.scheduleWorldNotifications(library: services.facts) }
                    }
                Toggle("Résumé de l'actualité", isOn: $newsOn)
                    .onChange(of: newsOn) { _, v in
                        WorldSettings.newsOn = v
                        Task { await Reminders.scheduleWorldNotifications(library: services.facts) }
                    }
            } footer: {
                Text("Les faits sont dans l'app : aucune connexion nécessaire. Le résumé de l'actualité est la seule fonction qui utilise Internet : l'app télécharge les titres de journaux publics (lecture seule, rien n'est envoyé) et l'IA de ton iPhone les résume.")
            }

            if newsOn {
                Section("Briefing") {
                    Button {
                        refresh()
                    } label: {
                        HStack {
                            Label("Faire le point maintenant", systemImage: "arrow.clockwise")
                            if working { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(working)
                    if let error { Text(error).foregroundStyle(.red).font(.footnote) }
                    if let b = briefings.first {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(b.label) · \(b.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(LocalizedStringKey(b.text)).font(.callout)
                            Text("\(b.headlineCount) titres · \(b.sources)").font(.caption2).foregroundStyle(.secondary)
                            Text("Résumé fait par l'IA à partir des titres : vérifie les infos importantes à la source.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                    if briefings.count > 1 {
                        NavigationLink("Anciens briefings") {
                            List(briefings.dropFirst()) { b in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("\(b.label) · \(b.createdAt.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                                    Text(LocalizedStringKey(b.text)).font(.callout)
                                }
                            }
                            .navigationTitle("Briefings")
                        }
                    }
                }
            }

            Section("Le savais-tu ?") {
                Picker("Sujet", selection: $category) {
                    Text("Tous").tag("Tous")
                    ForEach(services.facts.categories(), id: \.self) { Text($0).tag($0) }
                }
                ForEach(services.facts.facts.filter { category == "Tous" || $0.category == category }.prefix(40)) { f in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(f.category).font(.caption.weight(.semibold)).foregroundStyle(.teal)
                        Text(f.text)
                    }
                }
            }
        }
        .navigationTitle("Le monde")
        .task {
            // Briefing automatique si le dernier date de plus de 3 heures.
            if newsOn, (briefings.first?.createdAt ?? .distantPast) < Date().addingTimeInterval(-3 * 3600) { refresh() }
        }
    }

    private func refresh() {
        working = true; error = nil
        Task {
            do { _ = try await NewsService.makeBriefing(context: context) }
            catch { self.error = (error as? LocalizedError)?.errorDescription ?? "Impossible de faire le résumé." }
            working = false
        }
    }
}
