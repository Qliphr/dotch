import AppKit
import Combine
import ServiceManagement

/// Le petit point collé au bord droit de l'écran.
final class DotController: NSObject {
    let window: NSPanel
    private let view: DotView
    private let store: TaskStore
    private var bag = Set<AnyCancellable>()

    var onHover: (() -> Void)?
    var onClick: (() -> Void)?
    var onDragBegan: (() -> Void)?
    var onSettings: (() -> Void)?
    var shortcutLabels: [String] = []

    static let size = NSSize(width: 30, height: 110)

    init(store: TaskStore) {
        self.store = store
        window = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        view = DotView(frame: NSRect(origin: .zero, size: Self.size))
        super.init()

        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.contentView = view

        view.onHoverStart = { [weak self] in self?.onHover?() }
        view.onClick = { [weak self] in self?.onClick?() }
        view.onDragBegan = { [weak self] in self?.onDragBegan?() }
        view.onDragEnd = { [weak self] in self?.saveVerticalPosition() }
        view.onRightClick = { [weak self] e in self?.showMenu(e) }

        store.$tasks
            .sink { [weak self] tasks in
                self?.view.openCount = tasks.filter { !$0.done }.count
                self?.view.urgent = tasks.contains { !$0.done && $0.urgent }
            }
            .store(in: &bag)

        reposition()
        window.orderFrontRegardless()

        // Un gestionnaire de fenêtres (Rectangle, Magnet…) peut prendre le point pour une fenêtre
        // normale et le centrer : il revient aussitôt au bord. Le glisser vertical reste permis.
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                guard let self else { return }
                let f = self.screen.frame
                if abs(self.window.frame.maxX - f.maxX) > 0.5 || self.window.frame.size != Self.size {
                    self.reposition()
                }
            }
        }
        if CommandLine.arguments.contains("--peek") { view.peek() }
    }

    /// Caché pendant que le panneau est ouvert : c'est le panneau qui « devient » le point.
    func setVisible(_ visible: Bool) { window.alphaValue = visible ? 1 : 0 }

    /// Mode travail : afficher ou retirer complètement le point (plus de survol possible).
    func setEnabled(_ on: Bool) {
        if on {
            guard !window.isVisible else { return }
            window.alphaValue = 0
            window.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.25; window.animator().alphaValue = 1 }
        } else {
            guard window.isVisible else { return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.2; window.animator().alphaValue = 0 }) {
                [weak self] in
                guard let self, !Prefs.shared.workMode else { return }
                self.window.orderOut(nil)
                self.window.alphaValue = 1
            }
        }
    }

    /// Après un changement de taille dans les réglages.
    func refresh() { view.refresh() }

    private var screen: NSScreen { NSScreen.screens.first ?? NSScreen.main! }

    func reposition() {
        let f = screen.frame
        var y = f.minY + CGFloat(Settings.dotY) * f.height - Self.size.height / 2
        y = min(max(y, f.minY + 4), f.maxY - Self.size.height - 30)
        window.setFrame(NSRect(origin: NSPoint(x: f.maxX - Self.size.width, y: y), size: Self.size), display: true)
    }

    private func saveVerticalPosition() {
        let f = screen.frame
        Settings.dotY = Double((window.frame.midY - f.minY) / f.height)
        reposition()
    }

    // MARK: Menu (clic droit)

    private func showMenu(_ event: NSEvent) {
        NSMenu.popUpContextMenu(makeMenu(), with: event, for: view)
    }

    /// Le menu du clic droit, partagé avec l'icône de la barre des menus.
    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        for label in shortcutLabels {
            let item = NSMenuItem(title: label, action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let prefs = Prefs.shared
        let work = add(menu, L("Mode travail"), #selector(toggleWorkMode))
        work.state = prefs.workMode ? .on : .off
        let bar = add(menu, L("Icône dans la barre des menus"), #selector(toggleMenuBarIcon))
        bar.state = prefs.showMenuBarIcon ? .on : .off
        if !prefs.workMode { bar.action = nil } // sans le point, l'icône doit rester
        menu.addItem(.separator())
        let projectsItem = NSMenuItem(title: L("Projets"), action: nil, keyEquivalent: "")
        let sub = NSMenu()
        let ps = ProjectStore.shared
        for p in ps.projects {
            let it = NSMenuItem(title: p.displayName, action: #selector(selectProject(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = p.id
            it.state = p.id == ps.activeID ? .on : .off
            sub.addItem(it)
        }
        projectsItem.submenu = sub
        menu.addItem(projectsItem)
        menu.addItem(.separator())
        add(menu, L("Ouvrir TODO.md"), #selector(openFile))
        add(menu, L("Afficher dans le Finder"), #selector(reveal))
        menu.addItem(.separator())
        add(menu, L("Réglages…"), #selector(settings))
        menu.addItem(.separator())
        add(menu, L("Quitter Dotch"), #selector(quit))
        return menu
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func openFile() { NSWorkspace.shared.open(store.url) }
    @objc private func reveal() { NSWorkspace.shared.activateFileViewerSelecting([store.url]) }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func settings() { onSettings?() }
    @objc private func toggleWorkMode() { Prefs.shared.workMode.toggle() }
    @objc private func selectProject(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { ProjectStore.shared.select(id) }
    }
    @objc private func toggleMenuBarIcon() { Prefs.shared.showMenuBarIcon.toggle() }
}

final class DotView: NSView {
    var openCount = 0 { didSet { update(animated: true) } }
    var urgent = false { didSet { update(animated: true) } }
    private var hovered = false {
        didSet {
            update(animated: true)
            hovered ? startBlinking() : stopBlinking()
        }
    }
    private var blinking = false { didSet { update(animated: true, duration: 0.07) } }
    private var blinkTimer: Timer?

    var onHoverStart: (() -> Void)?
    var onClick: (() -> Void)?
    var onDragBegan: (() -> Void)?
    var onDragEnd: (() -> Void)?
    var onRightClick: ((NSEvent) -> Void)?

    private var pendingHover: DispatchWorkItem?
    private var dragStart: (mouse: CGFloat, origin: CGFloat)?
    private var dragged = false

    private let blob = CAShapeLayer()
    // Au repos les deux « yeux » sont superposés et forment l'indicateur rond ;
    // au survol ils se séparent en deux bâtonnets, comme la mascotte.
    private let eyeL = CAShapeLayer()
    private let eyeR = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        blob.fillColor = NSColor.black.cgColor
        layer?.addSublayer(blob)
        layer?.addSublayer(eyeL)
        layer?.addSublayer(eyeR)
        update(animated: false)
    }

    required init?(coder: NSCoder) { fatalError() }

    func refresh() { update(animated: false) }

    /// Pour les captures d'écran : affiche les yeux sans ouvrir le panneau.
    func peek() { hovered = true }

    private func startBlinking() {
        blinkTimer?.invalidate()
        let t = Timer(timeInterval: 2.6, repeats: true) { [weak self] _ in
            self?.blinking = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self?.blinking = false }
        }
        RunLoop.main.add(t, forMode: .common)
        blinkTimer = t
    }

    private func stopBlinking() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        blinking = false
    }

    private func update(animated: Bool, duration: CFTimeInterval = 0.18) {
        let s = hovered ? Blob.dotHover : Blob.dot
        let path = Blob.path(
            maxX: bounds.maxX, top: bounds.midY - s.height / 2, width: s.width, height: s.height,
            radius: hovered ? Blob.dotHoverRadius : Blob.dotRadius,
            fillet: hovered ? Blob.dotHoverFillet : Blob.dotFillet
        )
        let cx = bounds.maxX - s.width / 2
        let cy = bounds.midY
        let rects: [CGRect]
        if hovered {
            let w = Blob.eyeWidth
            let h = blinking ? w * 0.5 : Blob.eyeHeight
            let g = Blob.eyeGap
            rects = [
                CGRect(x: cx - g / 2 - w, y: cy - h / 2, width: w, height: h),
                CGRect(x: cx + g / 2, y: cy - h / 2, width: w, height: h),
            ]
        } else {
            let d = Blob.pip
            let r = CGRect(x: cx - d / 2, y: cy - d / 2, width: d, height: d)
            rects = [r, r]
        }
        let color: NSColor = urgent ? .systemOrange : .white
        let fill = color.withAlphaComponent(openCount > 0 ? 1 : 0.4).cgColor
        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        CATransaction.setAnimationDuration(duration)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1))
        blob.path = path
        for (layer, r) in zip([eyeL, eyeR], rects) {
            let radius = min(r.width, r.height) / 2
            layer.path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
            layer.fillColor = fill
        }
        CATransaction.commit()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        ))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        let work = DispatchWorkItem { [weak self] in self?.onHoverStart?() }
        pendingHover = work
        // Petit délai : évite d'ouvrir le panneau quand on vise une barre de défilement.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        pendingHover?.cancel()
    }

    override func mouseDown(with event: NSEvent) {
        pendingHover?.cancel()
        dragStart = (NSEvent.mouseLocation.y, window?.frame.origin.y ?? 0)
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart, let window else { return }
        let dy = NSEvent.mouseLocation.y - start.mouse
        if !dragged && abs(dy) > 3 {
            dragged = true
            onDragBegan?()
        }
        if dragged {
            window.setFrameOrigin(NSPoint(x: window.frame.origin.x, y: start.origin + dy))
        }
    }

    override func mouseUp(with event: NSEvent) {
        if dragged { onDragEnd?() } else { onClick?() }
        dragStart = nil
        dragged = false
    }

    override func rightMouseDown(with event: NSEvent) {
        pendingHover?.cancel()
        onRightClick?(event)
    }
}
