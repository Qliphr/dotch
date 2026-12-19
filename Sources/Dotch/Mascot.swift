import AppKit

/// La mascotte de Dotch, dessinée en code (pas d'image à embarquer).
/// Géométrie sur une grille de 18 × 18 ; les yeux sont découpés (transparents).
enum Mascot {
    /// Image « template » : macOS la peint en noir ou en blanc selon le contexte.
    static func template(size: CGFloat = 18) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            draw(in: rect)
            return true
        }
        img.isTemplate = true
        return img
    }

    /// La mascotte dans une couleur donnée (pour l'icône de l'app).
    static func tinted(_ color: NSColor, size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    private static func draw(in rect: NSRect) {
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: rect.minX, yBy: rect.minY)
        t.scale(by: rect.width / 18)
        t.concat()
        NSColor.black.setFill()
        // La tête en nuage : trois lobes + le corps.
        for (x, y, r) in [(9.0, 12.4, 4.3), (5.0, 9.4, 3.9), (13.0, 9.4, 3.9)] as [(CGFloat, CGFloat, CGFloat)] {
            NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
        }
        NSBezierPath(roundedRect: NSRect(x: 5.0, y: 3.6, width: 8.0, height: 8.0), xRadius: 3.2, yRadius: 3.2).fill()
        // Le petit trait en dessous.
        NSBezierPath(roundedRect: NSRect(x: 6.6, y: 0.6, width: 4.8, height: 1.5), xRadius: 0.75, yRadius: 0.75).fill()
        // Les yeux : découpés.
        ctx.compositingOperation = .clear
        for x in [7.0, 9.8] as [CGFloat] {
            NSBezierPath(roundedRect: NSRect(x: x, y: 7.4, width: 1.6, height: 4.0), xRadius: 0.8, yRadius: 0.8).fill()
        }
        ctx.restoreGraphicsState()
    }
}
