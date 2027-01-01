#!/bin/sh
# Construit « Installer Kumo.app » à partir des morceaux de modules.sh. installateur.sh dossier-des-morceaux
set -e
cd "$(dirname "$0")/.."; D="$(cd "$1" && pwd)"; C=coquille/kumo/content; A="$D/Installer Kumo.app"; [ -f "$D/modules.json" ]; rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources/pages"; P="$A/Contents/Resources/pages"
V=$(plutil -extract version raw "$D/modules.json"); cp "$D/modules.json" "$A/Contents/Resources/"; cp nuage/installateur/installer.* nuage/installateur/coche.svg $C/page.css $C/themes.css $C/reglages.css $C/Newsreader.ttf $C/Newsreader-OFL.txt $C/chats/*.png "$P/"; cp "$(ls -d app/Kumo-leger-mac.app)/Contents/Resources/kumo.icns" "$A/Contents/Resources/"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.kumo.installateur</string><key>CFBundleName</key><string>Installer Kumo</string><key>CFBundleExecutable</key><string>Installer</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>$V</string><key>CFBundleIconFile</key><string>kumo</string><key>LSMinimumSystemVersion</key><string>12.0</string><key>NSHighResolutionCapable</key><true/></dict></plist>
P
clang -fobjc-arc -O2 -Wno-deprecated-declarations -mmacosx-version-min=12.0 -arch arm64 -arch x86_64 nuage/installateur/main.m -framework Cocoa -framework WebKit -o "$A/Contents/MacOS/Installer"; codesign -f -s - "$A" 2>/dev/null; codesign --verify --strict "$A"
rm -f "$D/Installer-Kumo-$V.zip"; ditto -c -k --norsrc --noextattr --keepParent "$A" "$D/Installer-Kumo-$V.zip"; echo "installateur : $(( $(stat -f %z "$D/Installer-Kumo-$V.zip") / 1024 )) Ko, empreinte $(shasum -a 256 "$D/Installer-Kumo-$V.zip" | cut -d' ' -f1)"
# La commande à donner aux gens : elle prend l'installateur, vérifie son empreinte, et l'ouvre.
H=$(shasum -a 256 "$D/Installer-Kumo-$V.zip" | cut -d' ' -f1)
cat > "$D/installer-kumo.sh" <<P
#!/bin/sh
# Prend l'installateur de Kumo $V, vérifie que c'est bien lui, puis l'ouvre.
set -e
[ "\$(uname -s)" = Darwin ] || { echo "Kumo demande un Mac."; exit 1; }
T=\$(mktemp -d); curl -fsSL --proto '=https' --proto-redir '=https' -o "\$T/k.zip" "https://github.com/TaoEffects/kumo/releases/download/v$V/Installer-Kumo-$V.zip"
[ "\$(shasum -a 256 "\$T/k.zip" | cut -d' ' -f1)" = $H ] || { rm -f "\$T/k.zip"; echo "ARRÊT : ce fichier n'est pas l'installateur attendu."; exit 1; }
ditto -x -k "\$T/k.zip" "\$T"; open "\$T/Installer Kumo.app"
P
