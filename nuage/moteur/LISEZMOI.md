# Le moteur de Kumo léger

WebKit `WebKit-7618.3.11.13.3` (Safari 17.6), compilé pour la puce A8 et macOS 12.

1. prends la source : `git clone --depth 1 -b WebKit-7618.3.11.13.3 https://github.com/WebKit/WebKit.git src-7618`
2. applique `webkit-7618-a8x.patch`
3. `compiler.sh 7618 "Everything up to MiniBrowser" 9 final`, puis `preparer.sh final`

Ces scripts sont ceux de mon chantier : ils attendent le dossier du chantier dans `CHANTIER`, et quelques outils d'essai que Kumo n'utilise pas. `a8-final.xcconfig` demande un profil d'optimisation (`webkit.profdata`), à refaire ou à retirer.

Licences du moteur : LGPL 2 / 2.1 et BSD, dans `licences/`. Les listes anti-pub viennent d'EasyList, EasyPrivacy et Liste FR (https://easylist.to, GPL 3 ou CC BY-SA 3.0), converties par `scripts/filtres.py`.
