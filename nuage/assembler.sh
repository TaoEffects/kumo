#!/bin/bash
# assembler.sh ipad : app/Kumo-leger.app, avec le WebKit compilé pour A8 (app/webkit). assembler.sh mac : la même interface sur le WebKit du Mac, pour essayer.
set -e; cd "$(dirname "$0")/.."; Q=${1:-ipad}; A=app/Kumo-leger.app; [ $Q = mac ] && A=app/Kumo-leger-mac.app
if [ $Q = ipad ]; then [ -d $A ] || cp -Rc "app/webkit/WebKit A8X.app" $A; else mkdir -p $A/Contents; fi
C=$A/Contents; mkdir -p $C/MacOS $C/Resources; rm -rf $C/MacOS/* $C/Resources/*
nuage/compiler.sh $C/MacOS/Kumo $Q
R=$C/Resources/safari; mkdir -p $R/filtres; rsync -a nuage/ressources/ $R/; nuage/habiller.sh $R $Q; nuage/filtres.sh $R; cp coquille/icone/kumo.icns $C/Resources/
if [ -f perso/raccourcis.json ] && [ -z "$PUBLIC" ]; then cp perso/raccourcis.json $C/Resources/safari/pages/; else echo '[]' > $C/Resources/safari/pages/raccourcis.json; fi
V=$(cat app/filtres/*.json | shasum | cut -c1-8 | tr a-f 1-6)
cat > $C/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Kumo</string><key>CFBundleIdentifier</key><string>local.kumo.leger</string><key>CFBundleName</key><string>Kumo léger</string><key>CFBundleDisplayName</key><string>Kumo léger</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.4.0</string><key>CFBundleVersion</key><string>$V</string><key>CFBundleIconFile</key><string>kumo</string><key>LSMinimumSystemVersion</key><string>12.0</string><key>NSHighResolutionCapable</key><true/><key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSCameraUsageDescription</key><string>Seuls les sites autorisés pourront utiliser la caméra.</string><key>NSBluetoothAlwaysUsageDescription</key><string>Pour se connecter à un site avec les clés d'un iPhone.</string><key>NSMicrophoneUsageDescription</key><string>Seuls les sites autorisés pourront utiliser le micro.</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsInWebContent</key><true/></dict><key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>web</string><key>CFBundleURLSchemes</key><array><string>http</string><string>https</string></array></dict></array></dict></plist>
P
if [ $Q = ipad ]; then
  S=/System/Library/Frameworks; install_name_tool -change $S/WebKit.framework/Versions/A/WebKit @rpath/WebKit.framework/Versions/A/WebKit -change $S/JavaScriptCore.framework/Versions/A/JavaScriptCore @rpath/JavaScriptCore.framework/Versions/A/JavaScriptCore -add_rpath @executable_path/../Frameworks $C/MacOS/Kumo 2>/dev/null
fi
codesign -f -s - $A 2>/dev/null; codesign --verify --deep $A && echo "$A prêt, $(du -sm $A | cut -f1) Mo"
