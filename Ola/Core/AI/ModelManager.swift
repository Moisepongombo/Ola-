import Foundation
import Observation
import UIKit

/// Les deux tailles du cerveau d'Ola (modèles open source gratuits, licence Apache 2.0).
enum OfflineModel: String, CaseIterable, Identifiable {
    case light = "mlx-community/Qwen2.5-0.5B-Instruct-4bit"
    case standard = "mlx-community/Qwen2.5-1.5B-Instruct-4bit"

    var id: String { rawValue }
    var title: String { self == .light ? "Léger (≈ 300 Mo)" : "Standard (≈ 900 Mo)" }
    var detail: String {
        self == .light
            ? "Pour les iPhone avec peu de mémoire (iPhone XR, 11, SE). Plus rapide, un peu moins fin."
            : "Recommandé pour les iPhone 12 et plus récents. Réponses plus intelligentes."
    }
    var folderName: String { rawValue.replacingOccurrences(of: "/", with: "__") }

    /// Choix automatique selon la mémoire de l'iPhone.
    static var recommended: OfflineModel {
        ProcessInfo.processInfo.physicalMemory >= 5_500_000_000 ? .standard : .light
    }
}

/// Télécharge (une seule fois) puis charge le modèle. Seul moment où l'app contacte Internet
/// pour l'IA : le téléchargement des fichiers publics du modèle sur huggingface.co.
@MainActor
@Observable
final class ModelManager {
    static let shared = ModelManager()

    private(set) var status: ModelStatus = .notDownloaded
    var selected: OfflineModel {
        get { OfflineModel(rawValue: UserDefaults.standard.string(forKey: "offlineModel") ?? "") ?? .recommended }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "offlineModel"); refresh() }
    }

    private let allowedHost = "huggingface.co"
    private var memoryObserver: NSObjectProtocol?

    init() {
        refresh()
        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in
                MLXEngine.shared.unload()
                ModelManager.shared.refresh()
            }
        }
    }

    static func modelsDirectory() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        return base.appendingPathComponent("Modeles", isDirectory: true)
    }

    func directory(for model: OfflineModel) throws -> URL {
        try Self.modelsDirectory().appendingPathComponent(model.folderName, isDirectory: true)
    }

    func isDownloaded(_ model: OfflineModel) -> Bool {
        guard let dir = try? directory(for: model) else { return false }
        return FileManager.default.fileExists(atPath: dir.appendingPathComponent(".complet").path)
    }

    func refresh() {
        if case .downloading = status { return }
        status = isDownloaded(selected) ? .ready : .notDownloaded
    }

    /// Charge le modèle en mémoire avant une réponse.
    func ensureLoaded() async throws {
        guard isDownloaded(selected) else { throw LocalAIError.unavailable(.notDownloaded) }
        if MLXEngine.shared.isLoaded { return }
        status = .loading
        do {
            try await MLXEngine.shared.load(directory: try directory(for: selected))
            status = .ready
        } catch {
            status = .failed("Impossible de charger le cerveau d'Ola. Supprime-le et retélécharge-le dans Réglages.")
            throw LocalAIError.from(error)
        }
    }

    // MARK: Téléchargement

    private struct HubModel: Decodable {
        struct Sibling: Decodable { let rfilename: String }
        let siblings: [Sibling]
    }

    func download(_ model: OfflineModel) async {
        if case .downloading = status { return }
        status = .downloading(0)
        do {
            let dir = try directory(for: model)
            let fm = FileManager.default
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            var mutableDir = dir; try mutableDir.setResourceValues(values)

            // 1. Liste des fichiers du modèle (API publique de Hugging Face).
            guard let listURL = URL(string: "https://\(allowedHost)/api/models/\(model.rawValue)") else { throw URLError(.badURL) }
            let (listData, _) = try await URLSession.shared.data(from: listURL)
            let files = try JSONDecoder().decode(HubModel.self, from: listData).siblings.map(\.rfilename)
                .filter { f in
                    !f.contains("..") && !f.hasPrefix("/")
                    && [".json", ".safetensors", ".txt", ".model", ".jinja"].contains { f.hasSuffix($0) }
                }
            guard files.contains(where: { $0.hasSuffix(".safetensors") }) else { throw URLError(.cannotParseResponse) }

            // 2. Téléchargement fichier par fichier, avec progression.
            for (i, file) in files.enumerated() {
                guard let url = URL(string: "https://\(allowedHost)/\(model.rawValue)/resolve/main/\(file)"),
                      url.host == allowedHost else { continue }
                let (tmp, response) = try await URLSession.shared.download(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                let dest = dir.appendingPathComponent(file)
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                try fm.moveItem(at: tmp, to: dest)
                status = .downloading(Double(i + 1) / Double(files.count))
            }
            try Data().write(to: dir.appendingPathComponent(".complet"))
            status = .ready
            if model != selected { selected = model }
            MLXEngine.shared.unload()
        } catch {
            status = .failed("Le téléchargement a échoué. Vérifie ta connexion Wi-Fi et réessaie.")
        }
    }

    func delete(_ model: OfflineModel) {
        MLXEngine.shared.unload()
        if let dir = try? directory(for: model) { try? FileManager.default.removeItem(at: dir) }
        status = .notDownloaded
        refresh()
    }
}
