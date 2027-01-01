#!/bin/sh
# Construit un ffmpeg qui ne sait faire que ce que Kumo lui demande : réunir une vidéo en MP4, sortir un MP3 avec sa pochette. Environ 6 Mo au lieu de 64. Sources officielles ; licence LGPL.
set -e
cd "$(dirname "$0")/.."; W="$PWD/telechargements/ffmpeg"; A=$(uname -m); J=$(( $(sysctl -n hw.ncpu) / 2 )); FF=9.1 LA=3.100; export MACOSX_DEPLOYMENT_TARGET=12.0; mkdir -p "$W"; cd "$W"
prendre() { [ -f "$1" ] || { curl -fsSL --proto '=https' --proto-redir '=https' --max-time 180 -o "$1.part" "$2" && mv "$1.part" "$1"; }; [ "$(shasum -a 256 "$1" | cut -d' ' -f1)" = "$3" ] || { echo "ARRÊT : empreinte de $1 : $(shasum -a 256 "$1" | cut -d' ' -f1)"; exit 1; }; }
prendre ffmpeg-$FF.tar.gz https://github.com/FFmpeg/FFmpeg/archive/refs/tags/n$FF.tar.gz "0ac7c9b9806b58eda00a528dcba316a2f33d291d949438900efa811d04b051bd"
prendre lame-$LA.tar.gz https://downloads.sourceforge.net/project/lame/lame/$LA/lame-$LA.tar.gz ddfe36cab873794038ae2c1210557ad34857a4b6bdc515785d1da9e175b1da1e
[ -d lame ] || { mkdir lame; tar xzf lame-$LA.tar.gz -C lame --strip-components 1; }; [ -d ff ] || { mkdir ff; tar xzf ffmpeg-$FF.tar.gz -C ff --strip-components 1; }
[ -f dist/lib/libmp3lame.a ] || ( cd lame; ./configure --prefix="$W/dist" --disable-shared --enable-static --disable-frontend --disable-decoder --host=$([ $A = arm64 ] && echo aarch64 || echo x86_64)-apple-darwin CFLAGS="-O2 -arch $A" > conf.log 2>&1; make -j$J install > make.log 2>&1 )
cd ff; [ -f ffmpeg ] || { ./configure --arch=$A --cc=clang --disable-everything --disable-autodetect --disable-doc --disable-debug --disable-ffplay --disable-ffprobe --disable-avdevice --disable-network --enable-small --enable-zlib --enable-libmp3lame \
  --extra-cflags="-I$W/dist/include" --extra-ldflags="-L$W/dist/lib" --enable-protocol=file,pipe,crypto,data --enable-demuxer=mov,matroska,mpegts,hls,aac,mp3,flac,ogg,wav,concat,flv,image2,image2pipe,image_jpeg_pipe,image_png_pipe,image_webp_pipe,ffmetadata,webvtt,srt --enable-muxer=mp4,mov,ipod,matroska,webm,mp3,mpegts,image2,adts,ffmetadata,null \
  --enable-decoder=aac,aac_latm,opus,vorbis,mp3,mp3float,mp2,flac,alac,ac3,eac3,pcm_s16le,pcm_f32le,mjpeg,png,webp,vp8,vp9,h264,hevc,av1 --enable-encoder=libmp3lame,mjpeg,png --enable-parsers \
  --enable-bsfs --enable-filter=aresample,aformat,anull,null,scale,format,atrim,trim,crop > conf.log 2>&1 || { tail -5 conf.log; exit 1; }; GIT_DIR=/dev/null make -j$J > make.log 2>&1 || { grep -m5 error make.log; exit 1; }; }
strip ffmpeg; cp ffmpeg ../dist/; cp COPYING.LGPLv2.1 ../dist/; cp ../lame/COPYING ../dist/LAME.txt; echo "ffmpeg prêt : $(du -sk ffmpeg | cut -f1) Ko"
