import Foundation
import Combine

struct TaskItem: Identifiable, Equatable {
    var id = UUID()
    /// Peut contenir des retours à la ligne (⇧⏎).
    var text: String
    var done: Bool
    var doneDate: Date? = nil

    /// Une tâche qui commence par "!" est urgente.
    var urgent: Bool { text.hasPrefix("!") }
    var display: String {
        urgent ? String(text.dropFirst()).trimmingCharacters(in: .whitespaces) : text
    }
    /// Le texte sans les #tags.
    var title: String {
        display.components(separatedBy: "\n")
            .map { $0.split(separator: " ").filter { !Self.isTag($0) }.joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
    var tags: [String] {
        display.split(whereSeparator: { $0 == " " || $0 == "\n" })
            .filter(Self.isTag)
            .map { String($0.dropFirst()) }
    }
    static func isTag(_ w: Substring) -> Bool { w.hasPrefix("#") && w.count > 1 }
}

/// Les tâches vivent dans un simple fichier Markdown :
///
///     - [ ] tâche
///       suite de la tâche sur une 2e ligne
///     - [x] tâche faite ✅ 2026-12-19
///
/// (format compatible avec le plugin Obsidian Tasks). Le fichier est relu dès qu'il change.
final class TaskStore: ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []
    private(set) var url: URL

    /// nil = jamais. Sinon, les tâches faites depuis au moins ce délai (en secondes) sont effacées.
    var autoDelete: TimeInterval? { didSet { purge() } }

    private var preamble = "# Dotch"
    private var lastContent = ""
    private var lastModified: Date?
    private var timer: Timer?

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    init(url: URL) {
        self.url = url
        prepareFile()
        reload(force: true)
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.reload(force: false)
            self.purge()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func setURL(_ newURL: URL) {
        guard newURL != url else { return }
        url = newURL
        prepareFile()
        lastContent = ""
        lastModified = nil
        tasks = []
        reload(force: true)
    }

    private func prepareFile() {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: url.path) {
            try? "# Dotch\n\n".write(to: url, atomically: false, encoding: .utf8)
        }
    }

    var ordered: [TaskItem] { tasks.filter { !$0.done } + tasks.filter { $0.done } }
    var openCount: Int { tasks.filter { !$0.done }.count }

    // MARK: Mutations

    func add(_ text: String) {
        let t = clean(text)
        guard !t.isEmpty else { return }
        tasks.insert(TaskItem(text: t, done: false), at: 0)
        save()
    }

    func toggle(_ id: UUID) {
        guard let i = index(id) else { return }
        tasks[i].done.toggle()
        tasks[i].doneDate = tasks[i].done ? Date() : nil
        save()
    }

    func update(_ id: UUID, text: String) {
        guard let i = index(id) else { return }
        let t = clean(text)
        if t.isEmpty { tasks.remove(at: i) } else { tasks[i].text = t }
        save()
    }

    @discardableResult
    func delete(_ id: UUID) -> (TaskItem, Int)? {
        guard let i = index(id) else { return nil }
        let item = tasks.remove(at: i)
        save()
        return (item, i)
    }

    func restore(_ item: TaskItem, at i: Int) {
        tasks.insert(item, at: min(i, tasks.count))
        save()
    }

    /// Déplace une tâche parmi celles du même statut (à faire / faites).
    func move(_ id: UUID, by delta: Int) {
        guard let i = index(id) else { return }
        var j = i + delta
        while j >= 0, j < tasks.count, tasks[j].done != tasks[i].done { j += delta }
        guard j >= 0, j < tasks.count else { return }
        tasks.swapAt(i, j)
        save()
    }

    func clearDone() {
        tasks.removeAll { $0.done }
        save()
    }

    func purge() {
        guard let delay = autoDelete else { return }
        let now = Date()
        let before = tasks.count
        tasks.removeAll { t in
            guard t.done, let d = t.doneDate else { return false }
            return now.timeIntervalSince(d) >= delay
        }
        if tasks.count != before { save() }
    }

    // MARK: Fichier

    private func index(_ id: UUID) -> Int? { tasks.firstIndex { $0.id == id } }

    /// Garde les retours à la ligne, enlève les lignes vides et les espaces en trop.
    private func clean(_ s: String) -> String {
        s.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private func modificationDate() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    func reload(force: Bool) {
        let mod = modificationDate()
        if !force, mod == lastModified { return }
        lastModified = mod
        guard let content = try? String(contentsOf: url, encoding: .utf8), content != lastContent else { return }
        lastContent = content
        let (pre, parsed) = Self.parse(content)
        preamble = pre
        // Réutilise les identifiants existants pour garder la sélection et les animations stables.
        var pool = Dictionary(grouping: tasks, by: \.text)
        tasks = parsed.map { p in
            var item = p
            var previous: TaskItem?
            if var olds = pool[p.text], !olds.isEmpty {
                previous = olds.removeFirst()
                pool[p.text] = olds
                item.id = previous!.id
            }
            if item.done {
                // Le fichier ne garde que le jour (format Obsidian) : l'heure exacte reste en mémoire.
                let cal = Calendar.current
                if let old = previous?.doneDate, item.doneDate.map({ cal.isDate($0, inSameDayAs: old) }) ?? true {
                    item.doneDate = old
                } else if item.doneDate == nil || cal.isDateInToday(item.doneDate!) {
                    item.doneDate = Date() // cochée aujourd'hui (ou ailleurs, sans date) : le délai part de maintenant
                }
            }
            return item
        }
        purge()
    }

    static func parse(_ content: String) -> (String, [TaskItem]) {
        var pre: [String] = []
        var items: [TaskItem] = []
        for line in content.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            let head = t.prefix(6).lowercased()
            if head == "- [ ] " || head == "* [ ] " || head == "- [x] " || head == "* [x] " {
                var text = String(t.dropFirst(6))
                var date: Date?
                // « ✅ 2026-12-19 » n'importe où sur la ligne (Obsidian met parfois des #tags après).
                while let r = text.range(of: #"\s*✅\s*\d{4}-\d{2}-\d{2}"#, options: .regularExpression) {
                    let stamp = text[r].suffix(10)
                    date = date ?? dayFormat.date(from: String(stamp))
                    text.removeSubrange(r)
                }
                text = text.trimmingCharacters(in: .whitespaces)
                items.append(TaskItem(text: text, done: head.contains("x"), doneDate: date))
            } else if !items.isEmpty, line.hasPrefix("  ") || line.hasPrefix("\t"), !t.isEmpty {
                items[items.count - 1].text += "\n" + t // suite d'une tâche sur plusieurs lignes
            } else if items.isEmpty {
                pre.append(line) // titre / notes en haut du fichier : conservés
            }
        }
        while let last = pre.last, last.trimmingCharacters(in: .whitespaces).isEmpty { pre.removeLast() }
        return (pre.joined(separator: "\n"), items)
    }

    private func save() {
        var out = preamble.isEmpty ? "" : preamble + "\n\n"
        out += tasks.map { t in
            let lines = t.text.components(separatedBy: "\n")
            var first = "- [\(t.done ? "x" : " ")] " + lines[0]
            if t.done, let d = t.doneDate { first += " ✅ " + Self.dayFormat.string(from: d) }
            return ([first] + lines.dropFirst().map { "  " + $0 }).joined(separator: "\n")
        }.joined(separator: "\n")
        out += "\n"
        lastContent = out
        // Écriture non atomique : préserve un éventuel lien symbolique vers un repo.
        try? out.write(to: url, atomically: false, encoding: .utf8)
        lastModified = modificationDate()
    }
}
