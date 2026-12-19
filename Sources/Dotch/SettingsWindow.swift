import AppKit
import SwiftUI
import Combine
import ServiceManagement

/// Réglages, stockés dans UserDefaults (domaine dev.dot.app).
final class Prefs: ObservableObject {
    static let shared = Prefs()
    private let d = UserDefaults.standard

    @Published var captureHotkey: String { didSet { d.set(captureHotkey, forKey: "captureHotkey") } }
    @Published var listHotkey: String { didSet { d.set(listHotkey, forKey: "listHotkey") } }
    @Published var workModeHotkey: String { didSet { d.set(workModeHotkey, forKey: "workModeHotkey") } }
    @Published var todoPath: String { didSet { d.set(todoPath, forKey: "todoPath") } }
    @Published var autoDeleteEnabled: Bool { didSet { d.set(autoDeleteEnabled, forKey: "autoDeleteEnabled") } }
    @Published var autoDeleteSeconds: Double { didSet { d.set(autoDeleteSeconds, forKey: "autoDeleteSeconds") } }
    @Published var language: String { didSet { d.set(language, forKey: "language") } }
    @Published var dotScale: Double { didSet { d.set(dotScale, forKey: "dotScale") } }
    @Published var showMenuBarIcon: Bool { didSet { d.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    /// Mode travail : le point est affiché au bord de l'écran.
    @Published var workMode: Bool {
        didSet {
            d.set(workMode, forKey: "workMode")
            // Sans point ni icône, Dotch serait introuvable : l'icône reste alors affichée.
            if !workMode && !showMenuBarIcon { showMenuBarIcon = true }
        }
    }
    @Published var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != (SMAppService.mainApp.status == .enabled) else { return }
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSSound.beep()
                FileHandle.standardError.write("Dotch: login item: \(error)\n".data(using: .utf8)!)
            }
        }
    }
    /// Vrai pendant qu'on enregistre un raccourci : les raccourcis globaux sont suspendus.
    @Published var recording = false

    private init() {
        Settings.register()
        captureHotkey = d.string(forKey: "captureHotkey")!
        listHotkey = d.string(forKey: "listHotkey")!
        workModeHotkey = d.string(forKey: "workModeHotkey")!
        todoPath = d.string(forKey: "todoPath")!
        autoDeleteEnabled = d.bool(forKey: "autoDeleteEnabled")
        autoDeleteSeconds = d.double(forKey: "autoDeleteSeconds")
        language = d.string(forKey: "language")!
        dotScale = d.double(forKey: "dotScale")
        showMenuBarIcon = d.bool(forKey: "showMenuBarIcon")
        workMode = d.bool(forKey: "workMode")
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var bag = Set<AnyCancellable>()

    override init() {
        super.init()
        // Pas de barre de menus : ⌘W et Échap ferment la fenêtre à la main.
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let w = self?.window, e.window === w, !Prefs.shared.recording else { return e }
            let cmdW = e.modifierFlags.contains(.command) && e.charactersIgnoringModifiers?.lowercased() == "w"
            if cmdW || e.keyCode == 53 { w.performClose(nil); return nil }
            if e.modifierFlags.contains(.command) {
                let edit: [String: Selector] = ["c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
                                                "x": #selector(NSText.cut(_:)), "a": #selector(NSText.selectAll(_:)),
                                                "z": Selector(("undo:"))]
                if let a = edit[e.charactersIgnoringModifiers?.lowercased() ?? ""],
                   NSApp.sendAction(a, to: nil, from: nil) { return nil }
            }
            return e
        }
        Prefs.shared.$language
            .sink { [weak self] _ in DispatchQueue.main.async { self?.window?.title = L("Réglages de Dotch") } }
            .store(in: &bag)
    }

    func show() {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: SettingsView.width, height: SettingsView.height),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered, defer: false
            )
            w.title = L("Réglages de Dotch")
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            // La forme arrondie est dessinée par le contenu : la fenêtre elle-même est transparente.
            w.isOpaque = false
            w.backgroundColor = .clear
            w.appearance = NSAppearance(named: .darkAqua)
            w.hasShadow = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView())
            w.center()
            window = w
        }
        guard let w = window else { return }
        // Toujours sur le bureau (Space) où tu te trouves, pas celui où la fenêtre était avant.
        w.collectionBehavior.insert(.moveToActiveSpace)
        bringToFront(w)
        // Depuis macOS 14, l'activation est une simple demande que le système peut refuser
        // (clic dans la barre des menus pendant qu'une autre app est active) : on réessaie.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            if !NSApp.isActive || !w.isKeyWindow { self?.bringToFront(w) }
        }
    }

    private func bringToFront(_ w: NSWindow) {
        let front = NSWorkspace.shared.frontmostApplication
        if let front, front != NSRunningApplication.current {
            // Activation « cédée » par l'app au premier plan : acceptée par macOS.
            NSRunningApplication.current.activate(from: front, options: [.activateAllWindows])
        }
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
    }
}

