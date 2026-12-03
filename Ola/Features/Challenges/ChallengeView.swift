import SwiftUI
import SwiftData

struct ChallengeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @Query(sort: \ChallengeRecord.dayKey, order: .reverse) private var records: [ChallengeRecord]
    @State private var today: ChallengeRecord?
    @State private var working = false
    @State private var error: String?
    @State private var celebrate = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let today {
                        card(today)
                    }
                    stats
                    if records.count > 1 {
                        Text("Tes derniers défis").font(.headline)
                        ForEach(records.dropFirst().prefix(14)) { r in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: r.completedAt == nil ? "circle" : "checkmark.circle.fill")
                                    .foregroundStyle(r.completedAt == nil ? Color.secondary : Color.green)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.text).font(.subheadline)
                                    Text("\(r.category) · \(r.dayKey)").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Défi du jour")
            .onAppear { today = ChallengeStore.today(context: context, engine: services.challenges) }
            .sensoryFeedback(.success, trigger: celebrate)
        }
    }

    private func card(_ r: ChallengeRecord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(r.category.uppercased()).font(.caption.weight(.bold)).foregroundStyle(.white.opacity(0.85))
            Text(r.text).font(.title2.weight(.semibold)).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            if let error { Text(error).font(.footnote).foregroundStyle(.white.opacity(0.9)) }
            if r.completedAt != nil {
                Label("Défi réussi ! +10 points", systemImage: "party.popper.fill")
                    .font(.headline).foregroundStyle(.white)
            } else {
                HStack {
                    Button {
                        withAnimation(.spring) { ChallengeStore.complete(r, context: context) }
                        celebrate.toggle()
                    } label: {
                        Label("Je l'ai fait", systemImage: "checkmark").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.orange)

                    Menu {
                        Button("Un autre défi", systemImage: "shuffle") {
                            withAnimation { ChallengeStore.reroll(r, context: context, engine: services.challenges) }
                        }
                        Button("Un défi inventé par Ola", systemImage: "sparkles") { surprise(r) }
                    } label: {
                        Label("Changer", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(.bordered).tint(.white)
                    .disabled(r.rerolls >= 2 || working)
                }
                if r.rerolls >= 2 {
                    Text("Tu as déjà changé 2 fois aujourd'hui. Celui-là, tu le tentes 😉")
                        .font(.footnote).foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: 24))
        .overlay { if working { ProgressView().tint(.white) } }
    }

    private var stats: some View {
        HStack(spacing: 12) {
            statBox(value: "\(ChallengeEngine.streak(records: records))", label: "jours d'affilée", symbol: "flame.fill")
            statBox(value: "\(AppSettings.challengePoints)", label: "points", symbol: "star.fill")
            statBox(value: "\(records.filter { $0.completedAt != nil }.count)", label: "défis réussis", symbol: "trophy.fill")
        }
    }

    private func statBox(value: String, label: String, symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(.orange)
            Text(value).font(.title3.weight(.bold))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
    }

    private func surprise(_ r: ChallengeRecord) {
        working = true; error = nil
        Task {
            do { try await ChallengeStore.surprise(r, context: context) }
            catch { self.error = (error as? LocalizedError)?.errorDescription ?? "Ola n'a pas pu inventer de défi." }
            working = false
        }
    }
}
