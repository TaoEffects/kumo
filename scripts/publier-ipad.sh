#!/bin/sh
# Prépare Kumo-iPad (les deux moteurs) pour les Releases : rien de personnel, chemins de compilation neutralisés. publier-ipad.sh version
set -e
cd "$(dirname "$0")/.."; export LC_ALL=C; PUBLIC=1 scripts/assembler-ipad.sh; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; A="$D/Kumo.app"; cp -Rc app/Kumo-iPad.app "$A"
mkdir -p "$A/Contents/Resources/licences"; cp nuage/moteur/licences/* nuage/moteur/LISEZMOI.md "$A/Contents/Resources/licences/"
N=$(basename "$HOME"); R=$(printf %s "$N" | tr -c x x); grep -rlaF "$HOME/" "$A" 2>/dev/null > "$D/changes" || true
while read -r f; do perl -pi -e "s{/Users/\Q$N\E(?=/)}{/Users/$R}g" "$f"; done < "$D/changes"
# Les archives tassées cachent leur contenu à grep : on regarde dedans.
python3 - "$A/Contents/Resources" "/Users/$N/" "/Users/$R/" <<'P'
import sys,os
exec(open("scripts/tasser.py").read().split('for f in ("omni.ja"')[0]); r,a,b=sys.argv[1],sys.argv[2].encode(),sys.argv[3].encode()
for f in ("omni.ja","browser/omni.ja"):
    p=os.path.join(r,f); l=lire(open(p,"rb").read()); n=sum(a in x[4] for x in l)
    if n: l=[(*x[:4],x[4].replace(a,b)) for x in l]; d=ecrire(l); assert lire(d)==l; open(p,"wb").write(d)
    print(f"{f} : {n} fichiers nettoyés")
P
# Signer du plus profond au plus large, en gardant les droits de chacun. Jamais « --deep » : il effacerait ceux du moteur de Safari.
s(){ codesign -f -s - --preserve-metadata=identifier,entitlements,flags "$1" 2>/dev/null; }
while read -r f; do ! file "$f" | grep -q Mach-O || s "$f"; done < "$D/changes"
while read -r f; do d=$(dirname "$f"); while [ "$d" != "$A" ] && [ "$d" != / ]; do case "$d" in *.framework|*.xpc|*.app) echo "$d";; esac; d=$(dirname "$d"); done; done < "$D/changes" | sort -u | awk '{print length, $0}' | sort -rn | cut -d' ' -f2- | while read -r b; do s "$b"; done
s "$A"; codesign --verify --deep --strict "$A"
! grep -rqaF "$HOME/" "$A" 2>/dev/null || { echo "ARRÊT : il reste un chemin personnel"; exit 1; }
[ "$(cat "$A/Contents/Resources/safari/pages/raccourcis.json")" = "[]" ] && ! grep -q 'defaultPref("kumo.raccourcis", "\[\[' "$A/Contents/Resources/kumo.cfg" || { echo "ARRÊT : raccourcis personnels"; exit 1; }
W="$A/Contents/XPCServices"; for x in "$W"/*WebContent*.xpc; do codesign -d --entitlements - "$x" 2>/dev/null | grep -q jit || { echo "ARRÊT : le moteur a perdu ses droits"; exit 1; }; done
mkdir -p app/publier; rm -f "app/publier/Kumo-iPad-$1.zip"; ditto -c -k --norsrc --noextattr --keepParent "$A" "app/publier/Kumo-iPad-$1.zip"; ( cd app/publier; shasum -a 256 "Kumo-iPad-$1.zip" | tee "Kumo-iPad-$1.zip.sha256" )
