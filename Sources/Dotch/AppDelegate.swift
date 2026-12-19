import AppKit
import Combine

enum Settings {
    static let defaults = UserDefaults.standard

    static func register() {
        defaults.register(defaults: [
            "captureHotkey": "opt+space",
            "listHotkey": "opt+shift+space",
            "workModeHotkey": "ctrl+opt+cmd+d",
            "todoPath": "~/Dotch/TODO.md",
            "dotY": 0.5,
            "autoDeleteEnabled": true,
            "autoDeleteSeconds": 86400.0,
            "language": "system",
            "dotScale": 1.0,
            "showMenuBarIcon": true,
            "workMode": true,
        ])
    }

    static var todoURL: URL {
        let raw = defaults.string(forKey: "todoPath") ?? "~/Dotch/TODO.md"
        return URL(fileURLWithPath: (raw as NSString).expandingTildeInPath)
    }
    static var dotY: Double {
        get { defaults.double(forKey: "dotY") }
        set { defaults.set(newValue, forKey: "dotY") }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Prefs.shared
    private var store: TaskStore!
    private var panel: PanelController!
    private var dot: DotController!
    private var menuBar: MenuBarController!
    private let settings = SettingsWindowController()
    private var hotKeys: [HotKey] = []
    private var bag = Set<AnyCancellable>()
    /// Empêche App Nap : Dotch attend le survol en arrière-plan et doit réagir sans saccade.
    private var activity: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
            reason: "Le point et le panneau doivent s'animer sans délai"
        )
        store = TaskStore(url: Settings.todoURL)
        store.autoDelete = prefs.autoDeleteEnabled ? prefs.autoDeleteSeconds : nil
        panel = PanelController(store: store)
        dot = DotController(store: store)

        panel.anchor = { [unowned self] in self.dot.window.frame }
        panel.setDotVisible = { [unowned self] in self.dot.setVisible($0) }
        panel.openSettings = { [unowned self] in self.showSettings() }
        dot.onHover = { [unowned self] in self.panel.show(.hover) }
        dot.onClick = { [unowned self] in self.panel.toggle(.list) }
        dot.onDragBegan = { [unowned self] in self.panel.hide() }
        dot.onSettings = { [unowned self] in self.showSettings() }

        menuBar = MenuBarController(store: store)
        menuBar.onClick = { [unowned self] in self.showSettings() }
        menuBar.makeMenu = { [unowned self] in self.dot.makeMenu() }
        menuBar.setVisible(prefs.showMenuBarIcon)
        dot.setEnabled(prefs.workMode)

        registerHotkeys()
        observePrefs()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [unowned self] _ in self.dot.reposition() }

        if CommandLine.arguments.contains("--open") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.panel.show(.list) }
        }
        if CommandLine.arguments.contains("--demo") { // pour filmer l'animation
            let hover = CommandLine.arguments.contains("--hover")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self.panel.show(hover ? .hover : .list) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { self.panel.hide() }
        }
        if CommandLine.arguments.contains("--settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.showSettings() }
        }
    }

    private func showSettings() {
        panel.hide()
        settings.show()
    }

    private func observePrefs() {
        // @Published émet avant l'écriture : on applique au tour de boucle suivant.
        prefs.$captureHotkey.combineLatest(prefs.$listHotkey, prefs.$workModeHotkey, prefs.$recording)
            .dropFirst()
            .sink { [unowned self] _ in DispatchQueue.main.async { self.registerHotkeys() } }
            .store(in: &bag)
        prefs.$todoPath.dropFirst().removeDuplicates()
            .sink { [unowned self] _ in DispatchQueue.main.async { self.store.setURL(Settings.todoURL) } }
            .store(in: &bag)
        prefs.$autoDeleteEnabled.combineLatest(prefs.$autoDeleteSeconds).dropFirst()
            .sink { [unowned self] on, secs in self.store.autoDelete = on ? secs : nil }
            .store(in: &bag)
        prefs.$language.dropFirst()
            .sink { [unowned self] _ in DispatchQueue.main.async { self.registerHotkeys() } }
            .store(in: &bag)
        prefs.$workMode.dropFirst()
            .sink { [unowned self] on in
                if !on { self.panel.hide() }
                self.dot.setEnabled(on)
            }
            .store(in: &bag)
        prefs.$showMenuBarIcon.dropFirst()
            .sink { [unowned self] on in self.menuBar.setVisible(on) }
            .store(in: &bag)
        prefs.$dotScale.dropFirst()
            .sink { [unowned self] _ in DispatchQueue.main.async { self.dot.refresh() } }
            .store(in: &bag)
    }

    private func registerHotkeys() {
        hotKeys = [] // libère (et désenregistre) les anciens
        guard !prefs.recording else { return }
        var labels: [String] = []
        let bindings: [(String, String, () -> Void)] = [
            (L("Capturer"), prefs.captureHotkey, { [unowned self] in self.panel.toggle(.capture) }),
            (L("Voir la liste"), prefs.listHotkey, { [unowned self] in self.panel.toggle(.list) }),
            (L("Mode travail"), prefs.workModeHotkey, { Prefs.shared.workMode.toggle() }),
        ]
        for (name, spec, action) in bindings {
            if let hk = HotKey(spec, handler: action) {
                hotKeys.append(hk)
                labels.append(L("%@ : %@", name, hk.display))
            } else {
                labels.append(L("⚠︎ %@ : %@ indisponible", name, HotKey.pretty(spec)))
            }
        }
        dot.shortcutLabels = labels
    }
}
