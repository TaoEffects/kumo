#!/bin/sh
# Installe Kumo : prend Firefox ESR chez Mozilla, vérifie chaque empreinte, puis construit l'app sur ce Mac.
# Un Firefox déjà installé et ses données ne sont pas touchés : Kumo a son propre profil.
set -e
cd "$(dirname "$0")"
V=153.9.0esr; F="https://releases.mozilla.org/pub/firefox/releases/$V/mac"; M=https://addons.mozilla.org/firefox/downloads/file
[ "$(uname -s)" = Darwin ] || { echo "Kumo demande un Mac."; exit 1; }
xcode-select -p >/dev/null 2>&1 || { echo "Il manque les outils d'Apple. Lance : xcode-select --install, puis recommence."; exit 1; }
mkdir -p telechargements app
prendre() { # adresse, fichier, empreinte
  [ "$(shasum -a 256 "$2" 2>/dev/null | cut -d' ' -f1)" = "$3" ] && return
  echo "Je prends $(basename "$2")…"
  curl -fL --proto '=https' --proto-redir '=https' --retry 2 -# -o "$2.part" "$1"
  [ "$(shasum -a 256 "$2.part" | cut -d' ' -f1)" = "$3" ] || { rm -f "$2.part"; echo "ARRÊT : l'empreinte de $2 est différente."; exit 1; }
  mv "$2.part" "$2"
}
prendre "$F/fr/Firefox%20$V.dmg" telechargements/firefox.dmg 0d2d2df3f9f3451e0c2006fa422bd20677ca63d8e08ce307d27c0911917d54f9
prendre "$F/xpi/en-US.xpi" telechargements/en-US.xpi 5fcf9211e5ade23df5f745fcbbfca569b4bd4f8b866610132782317f0000858a
prendre "$F/xpi/ja-JP-mac.xpi" telechargements/ja-JP-mac.xpi 6b5da86622bb6853a501bb845953c83e73fa2824506ed8c15a156ff9d665e73a
prendre "$M/5456990/ublock_origin-1.78.2.xpi" telechargements/ublock.xpi 8e2ab7a53250b3543318fe5bf98c5017333296b5d24d6070add67142818d10fe
prendre "$M/5146682/10ten_ja_reader-1.29.0.xpi" telechargements/10ten.xpi a24cac3457060a541ec886218b363f57c891fcd880f84275dd9c7972cb0758d7
# Pour enregistrer une vidéo ou un son (puces Apple seulement). SANS_OUTILS=1 : sans, l'app est plus légère.
[ -n "$SANS_OUTILS" ] || [ "$(uname -m)" != arm64 ] || [ -f telechargements/outils/VERSIONS.txt ] || scripts/outils.sh
D=$(mktemp -d); trap 'hdiutil detach -quiet "$D" 2>/dev/null; rmdir "$D" 2>/dev/null' EXIT
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$D" telechargements/firefox.dmg
codesign --verify --deep -R '=anchor apple generic and certificate leaf[subject.OU] = "43AQ936H96"' "$D/Firefox.app" || { echo "ARRÊT : ce Firefox n'est pas signé par Mozilla."; exit 1; }
KUMO_BASE="$D/Firefox.app" scripts/assembler.sh
