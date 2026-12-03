import Foundation
import SwiftData

/// Base de données locale, chiffrée par iOS et jamais sauvegardée dans iCloud.
///
/// - Protection `.complete` : les fichiers sont illisibles dès que l'iPhone est verrouillé.
/// - Exclusion de la sauvegarde : les données ne quittent jamais le téléphone
///   (contrepartie : si tu perds ou réinitialises l'iPhone, elles sont perdues).
/// - Aucune synchronisation CloudKit.
enum Persistence {
    static let folderName = "Coffre"

    static func storeDirectory() throws -> URL {
        let fm = FileManager.default
        let base = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return base.appendingPathComponent(folderName, isDirectory: true)
    }

    static func makeContainer() throws -> SwiftData.ModelContainer {
        let fm = FileManager.default
        var dir = try storeDirectory()
        if !fm.fileExists(atPath: dir.path) {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true,
                                   attributes: [.protectionKey: FileProtectionType.complete])
        }
        try harden(directory: &dir)

        let schema = Schema(AppSchema.models)
        let config = SwiftData.ModelConfiguration("Ola", schema: schema,
                                        url: dir.appendingPathComponent("ola.store"),
                                        allowsSave: true,
                                        cloudKitDatabase: .none)
        let container = try SwiftData.ModelContainer(for: schema, configurations: [config])
        // SQLite crée ses fichiers -wal et -shm après l'ouverture : on les protège aussi.
        try harden(directory: &dir)
        return container
    }

    /// Applique la protection maximale et l'exclusion de sauvegarde au dossier et à tout son contenu.
    static func harden(directory dir: inout URL) throws {
        let fm = FileManager.default
        try fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: dir.path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try dir.setResourceValues(values)
        let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for var file in files {
            try? fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: file.path)
            try? file.setResourceValues(values)
        }
    }

    /// Efface toutes les données de l'app (bouton « Tout effacer »).
    @MainActor
    static func wipeAll(context: ModelContext) throws {
        try context.delete(model: ChatMessage.self)
        try context.delete(model: Conversation.self)
        try context.delete(model: JournalEntry.self)
        try context.delete(model: TaskItem.self)
        try context.delete(model: ChallengeRecord.self)
        try context.delete(model: MemoryItem.self)
        try context.delete(model: Briefing.self)
        try context.save()
    }
}
