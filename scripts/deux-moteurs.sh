#!/bin/sh
# Ajoute le moteur de Safari à une app Kumo déjà assemblée, puis signe. deux-moteurs.sh Chemin.app ipad|mac
# Sur iPad, le moteur est celui de app/webkit (compilé pour A8) et c'est lui qui s'ouvre d'office ; sur Mac, celui de macOS, et Firefox reste d'office.
set -e
cd "$(dirname "$0")/.."; A="$1"; Q="$2"; C="$A/Contents"; R="$C/Resources/safari"; E="$C/MacOS/Kumo-safari"
if [ "$Q" = ipad ]; then ARCH="arm64 -mcpu=apple-a8"; OFFICE=safari; else ARCH=$(uname -m); OFFICE=firefox; fi
nuage/compiler.sh "$E" "$Q"
rm -rf "$R"; mkdir -p "$R/filtres"; rsync -a nuage/ressources/ "$R/"; AVEC_FIREFOX=1 nuage/habiller.sh "$R" "$Q"; nuage/filtres.sh "$R"
if [ -f perso/raccourcis.json ] && [ -z "$PUBLIC" ]; then cp perso/raccourcis.json "$R/pages/"; else echo '[]' > "$R/pages/raccourcis.json"; fi
# Le lanceur lit le choix laissé par le réglage.
python3 - "$C/MacOS/kumo" $OFFICE <<'P'
import sys; p,o=sys.argv[1:]; s=open(p).read(); i=s.index('exec "$(dirname "$0")/firefox"')
import re
s=re.sub(r"# Le moteur choisi dans les petits réglages\.\n(?:(?:D=|\[).*\n)+","",s); i=s.index('exec "$(dirname "$0")/firefox"')
if 1:
    s=s[:i]+'''# Le moteur choisi dans les petits réglages.
D="$(dirname "$0")"; M="$(cat "$P/partage/moteur" 2>/dev/null || cat "$D/../Resources/moteur" 2>/dev/null)"
[ "${M:-%s}" != safari ] || [ ! -x "$D/Kumo-safari" ] || exec "$D/Kumo-safari" "$@"
[ -x "$D/firefox" ] || exec "$D/Kumo-safari" "$@" # installé sans Firefox
''' % o + s[i:]
    open(p,"w").write(s)
P
P="$C/Info.plist"; plutil -replace NSAppTransportSecurity -json '{"NSAllowsArbitraryLoadsInWebContent":true}' "$P"
if [ "$Q" = ipad ]; then
  W="app/webkit/WebKit A8X.app/Contents"; mkdir -p "$C/Frameworks" "$C/XPCServices"; rsync -a --delete "$W/XPCServices/" "$C/XPCServices/"; rsync -a "$W/Frameworks/" "$C/Frameworks/"
  S=/System/Library/Frameworks; install_name_tool -change $S/WebKit.framework/Versions/A/WebKit @rpath/WebKit.framework/Versions/A/WebKit -change $S/JavaScriptCore.framework/Versions/A/JavaScriptCore @rpath/JavaScriptCore.framework/Versions/A/JavaScriptCore -add_rpath @executable_path/../Frameworks "$E" 2>/dev/null
fi
K=telechargements/cle/dist; if [ "$Q" = mac ] && [ -x $K/kumo-cle ]; then mkdir -p "$C/Resources/cle"; cp $K/kumo-cle "$C/Resources/cle/"; cp -R $K/licences "$C/Resources/cle/"; [ ! -x $K/kumo-iphone ] || cp $K/kumo-iphone "$C/Resources/cle/"; for x in "$C/Resources/cle"/kumo-*; do codesign -f -s - "$x" 2>/dev/null; done; fi
# Sur iPad : les clés de l'iPhone seulement, compilées pour l'A8.
if [ "$Q" = ipad ] && [ -x telechargements/cle/dist-a8/kumo-iphone ]; then mkdir -p "$C/Resources/cle"; cp telechargements/cle/dist-a8/kumo-iphone "$C/Resources/cle/"; cp -R telechargements/cle/dist-a8/licences "$C/Resources/cle/"; codesign -f -s - "$C/Resources/cle/kumo-iphone" 2>/dev/null; fi
# Jamais « --deep » ici : il effacerait les droits des services du moteur.
codesign -f -s - "$E" 2>/dev/null; codesign -f -s - "$A" 2>/dev/null; codesign --verify --deep --strict "$A"
echo "deux moteurs : $(du -sm "$A" | cut -f1) Mo"
