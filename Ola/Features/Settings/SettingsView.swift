import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @Environment(AppLock.self) private var lock
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MemoryItem.createdAt, order: .reverse) private var memory: [MemoryItem]
    @State private var firstName = AppSettings.firstName
    @State private var lockOn = AppSettings.lockEnabled
    @State private var details = AppSettings.showNotificationDetails
    @State private var challengeOn = AppSettings.challengeReminderOn
    @State private var challengeTime = Calendar.current.date(bySettingHour: AppSettings.challengeReminderMinutes / 60,
                                                             minute: AppSettings.challengeReminderMinutes % 60, second: 0, of: Date()) ?? Date()
    @State private var feedsText = WorldSettings.feeds.joined(separator: "\n")
    @State private var confirmWipe = false
    private var models: ModelManager { ModelManager.shared }

    var body: some View {
        NavigationStack {
            Form {
                Section("Toi") {
                    TextField("Ton prénom (pour qu'Ola t'appelle par ton nom)", text: $firstName)
                        .onChange(of: firstName) { _, v in AppSettings.firstName = v }
                }

                Section {
                    Label(services.modelStatus.explanation,
                          systemImage: services.modelStatus.isReady ? "checkmark.seal.fill" : "arrow.down.circle")
                    if case .downloading(let p) = services.modelStatus { ProgressView(value: p) }
                    Picker("Taille du cerveau", selection: Binding(get: { models.selected }, set: { models.selected = $0 })) {
                        ForEach(OfflineModel.allCases) { Text($0.title).tag($0) }
                    }
                    Text(models.selected.detail).font(.footnote).foregroundStyle(.secondary)
                    if models.isDownloaded(models.selected) {
                        Button("Supprimer ce cerveau (libère de la place)", role: .destructive) { models.delete(models.selected) }
                    } else {
                        Button("Télécharger le cerveau d'Ola (une seule fois, en Wi-Fi)") {
                            Task { await models.download(models.selected) }
                        }
                        .disabled({ if case .downloading = services.modelStatus { return true }; return false }())
                    }
                } header: { Text("Intelligence artificielle") } footer: {
                    Text("Ola a sa propre IA : un modèle open source gratuit (Qwen 2.5, licence Apache 2.0) qui tourne dans ton iPhone grâce à MLX. Il se télécharge une seule fois depuis Hugging Face ; ensuite tout marche en mode avion et aucune conversation ne quitte ton téléphone.")
                }

                Section {
                    Toggle("Verrouiller avec Face ID", isOn: $lockOn)
                        .onChange(of: lockOn) { _, v in AppSettings.lockEnabled = v }
                    Toggle("Afficher le détail des rappels sur l'écran verrouillé", isOn: $details)
                        .onChange(of: details) { _, v in AppSettings.showNotificationDetails = v }
                } header: { Text("Sécurité et vie privée") } footer: {
                    Text("Tes données sont chiffrées par iOS et illisibles quand l'iPhone est verrouillé. Elles ne sont jamais sauvegardées dans iCloud : si tu perds ou effaces ton iPhone, elles disparaissent.")
                }

                Section("Défi du jour") {
                    Toggle("Me prévenir chaque jour", isOn: $challengeOn)
                        .onChange(of: challengeOn) { _, v in AppSettings.challengeReminderOn = v; Task { await Reminders.scheduleDailyChallenge() } }
                    if challengeOn {
                        DatePicker("Heure", selection: $challengeTime, displayedComponents: .hourAndMinute)
                            .onChange(of: challengeTime) { _, v in
                                let c = Calendar.current.dateComponents([.hour, .minute], from: v)
                                AppSettings.challengeReminderMinutes = (c.hour ?? 9) * 60 + (c.minute ?? 0)
                                Task { await Reminders.scheduleDailyChallenge() }
                            }
                    }
                }

                Section {
                    TextEditor(text: $feedsText).frame(minHeight: 120).font(.footnote.monospaced())
                    Button("Enregistrer les sources") {
                        WorldSettings.feeds = feedsText.split(separator: "\n").map(String.init)
                        feedsText = WorldSettings.feeds.joined(separator: "\n")
                    }
                    Button("Sources par défaut") {
                        WorldSettings.feeds = WorldSettings.defaultFeeds
                        feedsText = WorldSettings.feeds.joined(separator: "\n")
                    }
                } header: { Text("Sources de l'actualité (flux RSS)") } footer: {
                    Text("Une adresse par ligne, en https uniquement. Si une source ne marche plus, remplace-la.")
                }

                Section {
                    ForEach(MemoryKind.allCases, id: \.self) { kind in
                        let items = memory.filter { $0.kind == kind }
                        if !items.isEmpty {
                            DisclosureGroup("\(title(kind)) (\(items.count))") {
                                ForEach(items) { m in
                                    VStack(alignment: .leading) {
                                        Text(m.text)
                                        Text("\(m.mode.title)\(m.situation.isEmpty ? "" : " · \(m.situation)")").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .onDelete { $0.map { items[$0] }.forEach(context.delete); try? context.save() }
                            }
                        }
                    }
                    if memory.isEmpty { Text("Ola n'a encore rien appris. Dis-lui ce que tu aimes ou pas, et note ses messages.").foregroundStyle(.secondary) }
                } header: { Text("Ce qu'Ola a appris avec toi") }

                Section {
                    Button("Tout effacer", role: .destructive) { confirmWipe = true }
                } footer: { Text("Supprime définitivement conversations, journal, tâches, défis, briefings et mémoire.") }
            }
            .navigationTitle("Réglages")
            .toolbar { Button("OK") { dismiss() } }
            .confirmationDialog("Tout effacer ? C'est définitif.", isPresented: $confirmWipe, titleVisibility: .visible) {
                Button("Tout effacer", role: .destructive) {
                    try? Persistence.wipeAll(context: context)
                    Reminders.removeAll()
                    AppSettings.challengePoints = 0
                    dismiss()
                }
            }
        }
    }

    private func title(_ k: MemoryKind) -> String {
        switch k { case .rule: "Règles"; case .winner: "Messages qui ont marché"; case .avoid: "Messages à éviter" }
    }
}