// MARK: - Palette

private enum SP {
    static let window = Color(red: 0.055, green: 0.055, blue: 0.063)
    static let sidebar = Color(red: 0.086, green: 0.086, blue: 0.094)
    static let card = Color.white.opacity(0.045)
    static let hairline = Color.white.opacity(0.07)
    static let edge = Color.white.opacity(0.09)
    static let selected = Color.white.opacity(0.10)
    static let hovered = Color.white.opacity(0.05)
}

enum SettingsSection: String, CaseIterable, Identifiable {
    case shortcuts, tasks, projects, appearance, general
    var id: String { rawValue }

    var title: String {
        switch self {
        case .shortcuts: return L("Raccourcis")
        case .tasks: return L("Tâches")
        case .projects: return L("Projets")
        case .appearance: return L("Apparence")
        case .general: return L("Général")
        }
    }

    var subtitle: String {
        switch self {
        case .shortcuts: return L("Ouvrir Dotch sans lâcher le clavier.")
        case .tasks: return L("Quand les tâches faites s'en vont.")
        case .projects: return L("Un fichier de tâches par projet.")
        case .appearance: return L("Le point au bord de l'écran, et la langue.")
        case .general: return L("Démarrage et application.")
        }
    }

    var symbol: String {
        switch self {
        case .shortcuts: return "command"
        case .tasks: return "checklist"
        case .projects: return "folder"
        case .appearance: return "circle.lefthalf.filled"
        case .general: return "gearshape"
        }
    }
}

// MARK: - Vue

