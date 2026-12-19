#!/bin/bash
# Installe (ou met à jour) Canaille. Avec --uninstall : la supprime.
set -euo pipefail

main() {
  local base="https://github.com/Merlin-OS/canaille/releases/latest/download"
  local dir="$HOME/Applications"
  local app="$dir/Canaille.app"

  [ "$(uname)" = Darwin ] || { echo "Canaille ne marche que sur Mac." >&2; exit 1; }

  if [ "${1:-}" = --uninstall ]; then
    pkill -x Canaille || true
    rm -rf "$app" "$HOME/Library/Application Support/Canaille"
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

  pkill -x Canaille && sleep 1 || true
  mkdir -p "$dir"
  rm -rf "$app"
  mv "$TMP/app/Canaille.app" "$app"
  open "$app"
  echo "Installé dans $app. Pour le calmer : icône 🦝 dans la barre des menus."
}

main "$@"
