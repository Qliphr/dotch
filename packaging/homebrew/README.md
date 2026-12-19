# Homebrew

Pour proposer `brew install --cask Qliphr/tap/dotch` :

1. Crée un dépôt public `Qliphr/homebrew-tap`.
2. Copie `dotch.rb` dans `Casks/dotch.rb` de ce dépôt.
3. À chaque release, mets à jour `version` et `sha256`
   (le fichier `Dotch-<version>.dmg.sha256` est joint à la release).

Note : Homebrew refuse de plus en plus les apps non notarisées. Notarise l'app
(voir `Scripts/release.sh`) avant de publier le cask.
