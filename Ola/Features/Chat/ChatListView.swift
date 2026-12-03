import SwiftUI
import SwiftData

/// Liste des conversations, comme ChatGPT : nouvelle conversation, historique, suppression.
struct ChatListView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @State private var path: [Conversation] = []
    @State private var search = ""

    private var filtered: [Conversation] {
        let list = conversations.filter { !$0.messages.isEmpty }
        guard !search.isEmpty else { return list }
        return list.filter { c in
            c.title.localizedCaseInsensitiveContains(search)
            || c.messages.contains { $0.text.localizedCaseInsensitiveContains(search) }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    ForEach(ChatMode.allCases) { mode in
                        Button { start(mode) } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text("Nouvelle conversation avec \(mode.title)").font(.body.weight(.semibold))
                                    Text(mode.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: { Image(systemName: mode.symbol) }
                        }
                    }
                }
                Section(filtered.isEmpty ? "" : "Historique") {
                    ForEach(filtered) { c in
                        NavigationLink(value: c) {
                            HStack {
                                Image(systemName: c.mode.symbol).foregroundStyle(c.mode == .rebond ? .pink : .indigo)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.title).lineLimit(1)
                                    Text(c.updatedAt, format: .relative(presentation: .named))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { idx in
                        idx.map { filtered[$0] }.forEach(context.delete)
                        try? context.save()
                    }
                }
            }
            .searchable(text: $search, prompt: "Rechercher dans tes conversations")
            .navigationTitle("Discuter")
            .navigationDestination(for: Conversation.self) { ChatView(conversation: $0) }
            .onAppear {
                cleanEmpty(); consumePending()
                if let m = DemoMode.argument(after: "-open"), path.isEmpty,
                   let c = conversations.first(where: { $0.mode.rawValue == m && !$0.messages.isEmpty }) { path = [c] }
            }
            .onChange(of: services.selectedTab) { _, _ in consumePending() }
        }
    }

    private func start(_ mode: ChatMode, starter: String? = nil) {
        let c = Conversation(mode: mode)
        context.insert(c)
        try? context.save()
        path = [c]
        if let starter { services.pendingStarters[c.id] = starter }
    }

    /// Supprime les conversations ouvertes mais jamais utilisées.
    private func cleanEmpty() {
        for c in conversations where c.messages.isEmpty && !path.contains(c) { context.delete(c) }
        try? context.save()
    }

    /// Ouverture depuis le journal ou les jeux.
    private func consumePending() {
        guard let p = services.pendingChat else { return }
        services.pendingChat = nil
        start(p.mode, starter: p.starter)
    }
}
