#!/bin/sh
# Les chats, les feuilles de style et 10ten (Mac) : pris à la version Firefox, pour n'avoir qu'un seul dessin. habiller.sh dossier ipad|mac
set -e
cd "$(dirname "$0")/.."; C=coquille/kumo/content
cp $C/chats/*-dark.png $C/chats/*-light.png $C/chats/*-dock.png $C/page.css $C/reglages.css $C/themes.css "$1/pages/"; rm -f "$1"/pages/chat-*.png "$1/icone.png"
rm -rf "$1/10ten" "$1/ubol"
if [ "$2" = mac ]; then [ ! -f telechargements/ubol/ubol.zip ] || cp telechargements/ubol/ubol.zip "$1/ubol.zip"; [ -n "$AVEC_FIREFOX" ] || [ ! -f telechargements/10ten.xpi ] || cp telechargements/10ten.xpi "$1/10ten.zip"; fi
cp nuage/mac/cle.js "$1/cle.js"
# Sur Mac : la vraie barre et les vraies pages, avec le pont de nuage/mac à la place de Firefox.
if [ "$2" = mac ]; then
  cp $C/*.css $C/*.html $C/plume.js $C/barre.js $C/accueil.js $C/biblio.js $C/reglages.js $C/commun.js $C/chats/*.svg $C/Newsreader.ttf "$1/pages/"; rm -f "$1/pages/leger.css" "$1/pages/emmenager.html" "$1/pages/apropos.html"
  cp nuage/mac/*.js nuage/mac/*.css nuage/mac/*.html nuage/mac/modules/* "$1/pages/"; mv "$1/pages/page.js" "$1/page.js"; rm "$1/pages/cle.js"; mv "$1/pages/traduire.js" "$1/traduire.js"
fi
