#!/bin/sh
# Prépare Kumo léger pour les Releases : rien de personnel, chemins de compilation neutralisés. publier-leger.sh version
set -e
cd "$(dirname "$0")/.."; export LC_ALL=C; PUBLIC=1 nuage/assembler.sh ipad; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; A="$D/Kumo-leger.app"; cp -Rc app/Kumo-leger.app "$A"
mkdir -p "$A/Contents/Resources/licences"; cp nuage/moteur/licences/* nuage/moteur/LISEZMOI.md "$A/Contents/Resources/licences/"
N=$(basename "$HOME"); R=$(printf %s "$N" | tr -c x x)
grep -rlaF "$HOME/" "$A" 2>/dev/null | while read -r f; do perl -pi -e "s{/Users/\Q$N\E(?=/)}{/Users/$R}g" "$f"; done
s(){ codesign -f -s - --preserve-metadata=identifier,entitlements,flags "$1" 2>/dev/null; } # du plus profond au plus large, droits gardés
find "$A/Contents/Frameworks" -type f -path '*/Helpers/*' -perm +111 | while read -r f; do s "$f"; done
for f in "$A"/Contents/Frameworks/*.dylib; do s "$f"; done; for f in JavaScriptCore WebGPU WebInspectorUI WebCore WebKitLegacy WebKit; do s "$A/Contents/Frameworks/$f.framework"; done
for f in "$A"/Contents/XPCServices/*.xpc; do s "$f"; done; s "$A"; codesign --verify --deep --strict "$A"
! grep -rqaF "$HOME/" "$A" 2>/dev/null || { echo "ARRÊT : il reste un chemin personnel"; exit 1; }
[ "$(cat "$A/Contents/Resources/safari/pages/raccourcis.json")" = "[]" ] || { echo "ARRÊT : raccourcis personnels"; exit 1; }
mkdir -p app/publier; rm -f "app/publier/Kumo-leger-iPad-$1.zip"; ditto -c -k --keepParent "$A" "app/publier/Kumo-leger-iPad-$1.zip"
( cd app/publier; shasum -a 256 "Kumo-leger-iPad-$1.zip" | tee "Kumo-leger-iPad-$1.zip.sha256" )
