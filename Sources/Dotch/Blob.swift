import SwiftUI

/// La forme « encoche » collée au bord droit de l'écran.
/// Le point et le panneau sont la même forme, à deux tailles : c'est ce qui permet le morphing.
enum Blob {
    /// Réglage « Taille du point » (0.8 / 1 / 1.3).
    static var scale: CGFloat {
        let s = UserDefaults.standard.double(forKey: "dotScale")
        return s > 0 ? CGFloat(s) : 1
    }

    // Le point au repos / au survol
    static var dot: CGSize { CGSize(width: 13 * scale, height: 46 * scale) }
    static var dotHover: CGSize { CGSize(width: 18 * scale, height: 56 * scale) }
    static var dotRadius: CGFloat { 10 * scale }
    static var dotHoverRadius: CGFloat { 12 * scale }
    static var dotFillet: CGFloat { 7 * scale }
    static var dotHoverFillet: CGFloat { 8 * scale }
    static var pip: CGFloat { 7 * scale }
    static var pipHover: CGFloat { 8 * scale }

    // Les yeux de la mascotte, au survol
    static var eyeWidth: CGFloat { 2.4 * scale }
    static var eyeHeight: CGFloat { 8 * scale }
    static var eyeGap: CGFloat { 2.8 * scale }

    // Le panneau ouvert
    static let panelWidth: CGFloat = 380
    static let panelRadius: CGFloat = 26
    static let panelFillet: CGFloat = 18

    /// Marge transparente autour du panneau : ombre, raccords concaves,
    /// et place pour que le rebond de l'ouverture ne soit jamais coupé.
    static let margin: CGFloat = 70

    /// Bord droit plat collé à l'écran, coins gauches arrondis,
    /// raccords concaves en haut et en bas là où la forme rejoint le bord.
    static func path(maxX: CGFloat, top: CGFloat, width w: CGFloat, height h: CGFloat,
                     radius: CGFloat, fillet: CGFloat) -> CGPath {
        let f = max(0, min(fillet, w * 0.4))
        let r = max(0, min(radius, h / 2, w - f))
        let left = maxX - w
        let bottom = top + h
        let p = CGMutablePath()
        p.move(to: CGPoint(x: maxX, y: top - f))
        p.addQuadCurve(to: CGPoint(x: maxX - f, y: top), control: CGPoint(x: maxX, y: top))
        p.addLine(to: CGPoint(x: left + r, y: top))
        p.addArc(tangent1End: CGPoint(x: left, y: top), tangent2End: CGPoint(x: left, y: top + r), radius: r)
        p.addLine(to: CGPoint(x: left, y: bottom - r))
        p.addArc(tangent1End: CGPoint(x: left, y: bottom), tangent2End: CGPoint(x: left + r, y: bottom), radius: r)
        p.addLine(to: CGPoint(x: maxX - f, y: bottom))
        p.addQuadCurve(to: CGPoint(x: maxX, y: bottom + f), control: CGPoint(x: maxX, y: bottom))
        p.closeSubpath()
        return p
    }
}

struct EdgeBlob: Shape {
    var width: CGFloat
    var height: CGFloat
    var centerY: CGFloat
    var radius: CGFloat
    var fillet: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>,
                                       AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>> {
        get { .init(.init(width, height), .init(centerY, .init(radius, fillet))) }
        set {
            width = newValue.first.first
            height = newValue.first.second
            centerY = newValue.second.first
            radius = newValue.second.second.first
            fillet = newValue.second.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        Path(Blob.path(maxX: rect.maxX, top: centerY - height / 2, width: width, height: height,
                       radius: radius, fillet: fillet))
    }
}
