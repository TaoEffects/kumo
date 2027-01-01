#!/bin/sh
# Pose les listes anti-pub, comprimées (26 Mo deviennent 2). filtres.sh dossier
set -e
cd "$(dirname "$0")/.."; [ -n "$(ls app/filtres/*.json 2>/dev/null)" ] || python3 scripts/filtres.py app/filtres
mkdir -p "$1/filtres"; cat app/filtres/*.json | shasum | cut -c1-8 | tr a-f 1-6 | tr -d '\n' > "$1/filtres/version"
python3 - "$1/filtres" app/filtres/*.json <<'P'
import sys,zlib,os
for f in sys.argv[2:]:
    z=zlib.compressobj(9,8,-15); d=open(f,"rb").read(); open(os.path.join(sys.argv[1],os.path.basename(f)+".z"),"wb").write(z.compress(d)+z.flush())
P