struct SettingsView: View {
    static let width: CGFloat = 720
    static let height: CGFloat = 480
    static let sidebarWidth: CGFloat = 196
    static let cornerRadius: CGFloat = 20
    static let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"

    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var projects = ProjectStore.shared
    @AppStorage("settingsSection") private var selection: SettingsSection = .shortcuts // retenue d'une fois sur l'autre
    @Namespace private var selectionSpace

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            ZStack {
                pane(selection)
                    .id(selection)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 6)),
                        removal: .opacity
                    ))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .animation(.easeOut(duration: 0.22), value: selection)
            .clipped()
        }
        // Reconstruit tout quand la langue change (les pickers gardent sinon leurs anciens libellés).
        .id(prefs.language)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SP.window)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(SP.edge, lineWidth: 1)
        }
        .environment(\.colorScheme, .dark)
        .tint(.white)
        .ignoresSafeArea()
    }

    // MARK: Barre latérale

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 44) // la bande des feux tricolores

            HStack(spacing: 10) {
                DotMark()
                VStack(alignment: .leading, spacing: 1) {
                    Text("Dotch").font(.system(size: 14, weight: .semibold))
                    Text(L("Réglages")).font(.system(size: 11)).foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)

            VStack(spacing: 2) {
                ForEach(SettingsSection.allCases) { section in
                    SidebarRow(section: section, selected: selection == section, namespace: selectionSpace) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { selection = section }
                    }
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            QuitRow()
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            Text("v\(Self.appVersion)")
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundStyle(.white.opacity(0.28))
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
        }
        .frame(width: Self.sidebarWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(SP.sidebar)
        .overlay(alignment: .trailing) { SP.hairline.frame(width: 1) }
    }

    // MARK: Pages

    private func pane(_ section: SettingsSection) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(section.title)
                    .font(.system(size: 19, weight: .semibold))
                Text(section.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(.horizontal, 26)
            .padding(.top, 30)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)

            SP.hairline.frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    switch section {
                    case .shortcuts: shortcutsPane
                    case .tasks: tasksPane
                    case .projects: projectsPane
                    case .appearance: appearancePane
                    case .general: generalPane
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
            }
            .scrollIndicators(.never)
        }
        .buttonStyle(PillButtonStyle())
    }

    @ViewBuilder private var shortcutsPane: some View {
        Group_(L("Partout")) {
            Row(L("Capturer une idée"), L("Le panneau se referme après ⏎.")) {
                HotkeyRecorder(spec: $prefs.captureHotkey)
            }
            Divider_()
            Row(L("Ouvrir la liste")) { HotkeyRecorder(spec: $prefs.listHotkey) }
            Divider_()
            Row(L("Activer / couper le mode travail"), L("Affiche ou retire le point au bord de l'écran.")) {
                HotkeyRecorder(spec: $prefs.workModeHotkey)
            }
        }
        Group_(L("Dans le panneau")) {
            let items: [([String], String)] = [
                (["⇧", "⏎"], L("Nouvelle ligne dans la tâche")),
                (["␣"], L("Cocher la tâche survolée")),
                (["⌫"], L("Supprimer la tâche survolée")),
                (["⌘", "Z"], L("Annuler la suppression")),
                (["⌘", "P"], L("Garder le panneau ouvert")),
                (["⌃", "⇥"], L("Projet suivant")),
                (["⌘", "1…9"], L("Aller au projet n°")),
                (["⌘", ","], L("Réglages")),
            ]
            ForEach(items.indices, id: \.self) { i in
                if i > 0 { Divider_() }
                Row(items[i].1) { KeyChips(items[i].0, dim: true) }
            }
        }
    }

    @ViewBuilder private var tasksPane: some View {
        Group_(L("Effacement")) {
            Row(L("Effacer automatiquement"), L("Les tâches cochées disparaissent d'elles-mêmes")) {
                Toggle("", isOn: $prefs.autoDeleteEnabled.animation(.easeOut(duration: 0.2)))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }
            if prefs.autoDeleteEnabled {
                Divider_()
                VStack(spacing: 10) {
                    HStack {
                        Text(L("Après")).font(.system(size: 13))
                        Spacer()
                        Text(AutoDelete.format(prefs.autoDeleteSeconds))
                            .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.1)))
                            .contentTransition(.numericText())
                            .animation(.snappy(duration: 0.15), value: prefs.autoDeleteSeconds)
                    }
                    StepSlider(index: delayIndex, count: AutoDelete.steps.count)
                    HStack {
                        Text("1 s")
                        Spacer()
                        Text(L("1 jour"))
                    }
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.35))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder private var projectsPane: some View {
        Group_(L("Projets")) {
            ForEach(Array(projects.projects.enumerated()), id: \.element.id) { i, p in
                if i > 0 { Divider_() }
                projectRow(p)
            }
        }
        HStack {
            Button(L("Nouveau projet")) { projects.add(name: L("Nouveau projet")) }
            Spacer()
        }
        Text(L("Astuce : mets le fichier dans le dossier de ton app (ex. ~/code/mon-app/TODO.md) pour que Claude Code le trouve. Dans le panneau : ⌃⇥ pour changer de projet, ⌘1…9 pour y aller directement."))
            .font(.system(size: 11.5))
            .foregroundStyle(.white.opacity(0.42))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    private func projectRow(_ p: Project) -> some View {
        let active = p.id == projects.activeID
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Circle()
                    .fill(active ? Color.white : Color.white.opacity(0.18))
                    .frame(width: 7, height: 7)
                TextField(L("Nom du projet"), text: Binding(
                    get: { p.name },
                    set: { projects.rename(p.id, to: $0) }
                ))
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .medium))
                Spacer()
                if active {
                    Text(L("Actif"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.45))
                } else {
                    Button(L("Activer")) { projects.select(p.id) }
                }
                Button(role: .destructive) { projects.remove(p.id) } label: { Image(systemName: "trash") }
                    .disabled(projects.projects.count < 2)
                    .help(L("Retirer de Dotch (le fichier est conservé)"))
            }
            HStack(spacing: 8) {
                Text(p.path)
                    .font(.system(size: 11.5, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.06)))
                    .textSelection(.enabled)
                Button(L("Changer")) {
                    if let path = pickTaskFile(startingAt: p.url) { projects.setPath(p.id, to: path) }
                }
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([p.url])
                } label: { Image(systemName: "folder") }
                .help(L("Afficher dans le Finder"))
            }
            .padding(.leading, 15)
        }
        .padding(14)
    }

    @ViewBuilder private var appearancePane: some View {
        Group_(L("Point")) {
            DotPreview(scale: prefs.dotScale)
                .padding(12)
            Divider_()
            Row(L("Taille du point")) {
                PillPicker(selection: $prefs.dotScale, options: [
                    (0.8, L("Petit")), (1.0, L("Normal")), (1.3, L("Grand")),
                ])
            }
        }
        Group_(L("Langue")) {
            Row(L("Langue de l'interface")) {
                PillPicker(selection: $prefs.language, options: [
                    ("system", L("Système")), ("fr", "Français"), ("en", "English"),
                ])
            }
        }
    }

    @ViewBuilder private var generalPane: some View {
        Group_(L("Affichage")) {
            Row(L("Mode travail"), L("Affiche le point au bord de l'écran. Les raccourcis marchent toujours.")) {
                Toggle("", isOn: $prefs.workMode.animation(.easeOut(duration: 0.2)))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }
            Divider_()
            Row(L("Icône dans la barre des menus"),
                prefs.workMode ? L("Avec le nombre de tâches à faire.")
                               : L("Toujours affichée quand le mode travail est coupé.")) {
                Toggle("", isOn: $prefs.showMenuBarIcon)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                    .disabled(!prefs.workMode)
            }
        }
        Group_(L("Démarrage")) {
            Row(L("Lancer au démarrage"), L("Dotch s'ouvre quand tu te connectes.")) {
                Toggle("", isOn: $prefs.launchAtLogin)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }
        }
        Group_(L("Application")) {
            Row(L("Version")) {
                Text(Self.appVersion).font(.system(size: 12).monospacedDigit()).foregroundStyle(.white.opacity(0.5))
            }
            Divider_()
            Row(L("Quitter Dotch"), L("Le point disparaît jusqu'au prochain lancement.")) {
                Button(L("Quitter"), role: .destructive) { NSApp.terminate(nil) }
            }
        }
    }

    /// Le curseur se déplace sur des crans (1 s, 2 s, 5 s … 1 h … 1 jour).
    private var delayIndex: Binding<Int> {
        Binding(
            get: { AutoDelete.nearestIndex(prefs.autoDeleteSeconds) },
            set: { prefs.autoDeleteSeconds = AutoDelete.steps[$0] }
        )
    }

    private func pickTaskFile(startingAt url: URL) -> String? {
        let panel = NSOpenPanel()
        panel.title = L("Fichier de tâches")
        panel.message = L("Choisis un fichier Markdown, ou un dossier (Dotch y créera TODO.md).")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = url.deletingLastPathComponent()
        guard panel.runModal() == .OK, var url = panel.url else { return nil }
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            url = url.appendingPathComponent("TODO.md")
        }
        return (url.path as NSString).abbreviatingWithTildeInPath
    }
}

