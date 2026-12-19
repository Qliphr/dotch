import Foundation
import Combine

/// Un projet = un nom + son propre fichier Markdown de tâches.
struct Project: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var path: String

    var displayName: String { name.trimmingCharacters(in: .whitespaces).isEmpty ? L("Sans nom") : name }
    var url: URL { URL(fileURLWithPath: (path as NSString).expandingTildeInPath) }
}

/// La liste des projets et le projet actif. Changer de projet = pointer la TaskStore sur un autre fichier
/// (via le réglage `todoPath`, que l'AppDelegate observe déjà).
final class ProjectStore: ObservableObject {
    static let shared = ProjectStore()
    private let d = UserDefaults.standard

    @Published private(set) var projects: [Project] = []
    @Published private(set) var activeID: UUID
    /// Nombre de tâches à faire des projets *non actifs* (l'actif se lit dans la TaskStore).
    @Published private(set) var counts: [UUID: Int] = [:]

    private init() {
        Settings.register()
        var list: [Project] = []
        if let json = d.string(forKey: "projects"), let data = json.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([Project].self, from: data) {
            list = decoded
        }
        if list.isEmpty {
            // Première fois : le fichier actuel devient le projet « Général ».
            list = [Project(name: L("Général"), path: d.string(forKey: "todoPath") ?? "~/Dotch/TODO.md")]
        }
        projects = list
        let saved = d.string(forKey: "activeProject").flatMap(UUID.init)
        activeID = list.first { $0.id == saved }?.id ?? list[0].id
        save()
        refreshCounts()
    }

    var active: Project { projects.first { $0.id == activeID } ?? projects[0] }

    // MARK: Actions

    func select(_ id: UUID) {
        guard id != activeID, let p = projects.first(where: { $0.id == id }) else { return }
        activeID = id
        save()
        Prefs.shared.todoPath = p.path
        refreshCounts()
    }

    func select(index: Int) {
        guard projects.indices.contains(index) else { return }
        select(projects[index].id)
    }

    func selectNext(_ delta: Int) {
        guard let i = projects.firstIndex(where: { $0.id == activeID }), projects.count > 1 else { return }
        select(projects[(i + delta + projects.count) % projects.count].id)
    }

    @discardableResult
    func add(name: String) -> Project {
        let clean = name.trimmingCharacters(in: .whitespaces)
        let p = Project(name: clean, path: freePath(for: clean))
        // Le fichier est créé tout de suite, avec le nom du projet en titre.
        let fm = FileManager.default
        try? fm.createDirectory(at: p.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: p.url.path) {
            try? "# \(p.displayName)\n\n".write(to: p.url, atomically: false, encoding: .utf8)
        }
        projects.append(p)
        save()
        select(p.id)
        return p
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[i].name = name
        save()
    }

    func setPath(_ id: UUID, to path: String) {
        guard let i = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[i].path = path
        save()
        if id == activeID { Prefs.shared.todoPath = path }
        refreshCounts()
    }

    /// Retire le projet de Dotch. Son fichier n'est jamais supprimé.
    func remove(_ id: UUID) {
        guard projects.count > 1, let i = projects.firstIndex(where: { $0.id == id }) else { return }
        let wasActive = id == activeID
        projects.remove(at: i)
        if wasActive {
            activeID = projects[max(0, i - 1)].id
            Prefs.shared.todoPath = active.path
        }
        save()
        refreshCounts()
    }

    /// Compte les tâches à faire des autres projets (lecture rapide de leurs fichiers).
    func refreshCounts() {
        var c: [UUID: Int] = [:]
        for p in projects where p.id != activeID {
            let text = (try? String(contentsOf: p.url, encoding: .utf8)) ?? ""
            c[p.id] = TaskStore.parse(text).1.filter { !$0.done }.count
        }
        counts = c
    }

    // MARK: Interne

    private func save() {
        if let data = try? JSONEncoder().encode(projects), let json = String(data: data, encoding: .utf8) {
            d.set(json, forKey: "projects")
        }
        d.set(activeID.uuidString, forKey: "activeProject")
    }

    /// ~/Dotch/<nom>.md, sans écraser un fichier existant d'un autre projet.
    private func freePath(for name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " -_"))
        var base = String(name.unicodeScalars.filter { allowed.contains($0) })
            .trimmingCharacters(in: .whitespaces)
        if base.isEmpty { base = "Projet" }
        var candidate = "~/Dotch/\(base).md"
        var n = 2
        while projects.contains(where: { $0.path == candidate })
                || FileManager.default.fileExists(atPath: (candidate as NSString).expandingTildeInPath) {
            candidate = "~/Dotch/\(base) \(n).md"
            n += 1
        }
        return candidate
    }
}
