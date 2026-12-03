import Foundation
import UIKit
import Vision

/// « Les yeux » d'Ola : analyse une image sur l'iPhone avec le framework Vision (aucun envoi).
/// - le texte (captures de conversation, bio, légende),
/// - les visages (seulement leur nombre),
/// - les objets et le décor (classification),
/// - les couleurs dominantes.
/// Le résultat est un texte que l'IA d'Ola peut lire.
enum ImageReader {
    static func describe(_ image: UIImage) async -> String {
        guard let cg = image.cgImage else { return "" }
        return await Task.detached(priority: .userInitiated) { () -> String in
            var parts: [String] = []

            // 1. Texte (OCR) en français et en anglais, ligne par ligne, avec la position gauche/droite
            //    pour distinguer les bulles de l'utilisateur (à droite) de celles de l'autre (à gauche).
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.recognitionLanguages = ["fr-FR", "en-US"]
            text.usesLanguageCorrection = true
            let faces = VNDetectFaceRectanglesRequest()
            let classify = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            try? handler.perform([text, faces, classify])

            let lines = (text.results ?? [])
                .compactMap { obs -> (String, CGRect)? in
                    guard let s = obs.topCandidates(1).first?.string else { return nil }
                    return (s, obs.boundingBox)
                }
                .sorted { $0.1.maxY > $1.1.maxY }   // de haut en bas
            if !lines.isEmpty {
                let formatted = lines.prefix(60).map { s, box -> String in
                    let side = box.midX > 0.55 ? "DROITE (lui)" : box.midX < 0.45 ? "GAUCHE (l'autre)" : "CENTRE"
                    return "[\(side)] \(s)"
                }
                parts.append("TEXTE LU (de haut en bas) :\n" + formatted.joined(separator: "\n"))
            }

            let faceCount = faces.results?.count ?? 0
            if faceCount > 0 { parts.append("VISAGES : \(faceCount) personne(s) visible(s).") }

            let labels = (classify.results ?? [])
                .filter { $0.confidence > 0.25 }
                .prefix(8)
                .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }
            if !labels.isEmpty { parts.append("SCÈNE ET OBJETS (en anglais) : " + labels.joined(separator: ", ")) }

            if let colors = ImageReader.dominantColors(cg) { parts.append("COULEURS DOMINANTES : " + colors) }
            return parts.joined(separator: "\n")
        }.value
    }

    /// Couleurs dominantes approximatives (sur une image réduite à 24×24).
    private static func dominantColors(_ cg: CGImage) -> String? {
        let w = 24, h = 24
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var counts: [String: Int] = [:]
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let name = colorName(r: Double(pixels[i]) / 255, g: Double(pixels[i + 1]) / 255, b: Double(pixels[i + 2]) / 255)
            counts[name, default: 0] += 1
        }
        return counts.sorted { $0.value > $1.value }.prefix(3).map(\.key).joined(separator: ", ")
    }

    static func colorName(r: Double, g: Double, b: Double) -> String {
        let mx = max(r, g, b), mn = min(r, g, b)
        if mx < 0.18 { return "noir" }
        if mn > 0.85 { return "blanc" }
        if mx - mn < 0.1 { return mx > 0.6 ? "gris clair" : "gris" }
        if r >= g && r >= b { return g > 0.6 * r && b < 0.5 * r ? (g > 0.85 * r ? "jaune" : "orange") : (b > 0.7 * r ? "rose" : "rouge") }
        if g >= r && g >= b { return b > 0.8 * g ? "turquoise" : "vert" }
        return r > 0.7 * b ? "violet" : "bleu"
    }
}
