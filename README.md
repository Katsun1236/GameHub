# Game Hub & Extracteur (`GameHub` / `GameHub`)

Launcher moderne inspiré de **Click&Craft** & **Néon Courrier** + extracteur d'archives en 1 clic.

## Lancement portable & distribution

- **Lancer** : double-clique simplement sur **`GameHub.exe`** (aucune installation requise, fonctionne depuis n'importe quel dossier ou clé USB, même après déplacement).
- **Générer une archive de release** : exécute **`scripts\Export-Release.bat`** (ou `.\scripts\Export-Release.ps1`) pour créer `dist\GameHub-Portable.zip` prêt à publier sur GitHub Releases, sans données personnelles ni clé API.
- **Architecture** :
  - `src/` : code source PowerShell, XAML et lanceurs C#
  - `scripts/` : scripts de build, assets et release
  - `assets/` : icônes, musiques, effets sonores (`sfx/`) et DLL précompilée (`GameHub.Core.dll`)
  - `data/` : données et réglages utilisateur (ignoré par Git)
- **Détection multi-PC** : les bibliothèques Steam, Epic Games, les dossiers de jeux (`E:\Jeux`, `D:\Jeux`, `C:\Jeux`, `%USERPROFILE%\Games`) et le Bureau Windows/OneDrive sont détectés automatiquement.

## Téléchargement / lancement

L'exécutable prêt à l'emploi se trouve dans **`dist\GameHub.exe`**.

- Double-clique dessus : il s'installe tout seul dans `%LOCALAPPDATA%\GameHub` puis lance l'application.
- Un raccourci **GameHub** est créé sur le Bureau et dans le menu Démarrer.
- Les données personnelles (favoris, jeux ajoutés à la main, images perso) sont conservées dans `%LOCALAPPDATA%\GameHub\data` et ne sont pas écrasées lors d'une mise à jour.
- Version allégée (sans musiques) : `.\Build-Installer.ps1 -Lite`.

## Fonctionnalités

- **Accueil cinématique** : fond d'écran plein écran, titre, phrase d'ambiance, bouton pilule `▶ Jouer` assorti aux couleurs du jeu, carrousel **Vos jeux** et rangée **Récemment joués & Favoris**.
- **Ajout manuel de jeux** : bouton `＋ Ajouter un jeu` dans la barre latérale ou la bibliothèque. Choisis un `.exe` (ou un dossier de jeu), donne-lui un nom, et il rejoint la bibliothèque. Un jeu ajouté à la main peut être retiré via `••• → 🗑 Retirer de la bibliothèque`.
- **Icônes automatiques** : l'icône de chaque jeu est extraite de son exécutable (ou du dossier choisi) et affichée sur les cartes, la fiche du jeu et l'écran de lancement. Les icônes générées sont conservées dans le dossier de données.
- **Recherche de musique dans le jeu** : si aucun thème n'est fourni, l'application scanne le dossier d'installation (dossiers `music`, `ost`, `soundtrack`, `audio`...) et choisit le morceau principal. Le résultat est mémorisé et peut être relancé via `••• → 🎵 Chercher la musique du jeu`.
- **Transition d'images propre** : l'ancienne bannière est effacée avant l'affichage de la nouvelle (fondu depuis le fond sombre). Plus de chevauchement entre deux jeux.
- **Musique culte automatique** : joue l'OST ou le thème officiel de chaque jeu sélectionné (`🔊 / 🔇` dans la barre latérale ; se coupe automatiquement au lancement du jeu).
- **Bibliothèque complète** : vue en grille de tous tes jeux avec recherche instantanée et filtre `★ Favoris`.
- **Extracteur → E:** : scanne `.zip`, `.rar` (y compris `.part1.rar`) et `.7z` sur `C:`, extrait vers `E:\Jeux` sans double-dossier, supprime la source après vérification et génère automatiquement le raccourci + artwork/musique.
- **Navigation fluide** : `←` / `→` (ou `↑` / `↓`) changent de jeu avec défilement animé, `Entrée` lance, `Échap` ferme les fenêtres. Les cartes grossissent au survol et le jeu sélectionné reste légèrement agrandi.

## Développement

- `GameHub.ps1` : fenêtre, navigation et interactions.
- `GameHub.Engine.ps1` : bibliothèque, assets, jeux manuels et extraction.
- `GameHub.xaml` : interface WPF.
- `Build-Installer.ps1` : construit l'exécutable unique dans `dist\GameHub.exe`.
- `tools\Launcher.cs` / `tools\Setup.cs` : lanceur installé et auto-extracteur.

Validation rapide :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\GameHub.ps1 -ValidateOnly
```