// MARK: - Briques de mise en page

/// Un titre de groupe en petites capitales, puis une carte.
private struct Group_<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.9)
                .foregroundStyle(.white.opacity(0.38))
                .padding(.leading, 4)
            VStack(spacing: 0) { content }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SP.card))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(SP.hairline))
        }
    }
}

private struct Divider_: View {
    var body: some View { SP.hairline.frame(height: 1).padding(.leading, 14) }
}

private struct Row<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let trailing: Trailing
    init(_ title: String, _ subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.45))
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 14)
        .padding(.vertical, subtitle == nil ? 11 : 9)
        .frame(minHeight: 44)
    }
}

private struct SidebarRow: View {
    let section: SettingsSection
    let selected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: section.symbol)
                    .font(.system(size: 12.5, weight: .medium))
                    .frame(width: 18)
                    .foregroundStyle(.white.opacity(selected ? 0.95 : hovered ? 0.85 : 0.6))
                Text(section.title)
                    .font(.system(size: 13, weight: selected ? .medium : .regular))
                    .foregroundStyle(.white.opacity(selected ? 0.95 : hovered ? 0.9 : 0.75))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(LinearGradient(colors: [.white.opacity(0.11), .white.opacity(0.06)],
                                             startPoint: .top, endPoint: .bottom))
                        .matchedGeometryEffect(id: "selection", in: namespace)
                } else if hovered {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(SP.hovered)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovered = h } }
    }
}

