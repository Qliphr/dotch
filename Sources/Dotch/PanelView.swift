import SwiftUI
import AppKit

private struct HeaderHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct ListHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private extension View {
    func measure<K: PreferenceKey>(_ key: K.Type) -> some View where K.Value == CGFloat {
        background(GeometryReader { Color.clear.preference(key: key, value: $0.size.height) })
    }
}

struct PanelView: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var store: TaskStore
    @ObservedObject private var prefs = Prefs.shared // re-rendu au changement de langue
    @FocusState private var inputFocused: Bool
    @FocusState private var editFocused: Bool

    // MARK: Dimensions

    static let sectionHeight: CGFloat = 26
    static let footerHeight: CGFloat = 38
    static let emptyHeight: CGFloat = 96
    static let maxListHeight: CGFloat = 440

    static func height(header: CGFloat, list: CGFloat) -> CGFloat {
        header + min(max(list, 40), maxListHeight) + footerHeight
    }

    // MARK: Corps
    // La forme noire et l'animation sont gérées par PanelController (Core Animation) ;
    // ici, seulement le contenu, calé en haut à droite de la fenêtre.

    var body: some View {
        content
            .frame(width: Blob.panelWidth, height: model.geo.expandedHeight, alignment: .top)
            .padding(.top, Blob.margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .environment(\.colorScheme, .dark)
            .onPreferenceChange(HeaderHeightKey.self) { h in if h > 0 { model.headerHeight = h } }
            .onPreferenceChange(ListHeightKey.self) { h in if h > 0 { model.listHeight = h } }
            .onChange(of: model.focusToken) { _, _ in focusInput() }
            .onChange(of: model.selection) { _, s in if s != nil { inputFocused = false } }
            .onChange(of: model.editingID) { _, id in
                if id != nil { DispatchQueue.main.async { editFocused = true } }
            }
    }

    // MARK: Contenu

    private var content: some View {
        let open = store.tasks.filter { !$0.done }
        let done = store.tasks.filter { $0.done }
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                ProjectBar(projects: ProjectStore.shared, store: store, model: model)
                inputBar
            }
            .measure(HeaderHeightKey.self)
            if open.isEmpty && done.isEmpty {
                emptyState
                    .frame(height: Self.emptyHeight)
                    .measure(ListHeightKey.self)
            } else {
                list(open: open, done: done)
            }
            Spacer(minLength: 0)
            footer(open: open.count)
        }
    }

    private var captured: Bool { model.flash == L("Noté ✓") }

    private var inputBar: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle().fill(captured ? Color.green.opacity(0.18) : Color.white.opacity(0.08))
                Image(systemName: captured ? "checkmark" : "plus")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(captured ? Color.green : Color.white.opacity(0.75))
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 24, height: 24)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: captured)

            TextField(L("Une idée, un bug, un fix…"), text: $model.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 14.5))
                .lineLimit(1...8)
                .focused($inputFocused)
                .padding(.top, 3)

            if !model.draft.isEmpty {
                Keycap("⏎")
                    .padding(.top, 3)
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .animation(.easeOut(duration: 0.12), value: model.draft.isEmpty)
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(inputFocused ? 0.085 : 0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(inputFocused ? 0.13 : 0.05))
        )
        .animation(.easeOut(duration: 0.15), value: inputFocused)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 16))
                .foregroundStyle(.white.opacity(0.35))
            Text(L("Esprit clair."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Text(L("La prochaine idée va ici."))
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.3))
        }
        .frame(maxWidth: .infinity)
    }

    private func list(open: [TaskItem], done: [TaskItem]) -> some View {
        let items = open + done
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if !open.isEmpty {
                        sectionHeader(L("À faire"), open.count)
                        ForEach(Array(open.enumerated()), id: \.element.id) { i, t in
                            row(t, index: i).id(t.id)
                        }
                    }
                    if !done.isEmpty {
                        sectionHeader(L("Fait"), done.count)
                        ForEach(Array(done.enumerated()), id: \.element.id) { i, t in
                            row(t, index: open.count + i).id(t.id)
                        }
                    }
                }
                .padding(.bottom, 8)
                .measure(ListHeightKey.self)
                .animation(.spring(response: 0.32, dampingFraction: 0.85), value: items)
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: Self.maxListHeight)
            .onChange(of: model.selection) { _, s in
                if let s, s < items.count {
                    withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(items[s].id) }
                }
            }
        }
    }

    private func sectionHeader(_ title: String, _ count: Int) -> some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.9)
                .foregroundStyle(.white.opacity(0.35))
            Text("\(count)")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.white.opacity(0.07)))
            Spacer()
        }
        .padding(.horizontal, 22)
        .frame(height: Self.sectionHeight, alignment: .bottom)
        .padding(.bottom, 2)
    }

    private func row(_ t: TaskItem, index: Int) -> some View {
        let selected = model.selection == index
        let editing = model.editingID == t.id
        return HStack(alignment: .top, spacing: 10) {
            Button { model.toggle(t.id) } label: { CheckCircle(done: t.done, urgent: t.urgent) }
                .buttonStyle(.plain)
                .padding(.top, 1)

            if editing {
                TextField("", text: $model.editText, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .lineLimit(1...10)
                    .focused($editFocused)
            } else {
                Text(t.title)
                    .font(.system(size: 13.5))
                    .lineLimit(selected ? 12 : 4)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .strikethrough(t.done, color: .white.opacity(0.25))
                    .foregroundStyle(t.done ? Color.white.opacity(0.3) : Color.white.opacity(0.92))

                if !t.tags.isEmpty {
                    VStack(alignment: .trailing, spacing: 3) {
                        ForEach(t.tags, id: \.self) { TagPill(tag: $0, dimmed: t.done) }
                    }
                    .fixedSize()
                }

                if selected {
                    Button { model.delete(t.id) } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                    .help(L("Supprimer (⌫)"))
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(minHeight: 32)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(selected ? 0.1 : 0))
        )
        .overlay(alignment: .leading) {
            Capsule()
                .fill(t.urgent && !t.done ? Color.orange : Color.white.opacity(0.8))
                .frame(width: 3, height: selected ? 14 : 0)
                .offset(x: -1.5)
                .opacity(selected ? 1 : 0)
        }
        .animation(.easeOut(duration: 0.12), value: selected)
        .padding(.vertical, 1)
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
        // Survoler une tâche la sélectionne : espace pour cocher, ⌫ pour supprimer, sans cliquer.
        // (Pas pendant que tu écris, pour ne pas te voler le focus.)
        .onHover { inside in
            if inside {
                model.hoveredID = t.id
                if model.editingID == nil, model.draft.isEmpty {
                    model.selection = index
                    model.selectionByHover = true
                }
            } else {
                if model.hoveredID == t.id { model.hoveredID = nil }
                // La souris quitte la tâche : la sélection du survol s'efface (petit délai pour
                // ne pas clignoter quand on passe directement à la tâche voisine).
                guard model.selectionByHover, model.selection == index else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    if model.selectionByHover, model.selection == index, model.hoveredID == nil {
                        model.focusInput()
                    }
                }
            }
        }
        .onTapGesture {
            model.selection = index
            model.selectionByHover = false
        }
    }

    private func footer(open: Int) -> some View {
        HStack(spacing: 5) {
            if let f = model.flash {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text(f).foregroundStyle(.white.opacity(0.75))
            } else {
                Text(open == 0 ? L("Tout est fait") : L("%d à faire", open))
                    .foregroundStyle(.white.opacity(0.4))
            }
            Spacer(minLength: 8)
            ForEach(Array(hints.enumerated()), id: \.offset) { i, h in
                if i > 0 { Spacer().frame(width: 5) }
                Keycap(h.0)
                Text(h.1).foregroundStyle(.white.opacity(0.35))
            }
            Spacer().frame(width: 6)
            iconButton(model.pinned ? "pin.fill" : "pin", active: model.pinned, help: L("Garder ouvert (⌘P)")) {
                model.onTogglePin?()
            }
            iconButton("gearshape", active: false, help: L("Réglages (⌘,)")) { model.onOpenSettings?() }
        }
        .font(.system(size: 11, weight: .medium, design: .rounded))
        .lineLimit(1)
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .frame(height: Self.footerHeight)
        .overlay(alignment: .top) {
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.horizontal, 14)
        }
    }

    private func iconButton(_ symbol: String, active: Bool, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(active ? Color.white : Color.white.opacity(0.4))
                .rotationEffect(symbol.hasPrefix("pin") ? .degrees(45) : .zero)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.white.opacity(active ? 0.14 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var hints: [(String, String)] {
        if model.editingID != nil { return [("⏎", L("valider")), ("esc", L("annuler"))] }
        if model.selection == nil { return [("⇧⏎", L("ligne")), ("↓", L("liste"))] }
        return [("␣", L("cocher")), ("⏎", L("éditer")), ("⌫", L("suppr."))]
    }

    private func focusInput() {
        inputFocused = true
        // macOS sélectionne tout le texte quand un champ prend le focus : on place le curseur à la fin.
        DispatchQueue.main.async {
            if let tv = model.window?.firstResponder as? NSTextView {
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
            }
        }
    }
}

// MARK: - Barre des projets

/// Les projets en pastilles, en haut du panneau : clic pour changer, + pour en créer,
/// clic droit pour renommer / retirer. ⌃⇥ et ⌘1…9 au clavier.
struct ProjectBar: View {
    @ObservedObject var projects: ProjectStore
    @ObservedObject var store: TaskStore
    @ObservedObject var model: PanelModel
    @FocusState private var nameFocused: Bool
    @State private var newName = ""
    @State private var renameText = ""
    @State private var hovered: UUID?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(projects.projects) { p in
                        Group {
                            if model.renamingProjectID == p.id {
                                nameField($renameText) {
                                    projects.rename(p.id, to: renameText)
                                    model.renamingProjectID = nil
                                    model.focusInput()
                                }
                            } else {
                                pill(p)
                            }
                        }
                        .id(p.id)
                    }
                    if model.addingProject {
                        nameField($newName, placeholder: L("Nom du projet")) { commitAdd() }.id("new")
                    } else {
                        plusButton
                    }
                }
                .padding(.horizontal, 12)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: projects.activeID)
            }
            .scrollIndicators(.never)
            .onChange(of: projects.activeID) { _, id in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id) }
            }
            .onChange(of: model.addingProject) { _, on in
                if on { withAnimation { proxy.scrollTo("new") } }
            }
        }
        .frame(height: 28)
        .padding(.top, 12)
    }

    private func pill(_ p: Project) -> some View {
        let active = p.id == projects.activeID
        let isHovered = hovered == p.id
        let count = active ? store.openCount : (projects.counts[p.id] ?? 0)
        return HStack(spacing: 5) {
            Text(p.displayName)
                .font(.system(size: 12, weight: active ? .semibold : .medium))
                .lineLimit(1)
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .opacity(active ? 0.55 : 0.8)
            }
        }
        .foregroundStyle(.white.opacity(active ? 0.95 : isHovered ? 0.75 : 0.45))
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Capsule().fill(Color.white.opacity(active ? 0.12 : isHovered ? 0.05 : 0)))
        .contentShape(Capsule())
        .onHover { h in hovered = h ? p.id : (hovered == p.id ? nil : hovered) }
        .onTapGesture { projects.select(p.id) }
        .contextMenu {
            Button(L("Renommer")) {
                renameText = p.name
                model.renamingProjectID = p.id
            }
            Button(L("Changer le fichier…")) {
                UserDefaults.standard.set(SettingsSection.projects.rawValue, forKey: "settingsSection")
                model.onOpenSettings?()
            }
            Divider()
            Button(L("Retirer de Dotch"), role: .destructive) { projects.remove(p.id) }
                .disabled(projects.projects.count < 2)
        }
        .help(active ? p.path : L("Changer de projet (⌃⇥)"))
    }

    private var plusButton: some View {
        Button {
            newName = ""
            model.addingProject = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.white.opacity(0.06)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(L("Nouveau projet"))
    }

    private func nameField(_ text: Binding<String>, placeholder: String = "", commit: @escaping () -> Void) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .frame(width: 120)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Capsule().fill(Color.white.opacity(0.08)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.25)))
            .focused($nameFocused)
            .onSubmit(commit)
            .onAppear { DispatchQueue.main.async { nameFocused = true } }
    }

    private func commitAdd() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { projects.add(name: name) }
        model.addingProject = false
        model.focusInput()
    }
}

