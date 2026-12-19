import AppKit
import SwiftUI
import Combine
import QuartzCore

enum OpenMode { case hover, capture, list }

/// Panneau qui peut recevoir le clavier sans activer l'app :
/// ton terminal / éditeur reste l'app active.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Le fond noir en forme d'encoche + l'indicateur / les yeux, animés par Core Animation
/// (sur la carte graphique : rien n'est redessiné image par image).
final class BlobView: NSView {
    let blob = CAShapeLayer()
    let eyeL = CAShapeLayer()
    let eyeR = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        blob.fillColor = NSColor.black.cgColor
        blob.shadowColor = NSColor.black.cgColor
        blob.shadowRadius = 22
        blob.shadowOffset = CGSize(width: -4, height: -8)
        blob.shadowOpacity = 0
        layer?.addSublayer(blob)
        layer?.addSublayer(eyeL)
        layer?.addSublayer(eyeR)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Place l'indicateur (rond) ou les yeux (deux bâtonnets) à un endroit donné.
    func setEyes(center c: CGPoint, peeking: Bool, color: NSColor) {
        let rects: [CGRect]
        if peeking {
            let w = Blob.eyeWidth, h = Blob.eyeHeight, g = Blob.eyeGap
            rects = [CGRect(x: c.x - g / 2 - w, y: c.y - h / 2, width: w, height: h),
                     CGRect(x: c.x + g / 2, y: c.y - h / 2, width: w, height: h)]
        } else {
            let d = Blob.pip
            let r = CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
            rects = [r, r]
        }
        for (l, r) in zip([eyeL, eyeR], rects) {
            let radius = min(r.width, r.height) / 2
            l.path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
            l.fillColor = color.cgColor
        }
    }
}

final class PanelController: NSObject, NSWindowDelegate {
    let store: TaskStore
    let model: PanelModel
    let panel: KeyPanel
    var anchor: () -> NSRect = { .zero }
    var setDotVisible: (Bool) -> Void = { _ in }
    var openSettings: () -> Void = {}

    private(set) var isOpen = false
    private var mode: OpenMode = .list
    private var interacted = false
    private var previousApp: NSRunningApplication?
    private var timer: Timer?
    private var outsideSince: Date?
    private var monitors: [Any] = []
    private var bag = Set<AnyCancellable>()
    private var closeWork: DispatchWorkItem?
    /// Le cadre que *nous* avons donné au panneau : si quelqu'un d'autre le déplace, on le remet.
    private var expectedFrame: NSRect?
    private var openedAt: CFTimeInterval = 0

    private let root = NSView()
    private let blobView = BlobView()
    private let clip = NSView()          // le contenu, masqué par la même forme que le fond
    private let maskLayer = CAShapeLayer()
    private let host: NSHostingView<PanelView>