private struct QuitRow: View {
    @State private var hovered = false
    var body: some View {
        Button { NSApp.terminate(nil) } label: {
            HStack(spacing: 10) {
                Image(systemName: "power").font(.system(size: 12, weight: .medium)).frame(width: 18)
                Text(L("Quitter Dotch")).font(.system(size: 13))
                Spacer()
            }
            .foregroundStyle(hovered ? Color(red: 1, green: 0.42, blue: 0.4) : .white.opacity(0.5))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(hovered ? SP.hovered : .clear))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovered = h } }
    }
}

/// Le logo : l'icône de l'app (la mascotte).
private struct DotMark: View {
    var body: some View {
        Image(nsImage: AppIconArt.rounded(size: 64))
            .resizable()
            .interpolation(.high)
            .frame(width: 30, height: 30)
            .overlay(RoundedRectangle(cornerRadius: 30 * 0.225, style: .continuous).strokeBorder(SP.edge))
    }
}

/// Un bout d'écran avec le point au bord : change de taille en direct.
private struct DotPreview: View {
    let scale: Double
    var body: some View {
        let s = CGFloat(scale)
        let w = 13 * s, h = 46 * s
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(red: 0.13, green: 0.25, blue: 0.27), Color(red: 0.05, green: 0.09, blue: 0.11)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                EdgeBlob(width: w, height: h, centerY: geo.size.height / 2, radius: 10 * s, fillet: 7 * s)
                    .fill(Color.black)
                Circle().fill(.white)
                    .frame(width: 7 * s, height: 7 * s)
                    .position(x: geo.size.width - w / 2, y: geo.size.height / 2)
            }
        }
        .frame(height: 96)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: scale)
    }
}

// MARK: - Contrôles

/// Les touches d'un raccourci, dessinées une par une.
struct KeyChips: View {
    let keys: [String]
    var dim = false
    init(_ keys: [String], dim: Bool = false) {
        self.keys = keys
        self.dim = dim
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(keys.indices, id: \.self) { i in
                Text(keys[i])
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(dim ? 0.65 : 0.9))
                    .padding(.horizontal, 6)
                    .frame(minWidth: 22, minHeight: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(dim ? 0.07 : 0.11))
                    )
                    .overlay(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.06))
                    }
            }
        }
    }
}

