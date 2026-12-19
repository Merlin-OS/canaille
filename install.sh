#!/bin/bash
# Installe (ou met à jour) Canaille. Avec --uninstall : la supprime.
set -euo pipefail

# Arrêt propre : l'app rend d'abord le bureau, ce qui peut prendre quelques secondes.
stop() {
  pkill -x Canaille || return 0
  for _ in $(seq 60); do
    pgrep -x Canaille >/dev/null || return 0
    sleep 0.5
  done
  echo "Canaille ne s'arrête pas. Quitte-la depuis l'icône 🦝, puis recommence." >&2
  exit 1
}

main() {
  local base="https://github.com/Merlin-OS/canaille/releases/latest/download"
  local dir="$HOME/Applications"
  local app="$dir/Canaille.app"

  [ "$(uname)" = Darwin ] || { echo "Canaille ne marche que sur Mac." >&2; exit 1; }

  local data="$HOME/Library/Application Support/Canaille"

  if [ "${1:-}" = --uninstall ]; then
    stop
    # Un bureau encore embarqué ? On le rend avant de supprimer quoi que ce soit.
    if [ -e "$data/bureau.json" ]; then
      "$app/Contents/MacOS/Canaille" --restore || true
      [ ! -e "$data/bureau.json" ] || { echo "Le bureau n'a pas pu être rendu : rien n'a été supprimé. Ouvre Canaille, puis « Rendre le bureau »." >&2; exit 1; }
    fi
    rm -rf "$app" "$data"
    defaults delete io.github.merlin-os.canaille >/dev/null 2>&1 || true
    echo "Le raton est parti, sans rien voler."
    return
  fi

  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  echo "Téléchargement du raton…"
  curl -fsSL "$base/Canaille.zip" -o "$TMP/Canaille.zip"
  curl -fsSL "$base/Canaille.zip.sha256" -o "$TMP/Canaille.zip.sha256"
  (cd "$TMP" && shasum -a 256 -c Canaille.zip.sha256 >/dev/null) || { echo "Téléchargement corrompu, rien n'a été installé." >&2; exit 1; }
  ditto -x -k "$TMP/Canaille.zip" "$TMP/app"
  codesign --verify --strict "$TMP/app/Canaille.app"

  stop
  mkdir -p "$dir"
  rm -rf "$app"
  mv "$TMP/app/Canaille.app" "$app"
  open "$app"
  echo "Installé. Le raton est lâché 🦝  —  ⌃⌥⌘G ouvre le panneau, ⌃⌥⌘H l'endort."
}

main "$@"
