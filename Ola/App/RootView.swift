import SwiftUI

struct RootView: View {
    @Environment(AppLock.self) private var lock
    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var phase
    @State private var showSettings = false

    var body: some View {
        @Bindable var services = services
        ZStack {
            TabView(selection: $services.selectedTab) {
                withSettings(TodayView())
                    .tabItem { Label("Aujourd'hui", systemImage: "sun.max.fill") }.tag(AppTab.today)
                ChatListView()
                    .tabItem { Label("Discuter", systemImage: "bubble.left.and.bubble.right.fill") }.tag(AppTab.chat)
                JournalView()
                    .tabItem { Label("Journal", systemImage: "book.closed.fill") }.tag(AppTab.journal)
                GamesView()
                    .tabItem { Label("Jeux", systemImage: "gamecontroller.fill") }.tag(AppTab.games)
                TasksView()
                    .tabItem { Label("Tâches", systemImage: "checklist") }.tag(AppTab.tasks)
            }
            .sheet(isPresented: $showSettings) { SettingsView() }

            // Écran flouté dans le sélecteur d'apps : personne ne voit tes conversations.
            if phase != .active && !lock.isLocked {
                Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                    .overlay { Image(systemName: "lock.shield.fill").font(.system(size: 48)).foregroundStyle(.secondary) }
            }
            if lock.isLocked { LockScreen() }
        }
        .onChange(of: phase) { _, newPhase in
            switch newPhase {
            case .background: lock.lock()
            case .active:
                services.refreshStatus()
                if !DemoMode.isOn { Task { await services.rescheduleAll() } }
                if lock.isLocked { Task { await lock.unlock() } }
            default: break
            }
        }
        .task {
            if DemoMode.has("-settings") { showSettings = true }
            if lock.isLocked { await lock.unlock() }
        }
    }

    private func withSettings(_ view: some View) -> some View {
        view.overlay(alignment: .topTrailing) {
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill").font(.title3).padding(10)
                    .background(.ultraThinMaterial, in: .circle)
            }
            .padding(.trailing, 16).padding(.top, 6)
            .accessibilityLabel("Réglages")
        }
    }
}

struct LockScreen: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            LinearGradient(colors: [.indigo, .purple], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "sparkles").font(.system(size: 56)).foregroundStyle(.white)
                Text("Ola").font(.largeTitle.weight(.bold)).foregroundStyle(.white)
                Text("Ton espace privé").foregroundStyle(.white.opacity(0.85))
                if let m = lock.message { Text(m).font(.footnote).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal) }
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Label("Déverrouiller", systemImage: "faceid").font(.headline).padding(.horizontal, 22).padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.indigo)
            }
        }
    }
}
