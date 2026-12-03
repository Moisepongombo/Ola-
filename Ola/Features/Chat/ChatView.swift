import SwiftUI
import SwiftData
import PhotosUI

struct ChatView: View {
    let conversation: Conversation
    @Environment(\.modelContext) private var context
    @Environment(AppServices.self) private var services
    @State private var vm: ChatViewModel?
    @State private var input = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var attached: UIImage?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if let vm { thread(vm) } else { Spacer() }
            composer
        }
        .navigationTitle(conversation.mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(conversation.mode.title).font(.headline)
                    Text(services.modelStatus.isReady ? "IA locale · hors ligne"
                         : services.modelStatus == .notDownloaded ? "Cerveau à télécharger (Réglages)" : services.modelStatus.explanation)
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .onAppear {
            if vm == nil { vm = ChatViewModel(conversation: conversation, context: context, services: services) }
            if let starter = services.pendingStarters.removeValue(forKey: conversation.id) { vm?.send(text: starter, image: nil) }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                    attached = img
                }
                pickerItem = nil
            }
        }
    }

    // MARK: Fil de discussion

    private func thread(_ vm: ChatViewModel) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    if vm.messages.isEmpty && !vm.isBusy { emptyState(vm) }
                    ForEach(vm.messages) { m in
                        if m.role == .user { userBubble(m) } else { AssistantMessageView(raw: m.text, vm: vm, message: m, isLast: m.id == vm.messages.last?.id) }
                    }
                    if vm.isBusy {
                        if let s = vm.streaming, !s.isEmpty {
                            AssistantMessageView(raw: s, vm: vm, message: nil, isLast: false)
                        } else {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text(vm.statusLine ?? "Réfléchit…").foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let e = vm.errorMessage {
                        Label(e, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(.red)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: vm.streaming) { _, _ in proxy.scrollTo("bottom", anchor: .bottom) }
            .onChange(of: vm.messages.count) { _, _ in withAnimation { proxy.scrollTo("bottom", anchor: .bottom) } }
            .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }

    private func emptyState(_ vm: ChatViewModel) -> some View {
        let ideas: [String] = conversation.mode == .rebond
            ? ["Une fille me plaît, je fais comment ?", "Elle répond froidement", "Analyse son profil", "J'ai un rendez-vous ce week-end"]
            : ["Raconte-moi un fait fou sur l'Afrique", "Propose-moi un hobby", "Jouons à un jeu", "Aide-moi à organiser ma journée"]
        return VStack(alignment: .leading, spacing: 14) {
            Text(conversation.mode == .rebond ? "Qu'est-ce qui se passe ?" : "De quoi on parle ?")
                .font(.title.weight(.bold))
            ForEach(ideas, id: \.self) { idea in
                Button { vm.send(text: idea, image: nil) } label: {
                    Text(idea).frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 40)
    }

    private func userBubble(_ m: ChatMessage) -> some View {
        HStack {
            Spacer(minLength: 50)
            VStack(alignment: .trailing, spacing: 6) {
                if let data = m.imageData, let img = UIImage(data: data) {
                    Image(uiImage: img).resizable().scaledToFit()
                        .frame(maxWidth: 200, maxHeight: 260).clipShape(.rect(cornerRadius: 14))
                }
                if !m.text.isEmpty {
                    Text(m.text).padding(.horizontal, 14).padding(.vertical, 10)
                        .background(.quaternary, in: .rect(cornerRadius: 20))
                        .textSelection(.enabled)
                }
            }
        }
    }

    // MARK: Zone d'écriture

    private var composer: some View {
        VStack(spacing: 6) {
            if let attached {
                HStack {
                    Image(uiImage: attached).resizable().scaledToFill().frame(width: 52, height: 66).clipShape(.rect(cornerRadius: 10))
                    Button("Retirer") { self.attached = nil }.font(.footnote)
                    Spacer()
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Image(systemName: "plus").font(.title3).frame(width: 38, height: 38)
                        .background(.quaternary, in: .circle)
                }
                .accessibilityLabel("Ajouter une photo ou une capture")
                TextField(conversation.mode == .rebond ? "Raconte ou envoie une capture…" : "Écris à Ola…", text: $input, axis: .vertical)
                    .lineLimit(1...6)
                    .focused($focused)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 20))
                Button {
                    if vm?.isBusy == true { vm?.stop() } else { sendNow() }
                } label: {
                    Image(systemName: vm?.isBusy == true ? "stop.fill" : "arrow.up")
                        .font(.headline).foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(canSend || vm?.isBusy == true ? Color.indigo : Color.gray.opacity(0.4), in: .circle)
                }
                .disabled(!canSend && vm?.isBusy != true)
                .accessibilityLabel(vm?.isBusy == true ? "Arrêter" : "Envoyer")
            }
            Text("L'IA peut se tromper. Tout reste dans ton iPhone.").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 6)
        .background(.bar)
    }

    private var canSend: Bool { !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attached != nil }

    private func sendNow() {
        guard canSend else { return }
        vm?.send(text: input, image: attached)
        input = ""; attached = nil
    }
}

/// Une réponse de l'IA : texte (Markdown) + cartes de messages à copier, avec 👍 / 👎.
struct AssistantMessageView: View {
    let raw: String
    let vm: ChatViewModel
    let message: ChatMessage?
    let isLast: Bool
    @State private var copied = false
    @State private var refresh = 0

    var body: some View {
        let parsed = ReplyParser.parse(raw)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(parsed.segments.enumerated()), id: \.offset) { _, seg in
                switch seg {
                case .text(let t):
                    Text(markdown(t)).textSelection(.enabled)
                case .message(let text, let style, let meca):
                    card(text: text, style: style, meca: meca)
                }
            }
            if let message {
                HStack(spacing: 14) {
                    if message.updatedMemory {
                        Label("Mémoire mise à jour", systemImage: "brain").font(.caption2).foregroundStyle(.green)
                    }
                    Spacer()
                    Button { SecureClipboard.copy(parsed.plainText); flash() } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    }.accessibilityLabel("Copier la réponse")
                    if isLast {
                        Button { vm.regenerate() } label: { Image(systemName: "arrow.clockwise") }
                            .accessibilityLabel("Régénérer")
                    }
                }
                .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card(text: String, style: String, meca: String) -> some View {
        let state = message == nil ? nil : vm.voteState(for: text)
        return VStack(alignment: .leading, spacing: 6) {
            if !style.isEmpty || !meca.isEmpty {
                Text([style, meca].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption.weight(.semibold)).foregroundStyle(.pink)
            }
            Text(text).font(.body.weight(.medium)).textSelection(.enabled)
            if message != nil {
                HStack(spacing: 16) {
                    Button { SecureClipboard.copy(text) } label: { Label("Copier", systemImage: "doc.on.doc") }
                    Button { vm.vote(message: text, good: true, situation: situation); refresh += 1 } label: {
                        Image(systemName: state == true ? "hand.thumbsup.fill" : "hand.thumbsup")
                    }.accessibilityLabel("Bonne")
                    Button { vm.vote(message: text, good: false, situation: situation); refresh += 1 } label: {
                        Image(systemName: state == false ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                    }.accessibilityLabel("Bof")
                }
                .font(.footnote).foregroundStyle(.secondary)
                .id(refresh)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.pink.opacity(0.08), in: .rect(cornerRadius: 14))
        .overlay(alignment: .leading) { Rectangle().fill(.pink).frame(width: 3).clipShape(.rect(cornerRadius: 2)) }
    }

    private var situation: String {
        guard let message, let conv = message.conversation else { return "" }
        let msgs = conv.sortedMessages
        guard let i = msgs.firstIndex(where: { $0.id == message.id }), i > 0 else { return "" }
        let prev = msgs[i - 1]
        return TextTools.truncate(prev.transcription ?? prev.text, to: 120)
    }

    private func markdown(_ t: String) -> AttributedString {
        // Les listes « - » ou « * » deviennent de vraies puces.
        let bulleted = t.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let s = String(line)
            let trimmed = s.drop { $0 == " " }
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") { return "•  " + trimmed.dropFirst(2) }
            return s
        }.joined(separator: "\n")
        return (try? AttributedString(markdown: bulleted.trimmingCharacters(in: .whitespacesAndNewlines),
                               options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(bulleted)
    }

    private func flash() {
        copied = true
        Task { try? await Task.sleep(for: .seconds(1.2)); copied = false }
    }
}
