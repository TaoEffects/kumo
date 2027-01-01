#!/bin/sh
# Récupère yt-dlp, construit kumo-js et ffmpeg depuis leurs sources, vérifie les empreintes, et les range dans telechargements/outils.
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
  # kumo-js : le moteur JavaScript de macOS, enfermé, pour le calcul que demande YouTube. 53 Ko au lieu des 80 Mo de deno.
  clang -fobjc-arc -O2 -w -arch $(uname -m) -mmacosx-version-min=12.0 nuage/mac/js.m -framework Foundation -framework JavaScriptCore -o "$T/kumo-js"; poser kumo-js
  codesign -f -s - --entitlements nuage/mac/js.plist $O/kumo-js 2>/dev/null
  # ffmpeg : construit ici, avec seulement ce qui sert. 6 Mo au lieu de 64.
  scripts/ffmpeg.sh; cp telechargements/ffmpeg/dist/ffmpeg "$T/ffmpeg"; poser ffmpeg; codesign -f -s - $O/ffmpeg 2>/dev/null
  cp telechargements/ffmpeg/dist/COPYING.LGPLv2.1 $O/licences/ffmpeg.txt; cp telechargements/ffmpeg/dist/LAME.txt $O/licences/lame.txt; rm -f $O/deno $O/licences/deno.txt $O/licences/ffmpeg-contenu.txt
fi

{
  echo "yt-dlp $($O/yt-dlp/yt-dlp_macos --no-config --version)"
  echo "kumo-js, sur JavaScriptCore (macOS)"
  $O/ffmpeg -version | head -1 | cut -d' ' -f1-3
} > $O/VERSIONS.txt
cat $O/VERSIONS.txt; du -sh $O/yt-dlp $O/kumo-js $O/ffmpeg $O
