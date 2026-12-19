<p align="center">
  <img src="docs/icon.png" width="128" alt="Icône de Dotch">
</p>

<h1 align="center">Dotch</h1>

<p align="center">
  <b>Une petite encoche au bord de l'écran de ton Mac, qui attrape tes idées pendant que tu codes.</b><br>
  Tu la survoles, tu tapes, <kbd>⏎</kbd>. Tu es déjà de retour dans ton terminal.
</p>

<p align="center">
  <a href="https://github.com/Qliphr/dotch/releases/latest">Télécharger</a> ·
  <a href="README.md">English</a>
</p>

---

En plein code, une idée arrive : un bug à corriger, une fonctionnalité, un refacto. Ouvrir Linear ou Notion casse ton flow, alors tu ne la notes pas, et elle est perdue.

**Dotch, c'est le chemin le plus court entre « tiens, il faudrait… » et « c'est noté ».** Un petit point noir vit au bord droit de l'écran. Survole-le et il se transforme en panneau ; ou fais <kbd>⌥</kbd> <kbd>Espace</kbd> depuis n'importe où, tape, <kbd>⏎</kbd>. C'est noté, et ton app n'a jamais perdu le focus.

## Fonctionnalités

- **Capture sans friction** : raccourci global ou survol, tu tapes, <kbd>⏎</kbd>.
- **Du Markdown tout simple** : des lignes `- [ ]` dans un fichier à toi, lisible par Claude Code, git, Obsidian…
- **Fait pour Claude Code** : pointe un projet vers un `TODO.md` dans ton repo ; Claude peut lire, ajouter et cocher des tâches, Dotch relit le fichier en direct.
- **Projets** : un fichier par projet, <kbd>⌃</kbd> <kbd>⇥</kbd> ou <kbd>⌘</kbd> <kbd>1…9</kbd> pour changer.
- **Tout au clavier**, **#tags** en pastilles de couleur, `!` pour l'urgent (le point devient orange).
- **Nettoyage auto** des tâches faites (de 1 s à 1 jour), datées au format Obsidian Tasks.
- **Mode travail** : masque le point hors travail (<kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>D</kbd>), l'icône de la barre des menus reste là.
- **Natif et léger** : Swift, AppKit, Core Animation. Pas de compte, pas de serveur, pas de pistage. Français et anglais.

## Installer

Télécharge `Dotch.dmg` dans les [Releases](https://github.com/Qliphr/dotch/releases/latest), ouvre-le et glisse **Dotch** dans **Applications**.

Depuis les sources (macOS 14+, outils en ligne de commande Xcode) :

```bash
git clone https://github.com/Qliphr/dotch.git
cd dotch
./build.sh
open build/Dotch.app
```

Puis **Réglages → Général → Lancer au démarrage**.

## Raccourcis

| Où | Touches | Action |
|---|---|---|
| Partout | <kbd>⌥</kbd> <kbd>Espace</kbd> | Capturer une idée (le panneau se ferme après <kbd>⏎</kbd>) |
| Partout | <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>Espace</kbd> | Ouvrir la liste |
| Partout | <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>D</kbd> | Activer / couper le mode travail |
| Saisie | <kbd>⏎</kbd> / <kbd>⇧</kbd> <kbd>⏎</kbd> | Ajouter / nouvelle ligne dans la tâche |
| Saisie | <kbd>↓</kbd> | Aller dans la liste |
| Liste | <kbd>↑</kbd> <kbd>↓</kbd> | Naviguer (le survol sélectionne aussi) |
| Liste | <kbd>Espace</kbd> | Cocher / décocher |
| Liste | <kbd>⏎</kbd> | Éditer |
| Liste | <kbd>⌫</kbd> · <kbd>⌘</kbd> <kbd>Z</kbd> | Supprimer · annuler |
| Liste | <kbd>⌘</kbd> <kbd>C</kbd> | Copier la tâche (à coller dans Claude Code) |
| Liste | <kbd>⌥</kbd> <kbd>↑</kbd> <kbd>↓</kbd> | Déplacer la tâche |
| Panneau | <kbd>⌃</kbd> <kbd>⇥</kbd> · <kbd>⌘</kbd> <kbd>1…9</kbd> | Projet suivant · aller au projet n° |
| Panneau | <kbd>⌘</kbd> <kbd>P</kbd> | Garder le panneau ouvert |
| Panneau | <kbd>⌘</kbd> <kbd>,</kbd> | Réglages |
| Panneau | <kbd>Échap</kbd> | Fermer |

Les raccourcis globaux se changent dans **Réglages → Raccourcis**.

## Avec Claude Code

Chaque projet est un fichier Markdown. Mets-en un dans ton repo et parle-en à Claude, par exemple dans `~/.claude/CLAUDE.md` :

```markdown
Mes idées et bugs pour ce projet sont dans ./TODO.md (format `- [ ] tâche`).
Quand je dis « prends la prochaine tâche », lis ce fichier, fais la première
tâche non cochée, puis coche-la.
```

## Licence

[MIT](LICENSE). Design de l'encoche et des réglages inspiré de [codenotch](https://github.com/vinzdg/codenotch) (MIT).
