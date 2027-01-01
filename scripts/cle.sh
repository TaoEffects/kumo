#!/bin/sh
# Construit de quoi parler à une clé de sécurité USB : libfido2 (Yubico), libcbor et la partie chiffrement d'OpenSSL, depuis leurs sources officielles. Résultat : telechargements/cle/dist. Demande cmake.
set -e
cd "$(dirname "$0")/.."; C="$PWD/telechargements/cle"; D="$C/dist"; A=$(uname -m); J=$(( $(sysctl -n hw.ncpu) / 2 )); export MACOSX_DEPLOYMENT_TARGET=12.0; mkdir -p "$C" "$D"; cd "$C"
SSL=3.5.10 CBOR=0.15.2 FIDO=1.17.0
prendre() { [ -f "$1" ] || curl -fsSL --proto '=https' --max-time 120 -o "$1" "$2"; }
prendre openssl-$SSL.tar.gz https://github.com/openssl/openssl/releases/download/openssl-$SSL/openssl-$SSL.tar.gz
prendre openssl-$SSL.tar.gz.sha256 https://github.com/openssl/openssl/releases/download/openssl-$SSL/openssl-$SSL.tar.gz.sha256
[ "$(shasum -a 256 openssl-$SSL.tar.gz | cut -d' ' -f1)" = "$(grep -oE '[0-9a-f]{64}' openssl-$SSL.tar.gz.sha256 | head -1)" ] || { echo "openssl : empreinte fausse"; exit 1; }
prendre libcbor-$CBOR.tar.gz https://github.com/PJK/libcbor/archive/refs/tags/v$CBOR.tar.gz
prendre libfido2-$FIDO.tar.gz https://developers.yubico.com/libfido2/Releases/libfido2-$FIDO.tar.gz
for f in openssl-$SSL libcbor-$CBOR libfido2-$FIDO; do [ -d src-$f ] || { mkdir src-$f; tar xzf $f.tar.gz -C src-$f --strip-components 1; }; done
[ -f "$D/lib/libcrypto.a" ] || ( cd src-openssl-$SSL; [ $A = arm64 ] && T=darwin64-arm64-cc || T=darwin64-x86_64-cc; ./Configure $T no-shared no-tests no-apps no-docs no-engine no-legacy no-quic no-ssl3 no-zlib --prefix="$D" --openssldir="$D/ssl" > conf.log 2>&1; make -j$J build_generated > gen.log 2>&1; make -j$J libcrypto.a > make.log 2>&1; mkdir -p "$D/lib" "$D/include"; cp libcrypto.a "$D/lib/"; cp -R include/openssl "$D/include/" )
[ -f "$D/lib/libcbor.a" ] || { cmake -S src-libcbor-$CBOR -B b-cbor -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DWITH_EXAMPLES=OFF -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=OFF -DCMAKE_INSTALL_PREFIX="$D" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_OSX_ARCHITECTURES=$A > cbor.log 2>&1; cmake --build b-cbor >> cbor.log 2>&1; cp b-cbor/src/libcbor.a "$D/lib/"; cp -R src-libcbor-$CBOR/src/cbor* "$D/include/"; cp -R b-cbor/cbor "$D/include/" 2>/dev/null || cp -R b-cbor/src/cbor "$D/include/"; }
# libfido2 cherche ses voisines avec pkg-config : on les lui montre.
mkdir -p "$D/pc"; for n in "libcbor $CBOR cbor" "libcrypto $SSL crypto" "zlib 1.2.12 z"; do set -- $n; printf 'Name: %s\nDescription: %s\nVersion: %s\nCflags: -I%s\nLibs: -L%s -l%s\n' $1 $1 $2 "$D/include" "$D/lib" $3 > "$D/pc/$1.pc"; done; export PKG_CONFIG_LIBDIR="$D/pc" PKG_CONFIG_PATH="$D/pc"
[ -f "$D/lib/libfido2.a" ] || { cmake -S src-libfido2-$FIDO -B b-fido -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DBUILD_EXAMPLES=OFF -DBUILD_MANPAGES=OFF -DBUILD_TOOLS=OFF -DBUILD_TESTS=OFF -DUSE_PCSC=OFF -DCMAKE_OSX_ARCHITECTURES=$A > fido.log 2>&1; cmake --build b-fido >> fido.log 2>&1; cp b-fido/src/libfido2.a "$D/lib/"; cp -R src-libfido2-$FIDO/src/fido.h src-libfido2-$FIDO/src/fido "$D/include/"; }
clang -fobjc-arc -O2 -w -arch $A -I"$D/include" "$C/../../nuage/mac/cle.m" "$D/lib/libfido2.a" "$D/lib/libcbor.a" "$D/lib/libcrypto.a" -lz -framework Foundation -framework IOKit -framework CoreFoundation -framework Security -framework LocalAuthentication -o "$D/kumo-cle"; strip -x "$D/kumo-cle"
mkdir -p "$D/licences"; cp src-openssl-$SSL/LICENSE.txt "$D/licences/openssl.txt"; cp src-libcbor-$CBOR/LICENSE.md "$D/licences/libcbor.txt"; cp src-libfido2-$FIDO/LICENSE "$D/licences/libfido2.txt"; codesign -f -s - "$D/kumo-cle" 2>/dev/null
echo "kumo-cle prêt, $(du -sk "$D/kumo-cle" | cut -f1) Ko"
