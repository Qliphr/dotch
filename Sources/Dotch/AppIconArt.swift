import AppKit

/// Le dessin de l'icône de l'app : la mascotte blanche sur un dégradé sarcelle.
/// Partagé entre l'icône du bundle (Scripts/make-icon) et le logo des réglages.
enum AppIconArt {
    /// Dessine l'icône pleine surface dans `rect` (sans arrondi : macOS ou l'appelant découpe).
    static func draw(in rect: NSRect) {
        let s = rect.width / 1024
        NSGradient(colors: [NSColor(red: 0.18, green: 0.35, blue: 0.37, alpha: 1),
                            NSColor(red: 0.05, green: 0.09, blue: 0.11, alpha: 1)])!.draw(in: rect, angle: -65)
        Mascot.tinted(.white, size: 600 * s)
            .draw(in: NSRect(x: rect.minX + 212 * s, y: rect.minY + 190 * s, width: 600 * s, height: 600 * s))
    }

    /// L'icône avec ses coins arrondis, pour l'afficher dans l'app.
    static func rounded(size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: size * 0.225, yRadius: size * 0.225).addClip()
            draw(in: rect)
            return true
        }
    }
}
