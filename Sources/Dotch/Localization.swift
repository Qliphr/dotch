import Foundation

/// Traduction minimaliste : la clé est le texte français, l'anglais est dans la table.
/// Réglage « language » : "system" (défaut), "fr" ou "en".
enum Lang {
    static var isFrench: Bool {
        switch UserDefaults.standard.string(forKey: "language") ?? "system" {
        case "fr": return true
        case "en": return false
        default: return (Locale.preferredLanguages.first ?? "en").hasPrefix("fr")
        }
    }

    static let english: [String: String] = [
        // Panneau
        "Une idée, un bug, un fix…": "An idea, a bug, a fix…",
        "Esprit clair.": "Clear mind.",
        "La prochaine idée va ici.": "Your next idea goes here.",
        "À faire": "To do",
        "Fait": "Done",
        "Supprimer (⌫)": "Delete (⌫)",
        "Tout est fait": "All done",
        "%d à faire": "%d to do",
        "Garder ouvert (⌘P)": "Keep open (⌘P)",
        "Réglages (⌘,)": "Settings (⌘,)",
        "valider": "save",
        "annuler": "cancel",
        "ligne": "new line",
        "liste": "list",
        "cocher": "check",
        "éditer": "edit",
        "suppr.": "delete",
        // Messages
        "Noté ✓": "Saved ✓",
        "Supprimé · ⌘Z pour annuler": "Deleted · ⌘Z to undo",
        "Restauré": "Restored",
        "Copié": "Copied",
        "Tâches faites effacées": "Done tasks cleared",
        "Épinglé": "Pinned",
        "Détaché": "Unpinned",
        // Menu du point
        "Ouvrir TODO.md": "Open TODO.md",
        "Afficher dans le Finder": "Show in Finder",
        "Réglages…": "Settings…",
        "Quitter Dotch": "Quit Dotch",
        "Capturer": "Capture",
        "Voir la liste": "Show list",
        "%@ : %@": "%@: %@",
        "⚠︎ %@ : %@ indisponible": "⚠︎ %@: %@ unavailable",
        "Espace": "Space",
        // Réglages
        "Réglages de Dotch": "Dotch Settings",
        "Réglages": "Settings",
        "Général": "General",
        "Effacer automatiquement": "Clear automatically",
        "Les tâches cochées disparaissent d'elles-mêmes": "Checked tasks disappear on their own",
        "Le fichier Markdown où vivent tes tâches": "The Markdown file your tasks live in",
        "Changer": "Change",
        "Aperçu": "Preview",
        "Raccourcis": "Shortcuts",
        "Ouvrir Dotch sans lâcher le clavier.": "Reach Dotch without leaving the keyboard.",
        "Où elles vivent, et quand elles s'en vont.": "Where they live, and when they go away.",
        "Le point au bord de l'écran, et la langue.": "The dot on the screen edge, and the language.",
        "Démarrage et application.": "Startup and app.",
        "Partout": "Everywhere",
        "Le panneau se referme après ⏎.": "The panel closes after ⏎.",
        "Dans le panneau": "In the panel",
        "Nouvelle ligne dans la tâche": "New line in the task",
        "Cocher la tâche survolée": "Check the hovered task",
        "Supprimer la tâche survolée": "Delete the hovered task",
        "Annuler la suppression": "Undo delete",
        "Effacement": "Clearing",
        "Point": "Dot",
        "Langue de l'interface": "Interface language",
        "Démarrage": "Startup",
        "Dotch s'ouvre quand tu te connectes.": "Dotch opens when you log in.",
        "Application": "App",
        "Version": "Version",
        "Le point disparaît jusqu'au prochain lancement.": "The dot goes away until the next launch.",
        "Quitter": "Quit",
        "Projets": "Projects",
        "Sans nom": "Untitled",
        "Nom du projet": "Project name",
        "Nouveau projet": "New project",
        "Renommer": "Rename",
        "Changer le fichier…": "Change file…",
        "Retirer de Dotch": "Remove from Dotch",
        "Retirer de Dotch (le fichier est conservé)": "Remove from Dotch (the file is kept)",
        "Changer de projet (⌃⇥)": "Switch project (⌃⇥)",
        "Un fichier de tâches par projet.": "One task file per project.",
        "Quand les tâches faites s'en vont.": "When done tasks go away.",
        "Actif": "Active",
        "Activer": "Activate",
        "Projet suivant": "Next project",
        "Aller au projet n°": "Go to project #",
        "Astuce : mets le fichier dans le dossier de ton app (ex. ~/code/mon-app/TODO.md) pour que Claude Code le trouve. Dans le panneau : ⌃⇥ pour changer de projet, ⌘1…9 pour y aller directement.":
            "Tip: put the file in your app's folder (e.g. ~/code/my-app/TODO.md) so Claude Code finds it. In the panel: ⌃⇥ to switch project, ⌘1…9 to jump straight to one.",
        "Affichage": "Display",
        "Mode travail": "Work mode",
        "Activer / couper le mode travail": "Toggle work mode",
        "Affiche ou retire le point au bord de l'écran.": "Shows or hides the dot on the screen edge.",
        "Affiche le point au bord de l'écran. Les raccourcis marchent toujours.":
            "Shows the dot on the screen edge. Shortcuts keep working.",
        "Toujours affichée quand le mode travail est coupé.": "Always shown while work mode is off.",
        "Icône dans la barre des menus": "Menu bar icon",
        "Avec le nombre de tâches à faire.": "With the number of tasks to do.",
        "Raccourcis globaux": "Global shortcuts",
        "Capturer une idée": "Capture an idea",
        "Ouvrir la liste": "Open the list",
        "Garder le panneau ouvert": "Keep the panel open",
        "⌘P dans le panneau": "⌘P in the panel",
        "Tâches": "Tasks",
        "Effacer automatiquement les tâches faites": "Automatically clear done tasks",
        "Après": "After",
        "1 jour": "1 day",
        "Fichier": "File",
        "Changer…": "Change…",
        "Fichier de tâches": "Task file",
        "Choisis un fichier Markdown, ou un dossier (Dotch y créera TODO.md).":
            "Pick a Markdown file, or a folder (Dotch will create TODO.md in it).",
        "Apparence": "Appearance",
        "Taille du point": "Dot size",
        "Petit": "Small",
        "Normal": "Normal",
        "Grand": "Large",
        "Langue": "Language",
        "Système": "System",
        "Lancer au démarrage": "Launch at login",
        "Tape le raccourci…": "Type the shortcut…",
        "Échap pour annuler": "Esc to cancel",
        "Cliquer pour changer": "Click to change",
    ]
}

func L(_ fr: String) -> String {
    Lang.isFrench ? fr : (Lang.english[fr] ?? fr)
}

func L(_ fr: String, _ args: CVarArg...) -> String {
    String(format: L(fr), arguments: args)
}

/// Délais proposés par le curseur « Effacer après ».
enum AutoDelete {
    static let steps: [TimeInterval] = [
        1, 2, 5, 10, 15, 30, 45,
        60, 120, 300, 600, 900, 1800,
        3600, 7200, 10800, 21600, 43200, 86400,
    ]

    static func nearestIndex(_ seconds: TimeInterval) -> Int {
        steps.indices.min { abs(steps[$0] - seconds) < abs(steps[$1] - seconds) } ?? 0
    }

    static func format(_ s: TimeInterval) -> String {
        let v = Int(s)
        if v >= 86400 { return L("1 jour") }
        if v >= 3600 { return "\(v / 3600) h" }
        if v >= 60 { return "\(v / 60) min" }
        return "\(v) s"
    }
}
