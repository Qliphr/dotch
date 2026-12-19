# Publier une version

1. Mets à jour `VERSION` (ex. `0.2.0`) et commit.
2. Pousse un tag : `git tag v0.2.0 && git push origin v0.2.0`.
3. La GitHub Action **Release** compile, signe, notarise (si les secrets sont là),
   et publie `Dotch-0.2.0.dmg`, `Dotch.dmg` et le `sha256` dans une release.
4. Mets à jour le cask Homebrew (voir `packaging/homebrew/`).

En local : `Scripts/release.sh` produit le même `.dmg` dans `dist/`.

## Secrets GitHub pour la signature et la notarisation

Il faut un compte Apple Developer (99 $/an) et un certificat **Developer ID Application**.

| Secret | Contenu |
|---|---|
| `DEVELOPER_ID_P12` | Le certificat exporté en `.p12`, encodé en base64 (`base64 -i cert.p12 \| pbcopy`) |
| `DEVELOPER_ID_P12_PASSWORD` | Le mot de passe du `.p12` |
| `DEVELOPER_ID` | `Developer ID Application: Ton Nom (TEAMID)` |
| `APPLE_ID` | Ton identifiant Apple |
| `APPLE_TEAM_ID` | L'identifiant d'équipe (10 caractères) |
| `APPLE_APP_PASSWORD` | Un mot de passe spécifique à l'app (appleid.apple.com) |

Sans ces secrets, la release est quand même publiée, mais signée ad hoc :
macOS affichera « développeur non identifié » à la première ouverture.
