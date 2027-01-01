#!/bin/bash
# preparer.sh [VARIANTE] : rassemble les produits de sortie-7618[-VARIANTE] dans paquet-…, signe, puis assemble app[-VARIANTE]
set -e; cd ${CHANTIER:-$PWD}; V=7618${1:+-$1}; R=sortie-$V/Release; P=paquet-$V; rm -rf "./${P:?}"; mkdir $P
for f in JavaScriptCore WebCore WebKit WebKitLegacy WebGPU WebInspectorUI; do cp -cR $R/$f.framework $P/; done; cp -cR $R/MiniBrowser.app $R/*.xpc $P/; cp -c $R/*.dylib $P/
VARIANTE=$1 ./assembler.sh
