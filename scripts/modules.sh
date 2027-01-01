#!/bin/sh
# Découpe Kumo en morceaux pour l'installateur : chacun se prend ou se laisse. modules.sh Kumo.app dossier version   (l'app doit être assemblée avec PUBLIC=1)
set -e
cd "$(dirname "$0")/.."; export LC_ALL=C; A="$(cd "$1" && pwd)"; mkdir -p "$2"; D="$(cd "$2" && pwd)"; V="$3"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; X="distribution/extensions/{59812185-ea92-4cca-8ab7-cfcacee81281}.xpi"
[ "$(cat "$A/Contents/Resources/safari/pages/raccourcis.json")" = "[]" ] && ! grep -q 'defaultPref("kumo.raccourcis", "\[\[' "$A/Contents/Resources/kumo.cfg" || { echo "ARRÊT : raccourcis personnels dans l'app (il faut PUBLIC=1)"; exit 1; }
cp -Rc "$A" "$T/Kumo.app"; cd "$T/Kumo.app/Contents"; rm -rf _CodeSignature
# Les chemins de compilation ne regardent personne.
N=$(basename "$HOME"); R=$(printf %s "$N" | tr -c x x); grep -rlaF "$HOME/" . 2>/dev/null | while read -r f; do perl -pi -e "s{/Users/\Q$N\E(?=/)}{/Users/$R}g" "$f"; case "$f" in */kumo-js) codesign -f -s - --entitlements "$OLDPWD/nuage/mac/js.plist" "$f" 2>/dev/null;; *) ! file "$f" | grep -q Mach-O || codesign -f -s - --preserve-metadata=entitlements "$f" 2>/dev/null;; esac; done
! grep -rqaF "$HOME/" . 2>/dev/null || { echo "ARRÊT : il reste un chemin personnel"; exit 1; }
bouger() { m=$1; shift; for f in "$@"; do [ -e "$f" ] || continue; mkdir -p "$T/$m/Contents/$(dirname "$f")"; mv "$f" "$T/$m/Contents/$f"; done; }
bouger dixten "Resources/$X"; bouger ublock Resources/safari/ubol.zip; bouger video Resources/outils; bouger safari MacOS/Kumo-safari Resources/safari Resources/cle; bouger base MacOS/kumo Info.plist PkgInfo Resources/kumo.icns Resources/document.icns
for l in Resources/*.lproj; do bouger base "$l"; done; cd "$T"; mv Kumo.app/Contents firefox-contenu; mkdir -p firefox; mv firefox-contenu firefox/Contents
printf '{"version":"%s","modules":{' "$V" > "$D/modules.json"; s=""
for m in base safari firefox video dixten ublock; do [ -d "$T/$m" ] || continue; f="kumo-$V-$m.zip"; rm -f "$D/$f"; ( cd "$T/$m"; ditto -c -k --norsrc --noextattr . "$D/$f" )
  printf '%s"%s":{"fichier":"%s","sha256":"%s","octets":%s,"pese":%s}' "$s" $m "$f" "$(shasum -a 256 "$D/$f" | cut -d' ' -f1)" "$(stat -f %z "$D/$f")" "$(( $(du -sk "$T/$m" | cut -f1) * 1024 ))" >> "$D/modules.json"; s=","; done
printf '}}\n' >> "$D/modules.json"; python3 - "$D/modules.json" <<'P'
import json,sys
for k,v in json.load(open(sys.argv[1]))["modules"].items(): print("%-8s %6.1f Mo à prendre, %6.1f installé" % (k, v["octets"]/1048576, v["pese"]/1048576))
P
