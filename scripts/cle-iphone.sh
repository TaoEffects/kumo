#!/bin/sh
# Construit kumo-iphone (clés d'identification d'un iPhone, par QR code). « cle-iphone.sh ipad » : pour les puces A8, bibliothèque de Rust comprise, sans instruction trop récente. Demande Rust, et cle.sh déjà passé pour la partie chiffrement. Résultat : telechargements/cle/dist/kumo-iphone.
set -e
cd "$(dirname "$0")/.."; I="$PWD/nuage/mac/iphone"; D="$PWD/telechargements/cle/dist"; T="$PWD/telechargements/cle/iphone"; V=0.6.3; export MACOSX_DEPLOYMENT_TARGET=12.0
CPU=; STD=; DOU=release
if [ "$1" = ipad ]; then
  B="$PWD/telechargements/cle"; D="$B/dist-a8"; CPU="-C target-cpu=apple-a8"; DOU=aarch64-apple-darwin/release; STD="-Z build-std=std,panic_abort --target aarch64-apple-darwin"; export RUSTC_BOOTSTRAP=1 CFLAGS="-mcpu=apple-a8" CARGO_TARGET_DIR="$T/target-a8"; mkdir -p "$D/licences"
  [ -f "$D/lib/libcrypto.a" ] || ( mkdir -p "$B/a8-openssl"; tar xzf "$B"/openssl-3*.tar.gz -C "$B/a8-openssl" --strip-components 1; cd "$B/a8-openssl"; ./Configure darwin64-arm64-cc no-shared no-tests no-apps no-docs no-engine no-legacy no-quic no-ssl3 no-zlib --prefix="$D" --openssldir="$D/ssl" -mcpu=apple-a8 > ../a8.log 2>&1; make -j$(( $(sysctl -n hw.ncpu) / 2 )) build_libs >> ../a8.log 2>&1; make install_dev >> ../a8.log 2>&1 )
  cp "$PWD/telechargements/cle/dist/licences/openssl.txt" "$D/licences/"
fi
mkdir -p "$T/src"; cp "$I/Cargo.toml" "$T/"; [ ! -f "$I/Cargo.lock" ] || cp "$I/Cargo.lock" "$T/"; cp "$I/src/main.rs" "$T/src/"
if [ ! -f "$T/webauthn/.kumo" ]; then
  curl -fsSL --proto '=https' --max-time 60 -A kumo-build -o "$T/w.tar.gz" https://static.crates.io/crates/webauthn-authenticator-rs/webauthn-authenticator-rs-$V.crate
  E=$(curl -fsSL --proto '=https' --max-time 20 https://index.crates.io/we/ba/webauthn-authenticator-rs | python3 -c "import json,sys; print([j['cksum'] for j in map(json.loads,sys.stdin) if j['vers']=='$V'][0])")
  [ "$(shasum -a 256 "$T/w.tar.gz" | cut -d' ' -f1)" = "$E" ] || { echo "ARRÊT : empreinte fausse"; exit 1; }
  rm -rf "$T/webauthn"; mkdir "$T/webauthn"; tar xzf "$T/w.tar.gz" -C "$T/webauthn" --strip-components 1
  python3 - "$T/webauthn/src/cable/mod.rs" "$I/ouvrir.rs" <<'P'
import sys; p,a=sys.argv[1:]; s=open(p).read(); i=s.index("/// Options for [sharing an authenticator over caBLE]"); open(p,"w").write(s[:i].rstrip()+"\n"+open(a).read()+"\n"+s[i:])
P
  touch "$T/webauthn/.kumo"
fi
cd "$T"; export OPENSSL_STATIC=1 OPENSSL_DIR="$D" OPENSSL_LIB_DIR="$D/lib" OPENSSL_INCLUDE_DIR="$D/include" RUSTFLAGS="--remap-path-prefix $HOME=/ $CPU"
[ -n "$STD" ] || cargo test -q --release ${ESSAIS:-essais} 2>&1 | grep -E 'test result|FAILED|panicked|^error' | head -5; cargo build -q --release $STD 2>&1 | grep -E '^error' -A6 | head -40
# Les licences de chaque bibliothèque prise, en un fichier.
cargo metadata --format-version 1 --filter-platform aarch64-apple-darwin 2>/dev/null | python3 -c '
import json,sys,os,glob
d=json.load(sys.stdin); o=[]; vus={}
for p in sorted(d["packages"],key=lambda p:p["name"]):
    if p["name"]=="kumo-iphone": continue
    r=os.path.dirname(p["manifest_path"]); t=[]
    for f in sorted(glob.glob(r+"/LICEN[CS]E*")+glob.glob(r+"/COPYING*")):
        if os.path.isfile(f):
            x=open(f,errors="replace").read().strip(); n=vus.setdefault(x,len(vus)+1); t.append(n)
    o.append("%s %s : %s%s"%(p["name"],p["version"],p["license"] or "?","  (textes %s)"%", ".join(map(str,t)) if t else ""))
print("\n".join(o)); [print("\n===== texte %d =====\n%s"%(n,x)) for x,n in vus.items()]' > "$D/licences/iphone.txt"
cp Cargo.lock "$I/Cargo.lock"; cp ${CARGO_TARGET_DIR:-target}/$DOU/kumo-iphone "$D/"; codesign -f -s - "$D/kumo-iphone" 2>/dev/null; echo "kumo-iphone prêt, $(du -sk "$D/kumo-iphone" | cut -f1) Ko"; otool -L "$D/kumo-iphone" | tail -n +2 | awk '{print $1}'; strings - "$D/kumo-iphone" | grep -c "$HOME" || true
