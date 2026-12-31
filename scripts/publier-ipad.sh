#!/bin/sh
# Prépare Kumo-iPad pour les Releases : rien de personnel, chemins de compilation neutralisés. publier-ipad.sh version
set -e
cd "$(dirname "$0")/.."; export LC_ALL=C
PUBLIC=1 scripts/assembler-ipad.sh; D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; cp -Rc app/Kumo-iPad.app "$D/Kumo.app"
N=$(basename "$HOME"); R=$(printf %s "$N" | tr -c x x)
grep -rlaF "$HOME" "$D/Kumo.app" 2>/dev/null | while read -r f; do perl -pi -e "s{/Users/\Q$N\E(?=/)}{/Users/$R}g" "$f"; done
python3 -I - "$D/Kumo.app/Contents/Resources" <<'P'
import sys,struct,binascii,os
for f in ("omni.ja","browser/omni.ja"): # les sommes de contrôle des entrées changées
    p=os.path.join(sys.argv[1],f); d=bytearray(open(p,"rb").read()); i=d.rfind(b"PK\5\6"); n,=struct.unpack_from("<H",d,i+10); q,=struct.unpack_from("<I",d,i+16)
    for _ in range(n):
        m,=struct.unpack_from("<H",d,q+10); crc,cs=struct.unpack_from("<II",d,q+16); a,b,c=struct.unpack_from("<HHH",d,q+28); lo,=struct.unpack_from("<I",d,q+42); la,lb=struct.unpack_from("<HH",d,lo+26)
        if m==0:
            v=binascii.crc32(d[lo+30+la+lb:lo+30+la+lb+cs])
            if v!=crc: struct.pack_into("<I",d,q+16,v); struct.pack_into("<I",d,lo+14,v)
        q+=46+a+b+c
    open(p,"wb").write(d)
P
codesign --force --deep --sign - "$D/Kumo.app" 2>/dev/null; codesign --verify --deep "$D/Kumo.app"
! grep -rqaF "$HOME/" "$D/Kumo.app" 2>/dev/null || { echo "ARRÊT : il reste un chemin personnel"; exit 1; }
mkdir -p app/publier; rm -f "app/publier/Kumo-iPad-$1.zip"; ditto -c -k --keepParent "$D/Kumo.app" "app/publier/Kumo-iPad-$1.zip"
( cd app/publier; shasum -a 256 "Kumo-iPad-$1.zip" | tee "Kumo-iPad-$1.zip.sha256" )
