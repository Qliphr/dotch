import AppKit
import Combine

/// L'icône Dotch dans la barre des menus, avec le nombre de tâches à faire.
/// Clic : ouvre les réglages. Clic droit (ou ⌥/⌃ clic) : le menu.
final class MenuBarController: NSObject {
    private var item: NSStatusItem?
    private let store: TaskStore
    private var bag = Set<AnyCancellable>()
    var onClick: () -> Void = {}
    var makeMenu: () -> NSMenu = { NSMenu() }

    init(store: TaskStore) {
        self.store = store
        super.init()
        // Le compteur n'apparaît qu'en mode travail : hors travail, juste la mascotte.
        store.$tasks.combineLatest(Prefs.shared.$workMode)
            .sink { [weak self] tasks, work in self?.updateCount(work ? tasks.filter { !$0.done }.count : 0) }
            .store(in: &bag)
    }

    func setVisible(_ visible: Bool) {
        if visible, item == nil {
            let it = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            if let b = it.button {
                b.image = Mascot.template()
                b.imagePosition = .imageLeading
                b.target = self
                b.action = #selector(clicked)
                b.sendAction(on: [.leftMouseUp, .rightMouseUp])
                b.toolTip = "Dotch"
            }
            item = it
            updateCount(Prefs.shared.workMode ? store.openCount : 0)
        } else if !visible, let it = item {
            NSStatusBar.system.removeStatusItem(it)
            item = nil
        }
    }

    private func updateCount(_ n: Int) {
        guard let b = item?.button else { return }
        b.attributedTitle = n == 0 ? NSAttributedString() : NSAttributedString(
            string: " \(n)",
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)]
        )
    }

    @objc private func clicked() {
        let e = NSApp.currentEvent
        let wantsMenu = e?.type == .rightMouseUp
            || e?.modifierFlags.contains(.control) == true
            || e?.modifierFlags.contains(.option) == true
        if wantsMenu, let item, let button = item.button {
            item.menu = makeMenu()
            button.performClick(nil) // ouvre le menu à sa place habituelle
            item.menu = nil
        } else {
            onClick()
        }
    }
}