// MARK: - Petits composants

struct CheckCircle: View {
    let done: Bool
    let urgent: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(urgent && !done ? Color.orange.opacity(0.15) : .clear)
            Circle()
                .strokeBorder(urgent && !done ? Color.orange : Color.white.opacity(done ? 0 : 0.32), lineWidth: 1.5)
            Circle()
                .fill(Color.white.opacity(0.85))
                .scaleEffect(done ? 1 : 0.3)
                .opacity(done ? 1 : 0)
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(.black)
                .scaleEffect(done ? 1 : 0.4)
                .opacity(done ? 1 : 0)
        }
        .frame(width: 16, height: 16)
        .contentShape(Circle().inset(by: -6))
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: done)
    }
}

struct TagPill: View {
    let tag: String
    let dimmed: Bool

    private static let palette: [Color] = [
        Color(red: 0.40, green: 0.85, blue: 0.78), // menthe
        Color(red: 0.68, green: 0.60, blue: 1.00), // lavande
        Color(red: 1.00, green: 0.56, blue: 0.70), // rose
        Color(red: 0.45, green: 0.72, blue: 1.00), // bleu
        Color(red: 1.00, green: 0.80, blue: 0.40), // ambre
        Color(red: 0.58, green: 0.88, blue: 0.50), // vert
    ]

    private var color: Color {
        let h = tag.lowercased().unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return Self.palette[h % Self.palette.count]
    }

    var body: some View {
        Text(tag)
            .font(.system(size: 10.5, weight: .medium, design: .rounded))
            .foregroundStyle(color.opacity(dimmed ? 0.4 : 1))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(dimmed ? 0.06 : 0.15)))
    }
}

struct Keycap: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(key)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.6))
            .padding(.horizontal, 4)
            .frame(minWidth: 17, minHeight: 17)
            .background(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(Color.white.opacity(0.09))
            )
    }
}
