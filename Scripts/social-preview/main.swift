// Génère docs/social-preview.png (1280×640), l'aperçu GitHub / réseaux sociaux.
// swiftc Scripts/social-preview/main.swift Sources/Dotch/{Mascot,AppIconArt,Blob,Localization}.swift
import AppKit

let W = 1280, H = 640
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let full = NSRect(x: 0, y: 0, width: W, height: H)

// Fond : le dégradé sarcelle de l'icône, assombri.
NSGradient(colors: [NSColor(red: 0.10, green: 0.20, blue: 0.22, alpha: 1),
                    NSColor(red: 0.03, green: 0.05, blue: 0.06, alpha: 1)])!.draw(in: full, angle: -30)

// Le point au bord droit, avec ses yeux.
let cy: CGFloat = 320, w: CGFloat = 54, h: CGFloat = 190
NSColor.black.setFill()
NSBezierPath(cgPath: Blob.path(maxX: CGFloat(W), top: cy - h / 2, width: w, height: h, radius: 40, fillet: 30)).fill()
NSColor.white.setFill()
for dx in [-12.0, 3.0] as [CGFloat] {
    NSBezierPath(roundedRect: NSRect(x: CGFloat(W) - w / 2 + dx, y: cy - 17, width: 9, height: 34), xRadius: 4.5, yRadius: 4.5).fill()
}

// Icône + titre + accroche.
AppIconArt.rounded(size: 200).draw(in: NSRect(x: 110, y: 220, width: 200, height: 200))
let title: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 96, weight: .bold), .foregroundColor: NSColor.white]
("Dotch" as NSString).draw(at: NSPoint(x: 360, y: 318), withAttributes: title)
let para = NSMutableParagraphStyle(); para.lineSpacing = 6
let sub: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 34, weight: .medium),
                                          .foregroundColor: NSColor.white.withAlphaComponent(0.72), .paragraphStyle: para]
("Catch your ideas while you code.\nA notch on your Mac's screen edge." as NSString)
    .draw(in: NSRect(x: 362, y: 200, width: 800, height: 110), withAttributes: sub)
let tag: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedSystemFont(ofSize: 22, weight: .medium),
                                          .foregroundColor: NSColor.white.withAlphaComponent(0.45)]
("Plain Markdown · Works with Claude Code · Open source" as NSString).draw(at: NSPoint(x: 362, y: 150), withAttributes: tag)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
