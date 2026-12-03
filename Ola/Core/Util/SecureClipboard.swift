import UIKit
import UniformTypeIdentifiers

/// Copie un texte sans l'envoyer au Mac ou à l'iPad (pas de presse-papiers universel)
/// et l'efface automatiquement après 2 minutes.
enum SecureClipboard {
    static func copy(_ text: String) {
        UIPasteboard.general.setItems(
            [[UTType.plainText.identifier: text]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)]
        )
    }
}

enum ImageTools {
    /// Réduit une image pour l'IA et le stockage (côté le plus long = maxSide).
    static func downscale(_ image: UIImage, maxSide: CGFloat = 1024) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// JPEG sans métadonnées (le rendu ci-dessus supprime la position GPS et les données EXIF).
    static func cleanJPEG(_ image: UIImage, maxSide: CGFloat = 1024) -> Data? {
        downscale(image, maxSide: maxSide).jpegData(compressionQuality: 0.72)
    }
}
