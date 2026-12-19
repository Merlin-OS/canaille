<p align="center"><img src="docs/icon.png" width="180" alt="Un raton laveur masqué avec un sac de butin"></p>

# Canaille 🦝

Un raton laveur voleur s'installe sur ton Mac et fait des bêtises.

## Installer

```bash
curl -fsSL https://raw.githubusercontent.com/Merlin-OS/canaille/main/install.sh | bash
```

La même commande met à jour vers la dernière version. macOS 13 ou plus récent, Apple Silicon et Intel.

## Ce qu'il fait

- met des traces de pattes boueuses partout sur l'écran
- laisse des traces de pattes dès qu'il court
- va chercher sa compagne : ils reviennent à deux et font parfois des petits
- fait la sieste, et râle si tu approches la souris
- peint le bureau en traces arc-en-ciel
- vole une (fausse) fenêtre et file la cacher
- tape de courtes bêtises au clavier (désactivé par défaut)
- t'apporte des petits mots
- lance une « mise à jour du raton » qui ne finit jamais
- renverse des poubelles, d'où sortent des bébés ratons
- vole ta souris pendant 3 secondes (un clic la libère)
- ouvre un chantier, construit un dossier et y enferme tout ton bureau, jusqu'à ce que tu quittes l'app
- crie quand tu tapes sur ton Mac (portables Apple Silicon dotés de l'accéléromètre), avec des cris différents à chaque fois
- à chaque lancement, il **déchire l'écran** et surgit du trou

Le vol de souris, le chantier et le copieur de clavier n'arrivent jamais au hasard, sauf si tu les autorises dans le panneau.

## Mode discret

L'app ne se voit nulle part : ni dans le Dock, ni dans la barre des menus. Tout passe par deux raccourcis clavier secrets, qui marchent partout, même l'app cachée, **sans aucune autorisation macOS** :

| Raccourci | Effet |
|-----------|-------|
| **⌃⌥⌘H** | endort le raton : **ferme l'app et remet le bureau en place** |
| **⌃⌥⌘G** | ouvre le panneau : toutes les options et toutes les actions |

Depuis le panneau tu peux déclencher chaque bêtise, régler le son et les tapes, autoriser le vol de souris et le chantier au hasard, changer les deux raccourcis, afficher une icône 🦝 dans la barre des menus si tu préfères, et quitter.

Les raccourcis sont un secret partagé, pas une vraie serrure : qui les connaît ouvre le panneau. Le panneau s'affiche tout seul au premier lancement pour que tu les notes.

**Tu as oublié le raccourci ?** Rouvre simplement Canaille depuis le Finder : le panneau réapparaît.

Pour ajouter tes propres mots, le panneau ouvre le dossier des `.txt`.

## Le chantier et tes fichiers

Le raton déplace tes fichiers, il n'en supprime et n'en écrase aucun. Tout revient quand tu quittes l'app, avec « Rendre le bureau » ou avec « Tout nettoyer ».
Si l'app est tuée ou que le Mac s'éteint d'un coup, rouvre-la : elle rend tout dès le lancement.

macOS demande deux autorisations la première fois : l'accès au bureau, et le contrôle du Finder pour remettre les icônes à leur place exacte. Sans la seconde, les fichiers reviennent, mais le Finder choisit leur position.
Enregistre tes fichiers ouverts avant, et évite de le lancer si un programme travaille dans un dossier du bureau.

En dernier recours, à la main (remplace le nom du dossier) :

```bash
cd ~/Desktop && chflags nouchg "Butin (pas touche)" && chmod 700 "Butin (pas touche)"
```

## Ce qu'il ne fait pas

Aucune connexion réseau, aucune donnée collectée, aucun micro, pas de lancement au démarrage.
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
Pour le chantier, ajoute `--bureau /chemin/vers/un/faux/bureau` afin de ne pas toucher au tien.

## Publier une version

Change le numéro dans `VERSION`, commite, puis pousse le tag correspondant (`v0.2.0`, par exemple). GitHub Actions compile et publie la release.

## Crédits

Inspiré de l'idée de [Desktop Goose](https://samperson.itch.io/desktop-goose) de Sam Chiet. Projet indépendant : le code, le dessin et les sons sont originaux. Licence MIT.
