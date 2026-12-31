#!/bin/sh
# Retire d'une app ce que Kumo n'utilise jamais. alleger.sh Chemin.app [arm64|x86_64]   (à signer ensuite)
set -e
A="$1"; ARCH="${2:-arm64}"; M="$A/Contents/MacOS"; R="$A/Contents/Resources"
avant=$(du -sm "$A" | cut -f1)
# IA de Firefox, rapports de plantage, mise à jour, envoi de mesures, pont vers d'autres navigateurs, module d'essai, icônes de Firefox.
rm -rf "$M/libonnxruntime.dylib" "$M/libmozinference.dylib" "$M/crashreporter.app" "$M/crashhelper" "$M/updater.app" "$M/pingsender" "$M/nmhproxy" \
  "$A/Contents/Library" "$R/gmp-clearkey" "$R/updater.ini" "$R/precomplete" "$R/removed-files" "$R/firefox.icns" "$R/Assets.car"
plutil -remove SMPrivilegedExecutables "$A/Contents/Info.plist" 2>/dev/null || true
# Une seule puce : le Firefox officiel contient aussi tout le code de l'autre.
find "$A/Contents" -type f \( -perm +111 -o -name '*.dylib' -o -name XUL \) | while read -r f; do
  case "$(lipo -archs "$f" 2>/dev/null)" in *" "*) lipo "$f" -thin "$ARCH" -output "$f.mince" && chmod 755 "$f.mince" && mv "$f.mince" "$f";; esac
done
echo "allégée : $avant Mo -> $(du -sm "$A" | cut -f1) Mo"
