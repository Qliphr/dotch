import AppKit
import Combine

struct PanelGeo: Equatable {
    var expandedHeight: CGFloat = 300
    /// Centre vertical du point, en coordonnées de la fenêtre (depuis le haut).
    var collapsedCenterY: CGFloat = 150
    var collapsed: CGSize = Blob.dot
}

/// État de l'interface du panneau + actions déclenchées par le clavier.
final class PanelModel: ObservableObject {
    let store: TaskStore
    weak var window: NSWindow?
    var onCaptured: (() -> Void)?
    var onTogglePin: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    @Published var draft = ""
    @Published var selection: Int?        // nil = le champ de saisie a le focus
    @Published var editingID: UUID?
    @Published var editText = ""
    @Published var flash: String?
    @Published var focusToken = 0         // incrémenté pour redonner le focus au champ
    @Published var expanded = false       // false = forme « point », true = panneau
    @Published var geo = PanelGeo()
    @Published var pinned = false

    /// La tâche sous la souris (pour ⌘C), et si la sélection vient du survol
    /// (elle s'efface alors quand la souris sort ; une sélection au clavier ou au clic reste).
    var hoveredID: UUID?
    /// Saisie du nom d'un projet (nouveau ou renommé) en cours dans la barre des projets.
    @Published var addingProject = false
    @Published var renamingProjectID: UUID?
    var editingProjectName: Bool { addingProject || renamingProjectID != nil }
    var selectionByHover = false

    // Hauteurs réelles du contenu, mesurées par SwiftUI (les tâches longues prennent plusieurs lignes).
    @Published var headerHeight: CGFloat = 68
    @Published var listHeight: CGFloat = 96

    private var undoStack: [(TaskItem, Int)] = []

    init(store: TaskStore) { self.store = store }

    var items: [TaskItem] { store.ordered }
    var selectedItem: TaskItem? {
        guard let s = selection, s < items.count else { return nil }
        return items[s]
    }

    func focusInput() {
        selection = nil
        selectionByHover = false
        focusToken += 1
    }

    func submit() {
        let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        store.add(t)
        draft = ""
        showFlash(L("Noté ✓"))
        onCaptured?()
    }

    func toggle(_ id: UUID) { store.toggle(id) }

    func toggleSelected() {
        guard let t = selectedItem else { return }
        store.toggle(t.id)
        clamp()
    }

    func delete(_ id: UUID) {
        guard let removed = store.delete(id) else { return }
        undoStack.append(removed)
        showFlash(L("Supprimé · ⌘Z pour annuler"))
        clamp()
    }

    func deleteSelected() {
        guard let t = selectedItem else { return }
        delete(t.id)
    }

    func undo() {
        guard let (item, i) = undoStack.popLast() else { return }
        store.restore(item, at: i)
        showFlash(L("Restauré"))
    }

    func copySelected() {
        guard let t = selectedItem else { return }
        copy(t.id)
    }

    func copy(_ id: UUID) {
        guard let t = store.tasks.first(where: { $0.id == id }) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(t.display, forType: .string)
        showFlash(L("Copié"))
    }

    func startEdit() {
        guard let t = selectedItem else { return }
        editText = t.text
        editingID = t.id
    }

    func commitEdit() {
        guard let id = editingID else { return }
        store.update(id, text: editText)
        editingID = nil
        clamp()
    }

    func cancelEdit() { editingID = nil }

    func moveSelection(_ delta: Int) {
        selectionByHover = false
        let n = items.count
        guard n > 0 else { return }
        guard let s = selection else {
            if delta > 0 { selection = 0 }
            return
        }
        if s + delta < 0 { focusInput(); return }
        selection = min(s + delta, n - 1)
    }

    func moveSelectedTask(_ delta: Int) {
        guard let t = selectedItem else { return }
        store.move(t.id, by: delta)
        selection = items.firstIndex { $0.id == t.id }
    }

    func clearDone() {
        store.clearDone()
        clamp()
        showFlash(L("Tâches faites effacées"))
    }

    func showFlash(_ s: String) {
        flash = s
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            if self?.flash == s { self?.flash = nil }
        }
    }

    private func clamp() {
        guard let s = selection else { return }
        if items.isEmpty { focusInput() } else { selection = min(s, items.count - 1) }
    }
}
