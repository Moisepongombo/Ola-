import SwiftUI
import SwiftData

/// L'écran d'accueil : ce qu'Ola te propose aujourd'hui, sans que tu aies à demander.
struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \Briefing.createdAt, order: .reverse) private var briefings: [Briefing]
    @State private var challenge: ChallengeRecord?
    @State private var generated: [TipKind: Tip] = [:]
    @State private var loading: TipKind?
    @State private var showWorld = DemoMode.has("-world")
    @State private var showChallenge = DemoMode.has("-challenge")

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        let name = AppSettings.firstName.isEmpty ? "" : " \(AppSettings.firstName)"
        return (h < 12 ? "Bonjour" : h < 18 ? "Bon après-midi" : "Bonsoir") + name + " 👋"
    }

    private var todayTasks: [TaskItem] {
        let cal = Calendar.current
        return tasks.filter { t in
            !t.isDone && (t.repeatsDaily || t.dueDate.map { cal.isDateInToday($0) } ?? true)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(greeting).font(.largeTitle.weight(.bold))
                    if !services.modelStatus.isReady {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(services.modelStatus.explanation, systemImage: "sparkles")
                            if case .downloading(let p) = services.modelStatus {
                                ProgressView(value: p)
                            } else if services.modelStatus == .notDownloaded {
                                Button("Télécharger le cerveau d'Ola (\(OfflineModel.recommended == .standard ? "≈ 900 Mo" : "≈ 300 Mo"), en Wi-Fi)") {
                                    Task { await ModelManager.shared.download(ModelManager.shared.selected) }
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .font(.footnote).padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.indigo.opacity(0.12), in: .rect(cornerRadius: 12))
                    }

                    if let challenge {
                        NavigationLink { ChallengeView() } label: {
                            section(title: "Défi du jour", symbol: "flame.fill", tint: .orange,
                                    text: challenge.text,
                                    footer: challenge.completedAt == nil ? "Touche pour le relever" : "Réussi ✓")
                        }.buttonStyle(.plain)
                    }

                    let fact = services.facts.fact(for: Date(), slot: 0)
                    section(title: "Le savais-tu ? · \(fact.category)", symbol: "lightbulb.fill", tint: .yellow, text: fact.text)

                    ForEach(TipKind.allCases, id: \.self) { kind in
                        if let tip = generated[kind] ?? services.tips.tip(kind) {
                            section(title: kind.title + " · " + tip.category, symbol: kind.symbol, tint: .indigo, text: tip.text) {
                                Button {
                                    another(kind)
                                } label: {
                                    if loading == kind { ProgressView() } else { Label("Une autre idée", systemImage: "sparkles") }
                                }
                                .font(.footnote.weight(.semibold))
                                .disabled(loading != nil)
                            }
                        }
                    }

                    NavigationLink { WorldView() } label: {
                        section(title: "Le monde", symbol: "globe.europe.africa.fill", tint: .teal,
                                text: briefings.first.map { "\($0.label) du \($0.createdAt.formatted(date: .abbreviated, time: .shortened))" }
                                    ?? (WorldSettings.newsOn ? "Génère ton premier résumé de l'actualité." : "Faits du jour et résumé de l'actualité (à activer)."),
                                footer: "Ouvrir")
                    }.buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("À faire aujourd'hui", systemImage: "checklist").font(.headline)
                        if todayTasks.isEmpty {
                            Text("Rien de prévu. Profite, ou demande à Ola de t'ajouter un rappel.").foregroundStyle(.secondary)
                        } else {
                            ForEach(todayTasks.prefix(6)) { t in
                                HStack {
                                    Button { t.isDone = true; Reminders.cancel(t); try? context.save() } label: {
                                        Image(systemName: "circle")
                                    }
                                    Text(t.title)
                                    Spacer()
                                    if let d = t.dueDate { Text(d, style: .time).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 20))
                }
                .padding()
            }
            .navigationTitle("Aujourd'hui")
            .navigationDestination(isPresented: $showWorld) { WorldView() }
            .navigationDestination(isPresented: $showChallenge) { ChallengeView() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { services.showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Réglages")
                }
            }
            .onAppear { challenge = ChallengeStore.today(context: context, engine: services.challenges) }
        }
    }

    private func section(title: String, symbol: String, tint: Color, text: String, footer: String? = nil) -> some View {
        section(title: title, symbol: symbol, tint: tint, text: text, footer: footer) { EmptyView() }
    }

    private func section<A: View>(title: String, symbol: String, tint: Color, text: String, footer: String? = nil,
                                  @ViewBuilder accessory: () -> A) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
            HStack {
                if let footer { Text(footer).font(.footnote).foregroundStyle(.secondary) }
                Spacer()
                accessory()
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: .rect(cornerRadius: 20))
    }

    private func another(_ kind: TipKind) {
        loading = kind
        Task {
            if let tip = try? await DailyTips.generate(kind) {
                generated[kind] = tip
            } else {
                // Sans IA disponible : on passe à l'idée suivante de la bibliothèque.
                let current = generated[kind]?.id
                var offset = 1
                while let t = services.tips.tip(kind, offset: offset), t.id == current, offset < 5 { offset += 1 }
                generated[kind] = services.tips.tip(kind, offset: offset + Int.random(in: 0...20))
            }
            loading = nil
        }
    }
}
