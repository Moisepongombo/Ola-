import Foundation
import LocalAuthentication
import Observation

/// Verrou de l'app : Face ID (ou le code de l'iPhone) à chaque ouverture.
@MainActor
@Observable
final class AppLock {
    var isLocked: Bool
    var message: String?
    private(set) var isAuthenticating = false

    init() {
        isLocked = DemoMode.isOn ? DemoMode.has("-locked") : AppSettings.lockEnabled
    }

    /// Verrouille dès que l'app passe en arrière-plan.
    func lock() {
        guard AppSettings.lockEnabled, !DemoMode.isOn else { return }
        isLocked = true
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = "Annuler"
        var error: NSError?
        // .deviceOwnerAuthentication = Face ID, avec le code de l'iPhone en secours.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            message = "Active un code sur ton iPhone (Réglages > Face ID et code) pour protéger Ola."
            return
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                      localizedReason: "Ouvrir Ola")
            if ok { isLocked = false; message = nil }
        } catch {
            message = "Déverrouillage annulé. Réessaie quand tu veux."
        }
    }
}