/// Sélecteur en pilules, avec une surbrillance qui glisse.
private struct PillPicker<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let (value, label) = options[i]
                let on = selection == value
                Text(label)
                    .font(.system(size: 12, weight: on ? .semibold : .medium))
                    .foregroundStyle(.white.opacity(on ? 0.95 : 0.5))
                    .padding(.horizontal, 11)
                    .frame(height: 24)
                    .background {
                        if on {
                            Capsule().fill(Color.white.opacity(0.15)).matchedGeometryEffect(id: "pill", in: ns)
                        }
                    }
                    .contentShape(Capsule())
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selection = value }
                    }
            }
        }
        .padding(2)
        .background(Capsule().fill(Color.white.opacity(0.06)))
        .overlay(Capsule().strokeBorder(SP.hairline))
    }
}

/// Curseur à crans, dessiné comme le reste.
private struct StepSlider: View {
    @Binding var index: Int
    let count: Int

    var body: some View {
        GeometryReader { geo in
            let knob: CGFloat = 16
            let usable = geo.size.width - knob
            let x = { (i: Int) -> CGFloat in CGFloat(i) / CGFloat(count - 1) * usable + knob / 2 }
            let mid = geo.size.height / 2
            ZStack(alignment: .topLeading) {
                Capsule().fill(Color.white.opacity(0.1))
                    .frame(width: geo.size.width, height: 4)
                    .position(x: geo.size.width / 2, y: mid)
                Capsule().fill(Color.white.opacity(0.85))
                    .frame(width: x(index), height: 4)
                    .position(x: x(index) / 2, y: mid)
                ForEach(0..<count, id: \.self) { i in
                    Circle().fill(Color.white.opacity(i <= index ? 0 : 0.25))
                        .frame(width: 3, height: 3)
                        .position(x: x(i), y: mid)
                }
                Circle().fill(Color.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                    .position(x: x(index), y: mid)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let t = (v.location.x - knob / 2) / usable
                let i = Int((t * CGFloat(count - 1)).rounded())
                let clamped = min(max(i, 0), count - 1)
                if clamped != index { index = clamped }
            })
        }
        .frame(height: 22)
        .animation(.snappy(duration: 0.12), value: index)
    }
}

/// Boutons en pilule : plus clairs au survol, un peu plus petits pendant l'appui.
struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { PillButtonBody(configuration: configuration) }
}

private struct PillButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var hovered = false

    var body: some View {
        let destructive = configuration.role == .destructive
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(destructive ? Color(red: 1, green: 0.42, blue: 0.4) : .white.opacity(hovered ? 1 : 0.9))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.2 : hovered ? 0.14 : 0.08)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(hovered ? 0.16 : 0.09)))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovered = h } }
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Enregistre le prochain raccourci tapé (avec au moins ⌘, ⌥ ou ⌃).
struct HotkeyRecorder: View {
    @Binding var spec: String
    @State private var recording = false
    @State private var monitor: Any?
    @State private var pulse = false
    @State private var hovered = false

    var body: some View {
        Button(action: start) {
            Group {
                if recording {
                    Text(L("Tape le raccourci…"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .overlay(Capsule().strokeBorder(Color.white.opacity(pulse ? 0.7 : 0.25), lineWidth: 1.5))
                        .onAppear {
                            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
                        }
                } else {
                    KeyChips(HotKey.displayParts(spec))
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(hovered ? 0.07 : 0)))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(recording ? L("Échap pour annuler") : L("Cliquer pour changer"))
    }

    private func start() {
        guard !recording else { return }
        recording = true
        pulse = false
        Prefs.shared.recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 { stop(); return nil }
            let f = e.modifierFlags
            guard f.contains(.command) || f.contains(.option) || f.contains(.control),
                  let key = HotKey.name(for: e.keyCode) else {
                NSSound.beep()
                return nil
            }
            var parts: [String] = []
            if f.contains(.control) { parts.append("ctrl") }
            if f.contains(.option) { parts.append("opt") }
            if f.contains(.shift) { parts.append("shift") }
            if f.contains(.command) { parts.append("cmd") }
            parts.append(key)
            spec = parts.joined(separator: "+")
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        Prefs.shared.recording = false
    }
}
