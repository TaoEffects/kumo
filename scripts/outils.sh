#!/bin/sh
# Récupère yt-dlp, deno et ffmpeg depuis leurs sources, vérifie les empreintes, et les range dans telechargements/outils.
# « outils.sh yt-dlp » ne met à jour que yt-dlp, qui change souvent. Rien n'est remplacé si une empreinte diffère.
set -e
cd "$(dirname "$0")/.."
O=telechargements/outils; mkdir -p $O/licences
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
prendre() { curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o "$T/$2" "$1"; }
# empreinte FICHIER LISTE NOM : compare le fichier à la ligne NOM de la liste publiée.
empreinte() {
  attendu=$(awk -v n="$3" '{ sub(/^\*/, "", $2) } $2 == n { print tolower($1); exit }' "$T/$2")
  vrai=$(shasum -a 256 "$T/$1" | cut -d' ' -f1)
  [ ${#attendu} = 64 ] && [ "$attendu" = "$vrai" ] || { echo "ARRÊT : empreinte de $3 différente (attendue : ${attendu:-aucune}, reçue : $vrai)" >&2; exit 1; }
  echo "$3 : empreinte bonne"
}
poser() { chmod 755 "$T/$1"; xattr -c "$T/$1" 2>/dev/null || true; mv -f "$T/$1" "$O/$1"; }

# yt-dlp : la version officielle en dossier (yt-dlp_macos.zip). Le fichier unique se redéballe à chaque lancement : 3,4 s contre 0,2 s.
# On ne garde que la partie Apple Silicon, et un seul Python au lieu de quatre copies : 130 Mo deviennent environ 50.
G=https://github.com/yt-dlp/yt-dlp
V=$(curl -fsSLI --proto '=https' -o /dev/null -w '%{url_effective}' $G/releases/latest); V=${V##*/}
prendre $G/releases/download/$V/yt-dlp_macos.zip yt-dlp.zip
prendre $G/releases/download/$V/SHA2-256SUMS sommes-yt
empreinte yt-dlp.zip sommes-yt yt-dlp_macos.zip
mkdir "$T/yt-dlp"; unzip -qo "$T/yt-dlp.zip" -d "$T/yt-dlp"
( cd "$T/yt-dlp/_internal"; F=$(cd Python.framework/Versions && ls -d 3.*)
  rm -rf Python Python.framework/Python Python.framework/Resources Python.framework/Versions/Current
  ln -s $F Python.framework/Versions/Current; ln -s Versions/Current/Python Python.framework/Python; ln -s Python.framework/Versions/$F/Python Python
  [ ! -d Python.framework/Versions/$F/Resources ] || ln -s Versions/Current/Resources Python.framework/Resources
  find . -type f \( -name '*.so' -o -name '*.dylib' -o -name Python \) | while read -r f; do
    [ "$(lipo -archs "$f")" = arm64 ] || { lipo "$f" -thin arm64 -output "$f.mince" && mv "$f.mince" "$f"; }
  done )
[ "$("$T/yt-dlp/yt-dlp_macos" --no-config --version)" = "$V" ] || { echo "ARRÊT : yt-dlp ne démarre pas" >&2; exit 1; }
prendre https://raw.githubusercontent.com/yt-dlp/yt-dlp/$V/LICENSE l1 && mv "$T/l1" $O/licences/yt-dlp.txt
mv "$T/yt-dlp/_internal/THIRD_PARTY_LICENSES.txt" $O/licences/yt-dlp-contenu.txt
rm -rf $O/yt-dlp; mv "$T/yt-dlp" $O/yt-dlp

if [ "$1" != yt-dlp ]; then
  # deno : le petit moteur JavaScript que yt-dlp demande pour YouTube.
  # QuickJS-ng essayé le 2026-12-31 : 1,4 Mo au lieu de 80, mais environ 5 s de plus par appel dans l'app,
  # et il laisse le code de YouTube lire les fichiers, alors que deno l'enferme.
  G=https://github.com/denoland/deno
  V=$(curl -fsSLI --proto '=https' -o /dev/null -w '%{url_effective}' $G/releases/latest); V=${V##*/}
  N=deno-aarch64-apple-darwin.zip
  prendre $G/releases/download/$V/$N $N
  prendre $G/releases/download/$V/$N.sha256sum sommes-deno
  empreinte $N sommes-deno $N
  unzip -qo "$T/$N" deno -d "$T"
  prendre https://raw.githubusercontent.com/denoland/deno/$V/LICENSE.md l3 && mv "$T/l3" $O/licences/deno.txt
  poser deno

  # ffmpeg : le serveur de Martin Riedl, le seul trouvé qui donne à la fois une version récente pour Apple Silicon,
  # sans bibliothèque à part, une empreinte publiée et la signature Apple de son auteur (KU3N25YGLU).
  # L'empreinte vient du même serveur que le fichier : la signature Apple est donc vérifiée en plus.
  G=https://ffmpeg.martin-riedl.de
  prendre $G/ page
  B=$(grep -oE '/download/macos/arm64/[0-9]+_[0-9.]+/ffmpeg\.zip"' "$T/page" | tr -d '"' | sort -V | tail -1)
  [ -n "$B" ] || { echo "ARRÊT : ffmpeg introuvable sur $G" >&2; exit 1; }
  prendre $G$B ffmpeg.zip
  prendre $G$B.sha256 sommes-ff
  empreinte ffmpeg.zip sommes-ff ffmpeg.zip
  unzip -qo "$T/ffmpeg.zip" ffmpeg -d "$T"
  codesign --verify --strict -R '=anchor apple generic and certificate leaf[subject.OU] = "KU3N25YGLU"' "$T/ffmpeg" || { echo "ARRÊT : ffmpeg n'est pas signé par son auteur" >&2; exit 1; }
  prendre $G${B%ffmpeg.zip}versions.txt l4 && mv "$T/l4" $O/licences/ffmpeg-contenu.txt
  prendre https://raw.githubusercontent.com/FFmpeg/FFmpeg/master/COPYING.GPLv3 l5 && mv "$T/l5" $O/licences/ffmpeg.txt
  poser ffmpeg
fi

{
  echo "yt-dlp $($O/yt-dlp/yt-dlp_macos --no-config --version)"
  $O/deno --version | head -1
  $O/ffmpeg -version | head -1 | cut -d' ' -f1-3
} > $O/VERSIONS.txt
cat $O/VERSIONS.txt; du -sh $O/yt-dlp $O/deno $O/ffmpeg $O
