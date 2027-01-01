#!/bin/sh
# Glisse images.c dans une app Kumo pour iPad : notre libmozglue.dylib redonne tout ce que contient l'originale (libmozglu0.dylib). À signer ensuite.
set -e
M="$1/Contents/MacOS"; C="${2:-$(dirname "$0")/images.c}"
[ -f "$M/libmozglu0.dylib" ] || { mv "$M/libmozglue.dylib" "$M/libmozglu0.dylib"; LC_ALL=C perl -pi -e 's{\@rpath/libmozglue\.dylib}{\@rpath/libmozglu0.dylib}g' "$M/libmozglu0.dylib"; codesign -f -s - "$M/libmozglu0.dylib" 2>/dev/null; }
clang -arch arm64 -mcpu=apple-a8 -mmacosx-version-min=12.0 -O2 -w -dynamiclib -Wl,-headerpad,0x400 -install_name @rpath/libmozglue.dylib "$C" -o "$M/libmozglue.dylib" \
  -Wl,-reexport_library,"$M/libmozglu0.dylib" -framework IOSurface -framework CoreFoundation
install_name_tool -change @rpath/libmozglu0.dylib @loader_path/libmozglu0.dylib "$M/libmozglue.dylib" 2>/dev/null
