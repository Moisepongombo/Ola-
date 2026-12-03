import SwiftUI
import SwiftData
import UserNotifications

@main
struct OlaApp: App {
    @State private var lock = AppLock()
    @State private var services = AppServices()
    private let container: SwiftData.ModelContainer?
    private let storageError: String?

    init() {
        do {
            container = try Persistence.makeContainer()
            storageError = nil
        } catch {
            container = nil
            storageError = error.localizedDescription
        }
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                RootView()
                    .environment(lock)
                    .environment(services)
                    .modelContainer(container)
                    .task {
                        #if DEBUG
                        if DemoMode.isOn { DemoMode.seedIfNeeded(context: container.mainContext); return }
                        #endif
                        await services.rescheduleAll()
                    }
            } else {
                // Pas de crash : un message clair si le stockage chiffré est inaccessible.
                ContentUnavailableView("Stockage indisponible",
                                       systemImage: "externaldrive.badge.exclamationmark",
                                       description: Text("Déverrouille ton iPhone puis rouvre Ola.\n\(storageError ?? "")"))
            }
        }
    }
}
