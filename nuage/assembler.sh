#!/bin/bash
# assembler.sh ipad : app/Kumo-leger.app, avec le WebKit compilé pour A8 (app/webkit). assembler.sh mac : la même interface sur le WebKit du Mac, pour essayer.
set -e; cd "$(dirname "$0")/.."; Q=${1:-ipad}; A=app/Kumo-leger.app; [ $Q = mac ] && A=app/Kumo-leger-mac.app
if [ $Q = ipad ]; then [ -d $A ] || cp -Rc "app/webkit/WebKit A8X.app" $A; else mkdir -p $A/Contents; fi
C=$A/Contents; mkdir -p $C/MacOS $C/Resources; rm -rf $C/MacOS/* $C/Resources/*
clang -fobjc-arc -arch arm64 $([ $Q = ipad ] && echo -mcpu=apple-a8) -mmacosx-version-min=12.0 -O2 -Wall -Wno-deprecated-declarations -Wl,-headerpad,0x1000 nuage/main.m -o $C/MacOS/Kumo -framework Cocoa -framework WebKit -framework CoreText -framework QuartzCore
rsync -a nuage/ressources/ $C/Resources/; mkdir -p $C/Resources/filtres; cp app/filtres/*.json $C/Resources/filtres/; cp coquille/icone/kumo.icns $C/Resources/
if [ -f perso/raccourcis.json ] && [ -z "$PUBLIC" ]; then cp perso/raccourcis.json $C/Resources/pages/; else echo '[]' > $C/Resources/pages/raccourcis.json; fi
V=$(cat app/filtres/*.json | shasum | cut -c1-8 | tr a-f 1-6)
cat > $C/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Kumo</string><key>CFBundleIdentifier</key><string>local.kumo.leger</string><key>CFBundleName</key><string>Kumo léger</string><key>CFBundleDisplayName</key><string>Kumo léger</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.3.0</string><key>CFBundleVersion</key><string>$V</string><key>CFBundleIconFile</key><string>kumo</string><key>LSMinimumSystemVersion</key><string>12.0</string><key>NSHighResolutionCapable</key><true/><key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSCameraUsageDescription</key><string>Seuls les sites que tu autorises pourront utiliser la caméra.</string><key>NSMicrophoneUsageDescription</key><string>Seuls les sites que tu autorises pourront utiliser le micro.</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsInWebContent</key><true/></dict><key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>web</string><key>CFBundleURLSchemes</key><array><string>http</string><string>https</string></array></dict></array></dict></plist>
P
if [ $Q = ipad ]; then
  S=/System/Library/Frameworks; install_name_tool -change $S/WebKit.framework/Versions/A/WebKit @rpath/WebKit.framework/Versions/A/WebKit -change $S/JavaScriptCore.framework/Versions/A/JavaScriptCore @rpath/JavaScriptCore.framework/Versions/A/JavaScriptCore -add_rpath @executable_path/../Frameworks $C/MacOS/Kumo 2>/dev/null
fi
codesign -f -s - $A 2>/dev/null; codesign --verify --deep $A && echo "$A prêt, $(du -sm $A | cut -f1) Mo"
