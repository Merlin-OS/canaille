<p align="center"><img src="docs/icon.png" width="180" alt="Un raton laveur masqué avec un sac de butin"></p>

# Canaille 🦝

Un raton laveur voleur s'installe sur ton Mac et fait des bêtises.

## Installer

```bash
curl -fsSL https://raw.githubusercontent.com/Merlin-OS/canaille/main/install.sh | bash
```

La même commande met à jour vers la dernière version. macOS 13 ou plus récent, Apple Silicon et Intel.

## Ce qu'il fait

- met de la boue partout sur l'écran
- t'apporte des petits mots
- lance une « mise à jour du raton » qui ne finit jamais
- renverse des poubelles, d'où sortent des bébés ratons
- vole ta souris pendant 3 secondes (désactivé au hasard par défaut, un clic la libère)

Tout se pilote depuis l'icône 🦝 de la barre des menus : déclencher une bêtise, muet, pause, nettoyer, quitter.
Icône introuvable ? Rouvre l'app : elle propose de quitter.

Pour ajouter tes propres mots, choisis « Ouvrir le dossier des mots… » et déposes-y des fichiers `.txt`.

## Ce qu'il ne fait pas

Aucune connexion réseau, aucune donnée collectée, aucune permission demandée, pas de lancement au démarrage.
L'app n'est pas notarisée par Apple : elle est compilée par GitHub Actions à partir du code de ce repo.

Ne l'installe que sur ton Mac, ou sur celui de quelqu'un qui est d'accord.

## Désinstaller

```bash
curl -fsSL https://raw.githubusercontent.com/Merlin-OS/canaille/main/install.sh | bash -s -- --uninstall
```

## Ajouter un troll

1. Crée un fichier dans `Sources/Canaille/Trolls/` avec une classe qui suit le protocole `Troll`.
2. Inscris-la dans `TrollCatalog.all` (`Sources/Canaille/Troll.swift`). Elle apparaît toute seule dans le menu.
3. Compile et teste :

```bash
scripts/build.sh && dist/Canaille.app/Contents/MacOS/Canaille --selftest
```

Pour le voir tout de suite : `dist/Canaille.app/Contents/MacOS/Canaille --demo boue` (avec l'`id` de ton troll).

## Publier une version

Change le numéro dans `VERSION`, commite, puis pousse le tag correspondant (`v0.2.0`, par exemple). GitHub Actions compile et publie la release.

## Crédits

Inspiré de l'idée de [Desktop Goose](https://samperson.itch.io/desktop-goose) de Sam Chiet. Projet indépendant : le code, le dessin et les sons sont originaux. Licence MIT.
