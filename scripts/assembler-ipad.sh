#!/bin/sh
# Kumo pour iPad : la même coquille, posée sur le Firefox 162.0.1 compilé pour l'A8 (app/Base-iPad.app, venu de l'iPad).
# « envoyer » : le pose aussi sur le mini 4, par le Wi-Fi, dans /Applications/Kumo.app.
set -e
cd "$(dirname "$0")/.."
A=app/Kumo-iPad.app; R=$A/Contents/Resources; T=telechargements
[ -d $A ] || cp -Rc app/Base-iPad.app $A
rsync -a --delete coquille/kumo/ $R/kumo/
cp coquille/kumo.cfg $R/
# Tes raccourcis d'accueil, s'il y en a (PUBLIC=1 : sans rien de personnel).
[ -n "$PUBLIC" ] || [ ! -f perso/raccourcis.json ] || python3 -c 'import json;print("defaultPref(\"kumo.raccourcis\", "+json.dumps(json.dumps(json.load(open("perso/raccourcis.json")),ensure_ascii=False),ensure_ascii=False)+");")' > $R/perso.tmp
[ ! -f $R/perso.tmp ] || { python3 - $R <<'P'
import sys;r=sys.argv[1];s=open(r+"/kumo.cfg").read();a="for (const [nom, valeur] of Object.entries(base)) defaultPref(nom, valeur);\n";assert a in s
open(r+"/kumo.cfg","w").write(s.replace(a,a+open(r+"/perso.tmp").read(),1))
P
rm $R/perso.tmp; }
mkdir -p $R/defaults/pref $R/distribution/extensions $R/en-plus
cp coquille/defaults/pref/*.js $R/defaults/pref/
cp coquille/distribution/policies.json $R/distribution/
cp $T/ublock.xpi "$R/distribution/extensions/uBlock0@raymondhill.net.xpi"
cp $T/ipad/fr.xpi "$R/distribution/extensions/langpack-fr@firefox.mozilla.org.xpi"
cp $T/ipad/ja-JP-mac.xpi "$R/distribution/extensions/langpack-ja-JP-mac@firefox.mozilla.org.xpi"
cp $T/10ten.xpi $R/en-plus/10ten.xpi
cat > $A/Contents/MacOS/kumo <<'L'
#!/bin/sh
P="$HOME/Library/Application Support/Kumo"
mkdir -p "$P"
export MOZ_CRASHREPORTER_DISABLE=1
# En plein écran, la barre de macOS se cache (pour Kumo seulement, le réglage général ne change pas).
/usr/bin/defaults write local.kumo.ipad AppleMenuBarVisibleInFullscreen -bool false 2>/dev/null &
exec "$(dirname "$0")/firefox" --profile "$P" "$@"
L
chmod +x $A/Contents/MacOS/kumo
P=$A/Contents/Info.plist
for f in $R/*.lproj/InfoPlist.strings; do printf 'CFBundleName = "Kumo";\n' > "$f"; done
cp coquille/icone/kumo.icns $R/kumo.icns
plutil -replace CFBundleIconFile -string kumo.icns $P; plutil -remove CFBundleIconName $P 2>/dev/null || true
plutil -replace CFBundleExecutable -string kumo $P; plutil -replace CFBundleIdentifier -string local.kumo.ipad $P; plutil -replace CFBundleName -string Kumo $P
scripts/alleger.sh $A
python3 scripts/nommer.py $A
python3 scripts/tasser.py $A
ipad/images.sh $A   # la vidéo, que le noyau d'iPadOS empêchait d'afficher
codesign --force --deep --sign - $A 2>&1 | tail -1
scripts/deux-moteurs.sh $A ipad
echo "Kumo pour iPad assemblé"
