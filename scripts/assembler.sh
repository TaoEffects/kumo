#!/bin/sh
# Pose la coquille Kumo et les extensions dans l'app, puis signe localement.
# « vite » : ne touche que la copie d'essai, sans signer, pour ne pas déranger le Kumo ouvert.
set -e
cd "$(dirname "$0")/.."
CIBLE="${KUMO_CIBLE:-/Applications/Kumo.app}"  # KUMO_BASE : un Firefox officiel, pour une première installation
A=app/Kumo-neuf.app; [ "$1" = vite ] && A=app/Kumo-essai.app
# On prépare une copie neuve, puis on l'échange : un Kumo ouvert n'est jamais modifié sous ses pieds.
[ "$1" = vite ] || { rm -rf $A; cp -Rc "${KUMO_BASE:-$CIBLE}" $A; }
R=$A/Contents/Resources; T=telechargements
rsync -a --delete coquille/kumo/ $R/kumo/
cp coquille/kumo.cfg $R/
# Tes raccourcis d'accueil, s'il y en a (PUBLIC=1 : sans rien de personnel).
[ -n "$PUBLIC" ] || [ ! -f perso/raccourcis.json ] || python3 -c 'import json;print("defaultPref(\"kumo.raccourcis\", "+json.dumps(json.dumps(json.load(open("perso/raccourcis.json")),ensure_ascii=False),ensure_ascii=False)+");")' > $R/perso.tmp
[ ! -f $R/perso.tmp ] || { python3 - $R <<'P'
import sys;r=sys.argv[1];s=open(r+"/kumo.cfg").read();a="for (const [nom, valeur] of Object.entries(base)) defaultPref(nom, valeur);\n";assert a in s
open(r+"/kumo.cfg","w").write(s.replace(a,a+open(r+"/perso.tmp").read(),1))
P
rm $R/perso.tmp; }
# Les outils MP3/MP4 (Mac seulement : trop lourds pour les iPad, où le bouton ne paraît pas).
[ ! -d $T/outils ] || rsync -a --delete $T/outils/ $R/outils/
[ "$1" != vite ] || python3 scripts/nommer.py $A
[ "$1" = vite ] && { echo "coquille à jour"; exit 0; }
mkdir -p $R/defaults/pref $R/distribution/extensions
cp coquille/defaults/pref/*.js $R/defaults/pref/
cp coquille/distribution/policies.json $R/distribution/
cp $T/ublock.xpi "$R/distribution/extensions/uBlock0@raymondhill.net.xpi"
cp $T/10ten.xpi "$R/distribution/extensions/{59812185-ea92-4cca-8ab7-cfcacee81281}.xpi"
cp $T/en-US.xpi "$R/distribution/extensions/langpack-en-US@firefox.mozilla.org.xpi"
cp $T/ja-JP-mac.xpi "$R/distribution/extensions/langpack-ja-JP-mac@firefox.mozilla.org.xpi"
# Profil à part : ne touche jamais au Firefox déjà installé.
cat > $A/Contents/MacOS/kumo <<'L'
#!/bin/sh
P="$HOME/Library/Application Support/Kumo"
mkdir -p "$P"
export MOZ_CRASHREPORTER_DISABLE=1
exec "$(dirname "$0")/firefox" --profile "$P" "$@"
L
chmod +x $A/Contents/MacOS/kumo
P=$A/Contents/Info.plist
for f in $R/*.lproj/InfoPlist.strings; do printf 'CFBundleName = "Kumo";\n' > "$f"; done
cp coquille/icone/kumo.icns $R/kumo.icns
plutil -replace CFBundleIconFile -string kumo.icns $P
plutil -remove CFBundleIconName $P 2>/dev/null || true
plutil -replace CFBundleExecutable -string kumo $P
plutil -replace CFBundleIdentifier -string local.kumo.browser $P
plutil -replace CFBundleName -string Kumo $P
plutil -replace CFBundleDisplayName -string Kumo $P 2>/dev/null || true
scripts/alleger.sh $A $(uname -m)
python3 scripts/nommer.py $A
python3 scripts/tasser.py $A   # 65 Mo de moins, même temps de lancement
codesign --force --deep --sign - $A 2>&1 | tail -1
codesign --verify --deep $A
scripts/deux-moteurs.sh $A mac
LS=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
[ ! -e "$CIBLE" ] || { rm -rf app/Kumo-ancien.app; mv "$CIBLE" app/Kumo-ancien.app; }; mv $A "$CIBLE"
$LS -u "$PWD/app/Kumo-ancien.app" 2>/dev/null || true; [ -n "$KUMO_CIBLE" ] && $LS -u "$CIBLE" 2>/dev/null || $LS -f "$CIBLE"   # une copie ailleurs ne doit pas se faire passer pour le Kumo installé
echo "Kumo est prêt : $CIBLE"
