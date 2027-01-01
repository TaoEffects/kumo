#!/bin/bash
# Fabrique une app autonome avec le WebKit compilé : bibliothèques en @rpath, services XPC embarqués, banc d'essai inclus.
set -e; W=${CHANTIER:-$PWD}; V=7618${VARIANTE:+-$VARIANTE}; P=$W/paquet-$V; O=$W/sortie-$V/obj/WebKit.build/Release; D=$W/app${VARIANTE:+-$VARIANTE}; A="$D/WebKit A8X.app"; S=/System/Library/Frameworks
rm -rf "${D:?}"; mkdir -p "$D"; cp -cR $P/MiniBrowser.app "$A"; C="$A/Contents"; rm -rf "$C/_CodeSignature"; mkdir -p "$C/Frameworks" "$C/XPCServices"
for f in JavaScriptCore WebCore WebKitLegacy WebGPU WebInspectorUI WebKit; do cp -cR $P/$f.framework "$C/Frameworks/"; done; cp -c $P/libANGLE-shared.dylib $P/libwebrtc.dylib "$C/Frameworks/"
rm -rf "$C/Frameworks/WebKit.framework/XPCServices" "$C/Frameworks/WebKit.framework/Versions/A/XPCServices" "$C/Frameworks/WebKit.framework/Versions/A/Frameworks" "$C/Frameworks/WebCore.framework/Versions/A/Frameworks" "$C/Frameworks/WebCore.framework/Frameworks"
find "$C/Frameworks" \( -name PrivateHeaders -o -name Headers -o -name Modules -o -name "*.tbd" \) -prune -exec rm -rf {} + 
for x in WebContent WebContent.Development WebContent.CaptivePortal Networking GPU; do cp -cR $P/com.apple.WebKit.$x.xpc "$C/XPCServices/"; done
cp $W/outils/wkbanc $W/outils/entraineur "$C/MacOS/"; cp $W/coquille/navigateur "$C/MacOS/navigateur"; rm -rf "$C"/XPCServices/*/Contents/_CodeSignature
change(){ install_name_tool -change $S/JavaScriptCore.framework/Versions/A/JavaScriptCore @rpath/JavaScriptCore.framework/Versions/A/JavaScriptCore -change $S/WebKit.framework/Versions/A/WebKit @rpath/WebKit.framework/Versions/A/WebKit \
 -change $S/WebKit.framework/Versions/A/Frameworks/WebCore.framework/Versions/A/WebCore @rpath/WebCore.framework/Versions/A/WebCore -change $S/WebKit.framework/Versions/A/Frameworks/WebKitLegacy.framework/Versions/A/WebKitLegacy @rpath/WebKitLegacy.framework/Versions/A/WebKitLegacy \
 -change /System/Library/PrivateFrameworks/WebGPU.framework/Versions/A/WebGPU @rpath/WebGPU.framework/Versions/A/WebGPU -change /System/Library/PrivateFrameworks/WebInspectorUI.framework/Versions/A/WebInspectorUI @rpath/WebInspectorUI.framework/Versions/A/WebInspectorUI "$1" 2>&1 | grep -v "invalidate the code signature" || true; }
find "$A" -type f | while read -r f; do if [ "$(xxd -p -l4 "$f")" = cffaedfe ]; then change "$f"; fi; done
for f in JavaScriptCore WebCore WebKitLegacy WebGPU WebKit WebInspectorUI; do install_name_tool -id @rpath/$f.framework/Versions/A/$f "$C/Frameworks/$f.framework/Versions/A/$f" 2>/dev/null; done
for e in "$C"/MacOS/*; do install_name_tool -add_rpath @executable_path/../Frameworks "$e" 2>/dev/null; done; for e in "$C"/XPCServices/*/Contents/MacOS/*; do install_name_tool -add_rpath @executable_path/../../../../Frameworks "$e" 2>/dev/null; done
rm -f "$C/MacOS/MiniBrowser"; rm -rf "$C/Resources"; mkdir "$C/Resources"; cp $W/coquille/icone.icns "$C/Resources/icone.icns"; cp $W/coquille/Info.plist "$C/Info.plist"
plutil -replace CFBundleIdentifier -string local.refract.webkit-a8x "$C/Info.plist"; for k in CFBundleName CFBundleDisplayName; do plutil -replace $k -string "WebKit A8X" "$C/Info.plist"; done
# Noms de services propres à l'app : ceux du système (mêmes noms) passeraient avant. Même longueur, donc remplacement direct.
python3 - "$C" <<'PY'
import sys,os,re,glob,plistlib
C=sys.argv[1]; pat=re.compile(rb"com\.apple\.(?=WebKit\.(?:WebContent|Networking|GPU)(?![A-Za-z]))"); n=0
for f in glob.glob(C+"/Frameworks/WebKit.framework/Versions/A/WebKit")+glob.glob(C+"/XPCServices/*/Contents/MacOS/*"):
    d=open(f,"rb").read(); e,k=pat.subn(b"com.a8x0x.",d); n+=k
    if k: open(f,"wb").write(e)
for p in glob.glob(C+"/XPCServices/*.xpc"):
    i=p+"/Contents/Info.plist"; d=plistlib.load(open(i,"rb")); d["CFBundleIdentifier"]=d["CFBundleIdentifier"].replace("com.apple.","com.a8x0x."); plistlib.dump(d,open(i,"wb")); os.rename(p,p.replace("com.apple.","com.a8x0x."))
print("services renommes,",n,"references")
PY
find "$C" -name "*.bundle" -type d -exec codesign -f -s - {} \; 2>/dev/null; codesign -f -s - "$C"/Frameworks/*.dylib 2>/dev/null; for f in JavaScriptCore WebGPU WebInspectorUI WebCore WebKitLegacy WebKit; do codesign -f --deep -s - "$C/Frameworks/$f.framework" 2>/dev/null; done
for x in "$C"/XPCServices/*.xpc; do codesign -f -s - --entitlements "$(find $O -name "$(basename "$x" | sed s/com.a8x0x/com.apple/).entitlements" | head -1)" "$x" 2>/dev/null; done; for e in wkbanc entraineur; do codesign -f -s - "$C/MacOS/$e" 2>/dev/null; done; codesign -f -s - "$A" 2>/dev/null; codesign --verify --deep --strict "$A" && echo "signature ok"; du -sh "$A"
echo "references systeme restantes :"; find "$A" -type f -perm +111 | while read -r f; do otool -L "$f" 2>/dev/null | tail -n +2 | grep -E "/System.*(WebKit|JavaScriptCore|WebCore|WebGPU|WebInspector)" | sed "s#^#$(basename "$f"): #"; done
