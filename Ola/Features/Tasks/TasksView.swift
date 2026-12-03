import SwiftUI
import SwiftData

/// Tâches et rappels du quotidien, avec notifications locales.
struct TasksView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt, order: .reverse) private var tasks: [TaskItem]
    @State private var adding = false

    private var open: [TaskItem] { tasks.filter { !$0.isDone }.sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) } }
    private var done: [TaskItem] { tasks.filter(\.isDone) }

    var body: some View {
        NavigationStack {
            List {
                if open.isEmpty {
                    ContentUnavailableView("Rien à faire", systemImage: "checkmark.seal",
                                           description: Text("Ajoute une tâche ici, ou dis à Ola « rappelle-moi de… »."))
                }
                Section {
                    ForEach(open) { row($0) }
                        .onDelete { $0.map { open[$0] }.forEach(remove) }
                }
                if !done.isEmpty {
                    Section("Terminées") {
                        ForEach(done.prefix(30)) { row($0) }
                            .onDelete { $0.map { done[$0] }.forEach(remove) }
                    }
                }
            }
            .navigationTitle("Tâches")
            .toolbar { Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Nouvelle tâche") }
            .sheet(isPresented: $adding) { TaskEditor() }
        }
    }

    private func row(_ t: TaskItem) -> some View {
        HStack {
            Button {
                t.isDone.toggle()
                if t.isDone { Reminders.cancel(t) } else { Task { await Reminders.schedule(t) } }
                try? context.save()
            } label: {
                Image(systemName: t.isDone ? "checkmark.circle.fill" : "circle").font(.title3)
                    .foregroundStyle(t.isDone ? .green : .secondary)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.title).strikethrough(t.isDone)
                if let d = t.dueDate {
                    Text(t.repeatsDaily ? "Chaque jour à \(d.formatted(date: .omitted, time: .shortened))"
                                        : d.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func remove(_ t: TaskItem) {
        Reminders.cancel(t)
        context.delete(t)
        try? context.save()
    }
}

struct TaskEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var hasReminder = true
    @State private var date = Date().addingTimeInterval(3600)
    @State private var daily = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Ex. : Appeler maman", text: $title)
                Toggle("Me le rappeler", isOn: $hasReminder)
                if hasReminder {
                    DatePicker("Quand", selection: $date, in: Date()...)
                    Toggle("Tous les jours à cette heure", isOn: $daily)
                }
            }
            .navigationTitle("Nouvelle tâche")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        let t = TaskItem(title: String(title.prefix(120)), dueDate: hasReminder ? date : nil, repeatsDaily: hasReminder && daily)
                        context.insert(t)
                        try? context.save()
                        Task { await Reminders.schedule(t) }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
