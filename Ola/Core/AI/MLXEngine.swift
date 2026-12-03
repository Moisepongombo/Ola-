import Foundation
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

/// Le moteur de l'IA d'Ola : MLX (framework open source d'Apple pour faire tourner des modèles
/// sur la puce de l'iPhone) + un modèle open source Qwen 2.5 quantifié en 4 bits.
/// Aucun appel réseau pendant les conversations : le modèle est lu depuis le stockage de l'iPhone.
@MainActor
final class MLXEngine {
    static let shared = MLXEngine()
    private var container: MLXLMCommon.ModelContainer?
    private var loadedPath: String?

    var isLoaded: Bool { container != nil }

    /// Charge le modèle depuis son dossier local (aucun téléchargement ici).
    func load(directory: URL) async throws {
        if loadedPath == directory.path, container != nil { return }
        container = nil
        let configuration = MLXLMCommon.ModelConfiguration(directory: directory)
        container = try await #huggingFaceLoadModelContainer(configuration: configuration)
        loadedPath = directory.path
    }

    /// Libère la mémoire (appelé si iOS manque de mémoire ou si on change de modèle).
    func unload() {
        container = nil
        loadedPath = nil
    }

    func stream(instructions: String,
                prompt: String,
                temperature: Double,
                maxTokens: Int,
                onPartial: @escaping @MainActor (String) -> Void) async throws -> String {
        guard let container else { throw LocalAIError.unavailable(.notDownloaded) }
        let parameters = GenerateParameters(maxTokens: maxTokens, temperature: Float(temperature))
        let session = ChatSession(container, instructions: instructions, generateParameters: parameters)
        var text = ""
        for try await chunk in session.streamResponse(to: prompt) {
            try Task.checkCancellation()
            text += chunk
            onPartial(text)
        }
        return text
    }
}
