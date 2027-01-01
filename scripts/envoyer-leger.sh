#!/bin/sh
# Ne renvoie que l'interface de Kumo léger (le moteur ne change pas).
cd "$(dirname "$0")/../app/Kumo-leger.app/Contents"; tar cf - MacOS Resources Info.plist _CodeSignature | ../../../scripts/ipad.sh 'cd /Applications/Kumo-leger.app/Contents && pkill -f "Kumo-leger.app/Contents/MacOS/Kumo"; sleep 1; rm -rf MacOS Resources _CodeSignature && tar xf - && chown -R tao:admin . && codesign --verify --deep /Applications/Kumo-leger.app && echo posé'
