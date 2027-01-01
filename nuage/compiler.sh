#!/bin/sh
# Compile l'app Safari. compiler.sh sortie ipad|mac   (sur Mac, avec la traduction si Swift la connaît)
set -e
cd "$(dirname "$0")/.."; O="$1"; F="-framework Cocoa -framework WebKit -framework CoreText -framework QuartzCore -framework CoreImage"; C="-fobjc-arc -mmacosx-version-min=12.0 -O2 -w -Wl,-headerpad,0x1000"
[ "$2" = ipad ] && exec clang $C -arch arm64 -mcpu=apple-a8 nuage/main.m -o "$O" $F
A=$(uname -m); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; clang -fobjc-arc -mmacosx-version-min=12.0 -O2 -w -arch $A -c nuage/main.m -o "$T/main.o"
swiftc -O -parse-as-library -suppress-warnings -target $A-apple-macos12.0 nuage/mac/traduire.swift "$T/main.o" -o "$O" $F -Xlinker -headerpad -Xlinker 0x1000 2>"$T/swift.log" || { echo "sans traduction : $(grep -m1 error "$T/swift.log")"; clang $C -arch $A "$T/main.o" -o "$O" $F; }