    init(store: TaskStore) {
        self.store = store
        model = PanelModel(store: store)
        host = NSHostingView(rootView: PanelView(model: model, store: store))
        panel = KeyPanel(
            contentRect: NSRect(x: 0, y: 0, width: Blob.panelWidth + Blob.margin, height: 300),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        super.init()

        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false // l'ombre est celle de la forme (CALayer)
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.delegate = self

        let bounds = NSRect(x: 0, y: 0, width: Blob.panelWidth + Blob.margin, height: 300)
        root.frame = bounds
        root.wantsLayer = true
        for v in [blobView, clip] as [NSView] {
            v.frame = bounds
            v.autoresizingMask = [.width, .height]
            root.addSubview(v)
        }
        clip.wantsLayer = true
        clip.layer?.mask = maskLayer
        host.sizingOptions = []
        host.frame = bounds
        host.autoresizingMask = [.width, .height]
        clip.addSubview(host)
        panel.contentView = root
        model.window = panel

        model.onCaptured = { [weak self] in
            guard let self, self.mode == .capture, !self.model.pinned else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                if self.mode == .capture, !self.model.pinned { self.hide() }
            }
        }
        model.onTogglePin = { [weak self] in self?.togglePin() }
        model.onOpenSettings = { [weak self] in self?.openSettings() }

        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: panel, queue: .main) { [weak self] _ in
                guard let self, let f = self.expectedFrame, self.panel.frame != f else { return }
                self.panel.setFrame(f, display: true)
            }
        }

        // Changement de projet : la liste repart de zéro (sélection, édition).
        ProjectStore.shared.$activeID.dropFirst()
            .sink { [weak self] _ in
                self?.model.editingID = nil
                self?.model.selection = nil
                self?.model.selectionByHover = false
            }
            .store(in: &bag)

        // La hauteur suit le contenu réel (tâches sur plusieurs lignes, saisie multi-ligne…).
        model.$headerHeight.combineLatest(model.$listHeight)
            .removeDuplicates { $0 == $1 }
            .sink { [weak self] _ in DispatchQueue.main.async { self?.resize() } }
            .store(in: &bag)

        monitors.append(NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, self.isOpen, e.window === self.panel else { return e }
            return self.handleKey(e) ? nil : e
        }!)
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] e in
            if let self, e.window === self.panel { self.interacted = true }
            return e
        }!)
    }

    // MARK: Formes

    private var indicatorColor: NSColor {
        let urgent = store.tasks.contains { !$0.done && $0.urgent }
        return (urgent ? NSColor.systemOrange : .white).withAlphaComponent(store.openCount > 0 ? 1 : 0.4)
    }

    /// Centre du point, dans le repère de la fenêtre (y vers le haut).
    private var dotCenter: CGPoint {
        CGPoint(x: root.bounds.maxX, y: anchor().midY - panel.frame.minY)
    }

    private func collapsedPath(peeking: Bool) -> CGPath {
        let s = peeking ? Blob.dotHover : Blob.dot
        let c = dotCenter
        return Blob.path(maxX: root.bounds.maxX, top: c.y - s.height / 2, width: s.width, height: s.height,
                         radius: peeking ? Blob.dotHoverRadius : Blob.dotRadius,
                         fillet: peeking ? Blob.dotHoverFillet : Blob.dotFillet)
    }

    private func expandedPath(height h: CGFloat) -> CGPath {
        let b = root.bounds
        return Blob.path(maxX: b.maxX, top: b.maxY - Blob.margin - h, width: Blob.panelWidth, height: h,
                         radius: Blob.panelRadius, fillet: Blob.panelFillet)
    }

    private func setPath(_ path: CGPath) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        blobView.blob.path = path
        maskLayer.path = path
        CATransaction.commit()
    }

    /// Anime le fond et le masque du contenu ensemble, de `from` vers `to`.
    /// Le ressort de l'ouverture : doux, avec un rebond bien visible.
    static func openSpring() -> CASpringAnimation {
        let sp = CASpringAnimation(perceptualDuration: 0.5, bounce: 0.32)
        sp.duration = sp.settlingDuration
        return sp
    }

    private func morph(from: CGPath, to: CGPath, spring: Bool, bounce: CGFloat = 0.32,
                       duration: CFTimeInterval = 0.22) {
        for layer in [blobView.blob, maskLayer] {
            let a: CABasicAnimation
            if spring {
                let sp = CASpringAnimation(perceptualDuration: bounce > 0.2 ? 0.5 : 0.35, bounce: bounce)
                sp.duration = sp.settlingDuration
                a = sp
            } else {
                a = CABasicAnimation()
                a.duration = duration
                a.timingFunction = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.55, 1)
            }
            a.keyPath = "path"
            a.fromValue = from
            a.toValue = to
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.path = to
            CATransaction.commit()
            layer.add(a, forKey: "morph")
        }
    }

    private func fade(_ layer: CALayer, to value: Float, duration: CFTimeInterval, delay: CFTimeInterval = 0,
                      key: String = "opacity", keyPath: String = "opacity") {
        let a = CABasicAnimation(keyPath: keyPath)
        a.fromValue = layer.presentation()?.value(forKeyPath: keyPath) ?? layer.value(forKeyPath: keyPath)
        a.toValue = value
        a.duration = duration
        a.beginTime = delay > 0 ? CACurrentMediaTime() + delay : 0
        a.fillMode = .backwards
        a.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.setValue(value, forKeyPath: keyPath)
        CATransaction.commit()
        layer.add(a, forKey: key)
    }

    // MARK: Ouvrir / fermer

    func toggle(_ m: OpenMode) {
        if isOpen && panel.isKeyWindow { hide() } else { show(m) }
    }

    func show(_ m: OpenMode) {
        if isOpen {
            if m != .hover {
                mode = m
                interacted = true
                panel.makeKey()
                model.focusInput()
            }
            return
        }
        closeWork?.cancel()
        let front = NSWorkspace.shared.frontmostApplication
        if front?.processIdentifier != ProcessInfo.processInfo.processIdentifier { previousApp = front }

        mode = m
        interacted = (m != .hover)
        isOpen = true
        outsideSince = nil
        model.selection = nil
        model.editingID = nil
        store.purge()
        ProjectStore.shared.refreshCounts()

        // Mesure le contenu avant d'ouvrir : pas de redimensionnement en pleine animation.
        host.layoutSubtreeIfNeeded()
        let h = desiredHeight()
        top = initialTop(height: h)
        expectedFrame = windowFrame(height: h)
        panel.setFrame(expectedFrame!, display: false)
        model.geo.expandedHeight = h
        host.layoutSubtreeIfNeeded()

        // 1. La forme apparaît exactement à la place du point…
        let peeking = m == .hover
        let start = collapsedPath(peeking: peeking)
        setPath(start)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        blobView.setEyes(center: CGPoint(x: dotCenter.x - (peeking ? Blob.dotHover : Blob.dot).width / 2, y: dotCenter.y),
                         peeking: peeking, color: indicatorColor)
        blobView.eyeL.opacity = 1
        blobView.eyeR.opacity = 1
        blobView.blob.shadowOpacity = 0
        clip.layer?.opacity = 0
        CATransaction.commit()
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        panel.display()
        CATransaction.flush()
        setDotVisible(false)

        // Au survol, on ne vole pas le clavier tant que la souris n'est pas dans le panneau.
        if m != .hover {
            panel.makeKey()
            model.focusInput()
        }

        // 2. … puis grandit jusqu'à devenir le panneau, et le contenu apparaît.
        openedAt = CACurrentMediaTime()
        morph(from: start, to: expandedPath(height: h), spring: true)
        fade(blobView.eyeL, to: 0, duration: 0.1)
        fade(blobView.eyeR, to: 0, duration: 0.1)
        if let l = clip.layer {
            fade(l, to: 1, duration: 0.2, delay: 0.06)
            // Le contenu arrive avec le même ressort : il glisse du bord et grossit légèrement.
            let from = CATransform3DConcat(CATransform3DMakeScale(0.9, 0.9, 1),
                                           CATransform3DMakeTranslation(36, 0, 0))
            let sp = Self.openSpring()
            sp.keyPath = "sublayerTransform"
            sp.fromValue = from
            sp.toValue = CATransform3DIdentity
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            l.sublayerTransform = CATransform3DIdentity
            CATransaction.commit()
            l.add(sp, forKey: "arrive")
        }
        fade(blobView.blob, to: 0.45, duration: 0.3, delay: 0.12, key: "shadow", keyPath: "shadowOpacity")
        blobView.blob.shadowPath = expandedPath(height: h)

        let tm = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(tm, forMode: .common)
        timer = tm
    }

    func hide() {
        guard isOpen else { return }
        isOpen = false
        timer?.invalidate()
        timer = nil
        model.editingID = nil
        model.selection = nil
        model.hoveredID = nil
        model.selectionByHover = false
        model.addingProject = false
        model.renamingProjectID = nil
        model.pinned = false

        // Le panneau se rétracte dans le point, puis on rend la place au vrai point.
        let from = blobView.blob.presentation()?.path ?? expandedPath(height: model.geo.expandedHeight)
        let to = collapsedPath(peeking: false)
        let duration: CFTimeInterval = 0.24
        morph(from: from, to: to, spring: false, duration: duration)
        if let l = clip.layer { fade(l, to: 0, duration: 0.09) }
        fade(blobView.blob, to: 0, duration: 0.08, key: "shadow", keyPath: "shadowOpacity")
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        blobView.setEyes(center: CGPoint(x: dotCenter.x - Blob.dot.width / 2, y: dotCenter.y),
                         peeking: false, color: indicatorColor)
        CATransaction.commit()
        fade(blobView.eyeL, to: 1, duration: 0.08, delay: duration - 0.08)
        fade(blobView.eyeR, to: 1, duration: 0.08, delay: duration - 0.08)

        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isOpen else { return }
            self.setDotVisible(true)
            self.panel.orderOut(nil)
        }
        closeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.02, execute: work)
        // Rend la main à l'app d'avant (terminal, éditeur…).
        if NSApp.isActive { previousApp?.activate() }
    }

    /// Épinglé : le panneau reste ouvert (souris qui sort, clic ailleurs, capture…).
    func togglePin() {
        model.pinned.toggle()
        if model.pinned {
            interacted = true
            mode = .list
        }
        model.showFlash(model.pinned ? L("Épinglé") : L("Détaché"))
    }

    /// Rend le clavier à ton app sans fermer le panneau épinglé.
    private func releaseFocus() {
        model.selection = nil
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }

    func windowDidResignKey(_ notification: Notification) {
        if isOpen && !model.pinned { hide() }
    }

    // MARK: Survol

    /// Zone visible du panneau (sans la marge transparente), en coordonnées écran.
    private var blobRect: NSRect {
        let f = panel.frame
        return NSRect(x: f.maxX - Blob.panelWidth, y: f.minY + Blob.margin,
                      width: Blob.panelWidth, height: f.height - 2 * Blob.margin)
    }

    private func tick() {
        guard !model.pinned else { return }
        let p = NSEvent.mouseLocation
        let a = anchor()
        let inPanel = blobRect.insetBy(dx: -6, dy: -6).contains(p)
        let inDot = a.insetBy(dx: -12, dy: -12).contains(p)

        if mode == .hover, inPanel, !panel.isKeyWindow {
            panel.makeKey()
            if model.selection == nil { model.focusInput() }
        }
        guard mode == .hover, !interacted else { return }
        if inPanel || inDot {
            outsideSince = nil
        } else if let since = outsideSince {
            if Date().timeIntervalSince(since) > 0.3 { hide() }
        } else {
            outsideSince = Date()
        }
    }

    // MARK: Géométrie

    /// Haut du panneau visible (coordonnées écran). Fixe tant que le panneau est ouvert.
    private var top: CGFloat = 0

    private func desiredHeight() -> CGFloat {
        PanelView.height(header: model.headerHeight, list: model.listHeight)
    }

    private var screen: NSScreen {
        let a = anchor()
        return NSScreen.screens.first { $0.frame.intersects(a) } ?? NSScreen.main!
    }

    /// Centré sur le point, mais sans dépasser de l'écran.
    private func initialTop(height h: CGFloat) -> CGFloat {
        let vf = screen.visibleFrame
        let t = anchor().midY + h / 2
        return min(max(t, vf.minY + 8 + h), vf.maxY - 8)
    }

    private func windowFrame(height h: CGFloat) -> NSRect {
        let m = Blob.margin
        return NSRect(x: screen.frame.maxX - Blob.panelWidth - m, y: top - h - m,
                      width: Blob.panelWidth + m, height: h + 2 * m)
    }

    private func resize() {
        guard isOpen else { return }
        let old = model.geo.expandedHeight
        let h = desiredHeight()
        guard abs(h - old) > 0.5 else { return }
        // Si ça dépasse en bas de l'écran, on remonte le panneau ; sinon le haut reste fixe.
        let vf = screen.visibleFrame
        if top - h < vf.minY + 8 { top = min(vf.minY + 8 + h, vf.maxY - 8) }
        let oldMinY = panel.frame.minY
        // La forme telle qu'elle est affichée *maintenant* (peut-être en pleine ouverture)…
        let current = blobView.blob.presentation()?.path ?? blobView.blob.path ?? expandedPath(height: old)
        expectedFrame = windowFrame(height: h)
        panel.setFrame(expectedFrame!, display: false)
        model.geo.expandedHeight = h
        // … recalée dans le nouveau repère de la fenêtre, pour que l'animation continue sans saut.
        var shift = CGAffineTransform(translationX: 0, y: oldMinY - panel.frame.minY)
        let from = current.copy(using: &shift) ?? expandedPath(height: old)
        let opening = CACurrentMediaTime() - openedAt < 0.7
        morph(from: from, to: expandedPath(height: h), spring: true, bounce: opening ? 0.32 : 0.12)
        blobView.blob.shadowPath = expandedPath(height: h)
    }

    // MARK: Clavier

    private func handleKey(_ e: NSEvent) -> Bool {
        interacted = true
        let m = model
        let cmd = e.modifierFlags.contains(.command)
        let opt = e.modifierFlags.contains(.option)
        let shift = e.modifierFlags.contains(.shift)
        let typing = m.editingID != nil || m.selection == nil

        // Nom de projet en cours de saisie : le champ gère ⏎, Échap annule.
        if m.editingProjectName {
            if e.keyCode == 53 {
                m.addingProject = false
                m.renamingProjectID = nil
                m.focusInput()
                return true
            }
            let edit: [String: Selector] = ["c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
                                            "x": #selector(NSText.cut(_:)), "a": #selector(NSText.selectAll(_:))]
            if cmd, let a = edit[e.charactersIgnoringModifiers?.lowercased() ?? ""] {
                return NSApp.sendAction(a, to: nil, from: nil)
            }
            return false
        }

        // ⌃⇥ / ⌃⇧⇥ : projet suivant / précédent.
        if e.keyCode == 48, e.modifierFlags.contains(.control) {
            ProjectStore.shared.selectNext(shift ? -1 : 1)
            return true
        }

        if e.keyCode == 53 { // esc
            if m.editingID != nil { m.cancelEdit() }
            else if m.selection != nil { m.focusInput() }
            else if m.pinned { releaseFocus() }
            else { hide() }
            return true
        }

        // ⏎ valide, ⇧⏎ (ou ⌥⏎) passe à la ligne.
        if (e.keyCode == 36 || e.keyCode == 76) && typing && !cmd {
            if let tv = panel.firstResponder as? NSTextView, tv.hasMarkedText() { return false }
            if shift || opt {
                NSApp.sendAction(#selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)), to: nil, from: nil)
            } else if m.editingID != nil {
                m.commitEdit()
            } else {
                m.submit()
            }
            return true
        }

        if cmd {
            // Par caractère, pas par position de touche : marche en AZERTY comme en QWERTY.
            let key = e.charactersIgnoringModifiers?.lowercased() ?? ""
            // ⌘1…⌘9 : aller au projet n° (touches de la rangée du haut, en AZERTY comme en QWERTY).
            let digits: [UInt16: Int] = [18: 0, 19: 1, 20: 2, 21: 3, 23: 4, 22: 5, 26: 6, 28: 7, 25: 8]
            if let i = digits[e.keyCode] {
                ProjectStore.shared.select(index: i)
                return true
            }
            let listOrEmpty = m.selection != nil || (m.draft.isEmpty && m.editingID == nil)
            // ⌘C : copie la tâche sous la souris (ou la tâche sélectionnée),
            // sauf si du texte est sélectionné dans le champ de saisie.
            if key == "c", m.editingID == nil {
                let textSelected = (panel.firstResponder as? NSTextView).map { $0.selectedRange().length > 0 } ?? false
                // (si la tâche survolée vient d'être supprimée, on prend celle qui est sélectionnée)
                let candidates = [m.hoveredID, m.selectedItem?.id].compactMap { $0 }
                if !textSelected, let id = candidates.first(where: { id in store.tasks.contains { $0.id == id } }) {
                    m.copy(id)
                    return true
                }
            }
            switch key {
            case "p": togglePin(); return true
            case ",": openSettings(); return true
            case "o": NSWorkspace.shared.open(store.url); hide(); return true
            case "z" where listOrEmpty: m.undo(); return true
            default: break
            }
            switch e.keyCode {
            case 51 where listOrEmpty: m.clearDone(); return true                           // ⌘⌫
            case 36 where m.selection != nil && m.editingID == nil: m.toggleSelected(); return true // ⌘⏎
            default: break
            }
            // Pas de barre de menus => on câble à la main les raccourcis d'édition de texte.
            if typing {
                let actions: [String: Selector] = [
                    "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
                    "x": #selector(NSText.cut(_:)), "a": #selector(NSText.selectAll(_:)),
                    "z": Selector(("undo:")),
                ]
                if let a = actions[key] { return NSApp.sendAction(a, to: nil, from: nil) }
            }
            return false
        }

        if m.editingID != nil { return false }

        guard m.selection != nil else {
            if e.keyCode == 125, !m.items.isEmpty, m.draft.isEmpty || !m.draft.contains("\n") {
                m.moveSelection(1); return true // ↓
            }
            return false
        }

        switch e.keyCode {
        case 125: opt ? m.moveSelectedTask(1) : m.moveSelection(1)    // ↓
        case 126: opt ? m.moveSelectedTask(-1) : m.moveSelection(-1)  // ↑
        case 49: m.toggleSelected()                                    // espace
        case 51, 117: m.deleteSelected()                               // ⌫
        case 36, 76: m.startEdit()                                     // ⏎
        default:
            // Taper une lettre depuis la liste : retour direct au champ de saisie.
            if let chars = e.characters, !chars.isEmpty, e.specialKey == nil,
               !e.modifierFlags.contains(.control) {
                m.draft += chars
                m.focusInput()
                return true
            }
            return false
        }
        return true
    }
}
