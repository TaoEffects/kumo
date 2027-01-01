# Kumo 雲

un petit navigateur tout doux, sur le moteur de Safari ou celui de Firefox : une seule barre et un chat sur un nuage

**zéro donnée :** ni compte, ni statistiques, ni télémétrie, et aucun serveur Kumo. [Tout ce qui est contacté, et pourquoi](CONFIDENTIALITE.md)

![Kumo sur Mac et sur iPad](docs/1-kumo.jpg)

## ses atouts

- **une barre simple:** un clic sur l'onglet ouvert pour chercher ou écrire une adresse.
- **thèmes stylés:** (nuit, ambre, sauge, violette), en clair et en sombre, et six chats.
- **sans pubs**, et avec **10ten** pour comprendre un mot japonais en passant dessus.
- **onglets intelligents:** même site côte à côte, en paquet quand ça se serre (ils reviennent toujours à l'ouverture)
- **emménager:** reprend les connexions, l'historique, les favoris et les mots de passe de Chrome, Brave, Edge ou Vivaldi, rien ne sort du Mac
- Français, 日本語, English.
-  **allégé:** sans ia, sans compte, sans pages sponsorisées, sans télémétrie

![Une page dans Kumo](docs/2-page.jpg)
![Les petits réglages](docs/3-reglages.jpg)
![Les autres couleurs](docs/5-couleurs.jpg)

## installer sur Mac

dans le Terminal :

```bash
curl -fsSL https://github.com/TaoEffects/kumo/releases/download/v0.3.0/installer-kumo.sh | sh
```

l'installateur s'ouvre, il ne reste qu'à choisir : Safari, Firefox ou les deux, les vidéos en MP4/MP3, 10ten, uBlock, le ciel et le chat. Chaque fichier est vérifié avant d'être installé. Le relancer permet d'ajouter ou de retirer un morceau, sans toucher aux onglets ni aux réglages.

![L'installateur](docs/6-installateur.jpg)

- **Safari seul :** 15 Mo. **Tout :** environ 310 Mo
- pour un Mac à puce Apple, sous macOS 12 ou plus récent. 10ten côté Safari et uBlock Origin Lite demandent macOS 15.4
- pourquoi le Terminal : Kumo n'a pas l'accord payant d'Apple, et macOS bloquerait l'installateur téléchargé depuis un navigateur

### ou le construire soi-même

```bash
git clone https://github.com/TaoEffects/kumo.git && cd kumo && ./installer.sh
```

le script prend Firefox ESR chez Mozilla, vérifie son empreinte et sa signature, puis construit Kumo dans Applications. Il demande les outils d'Apple (`xcode-select --install`). `SANS_OUTILS=1 ./installer.sh` se passe des outils vidéo. Les Mac Intel sont prévus mais **pas encore essayés**.

## les deux moteurs

même barre, mêmes pages, mêmes réglages. Un petit curseur dans les réglages passe de l'un à l'autre, et les onglets, favoris, historique et connexions suivent.

- **Safari :** le plus léger. Se connecte avec les clés d'identification d'un iPhone, par code QR, ou avec une clé USB. *Les clés d'iPhone sont toutes neuves et n'ont pas encore été essayées avec un vrai téléphone*
- **Firefox :** le plus complet, avec ses extensions

## installer sur un iPad sous macOS

pour un iPad qui tourne déjà sous macOS 12 via [Refract](https://github.com/TaoEffects/refract) (pas sous iPadOS) : prendre `Kumo-iPad` dans les [Releases](https://github.com/TaoEffects/kumo/releases/latest) et la glisser dans Applications. Essayé sur un iPad mini 4 et un iPad Air 2.

- les deux moteurs y sont ; Safari s'ouvre d'office, beaucoup plus fluide
- compilé pour les puces A8 et A8X, sans émulation
- même dessin, moins d'effets, et de gros boutons pour le doigt
- le moteur Safari de l'iPad date de 2024 : **à éviter pour la banque et les comptes importants**
- pas de bouton MP4/MP3 ni de clé USB pour l'instant

![Kumo sur iPad](docs/4-ipad.jpg)

## bon à savoir

- c'est une **première version**, faite pour un usage personnel (encore des ajouts prévus)
- **pas de maj auto:** il faut reprendre une nouvelle version de Kumo pour avoir les corrections de sécurité de Firefox, annoncées ici
- sur iPad, pour économiser la mémoire, les sites ne sont **pas isolés** dans des processus séparés donc faut éviter d'y faire des choses sensibles
- l'app est signée localement, sans l'accord payant d'Apple : macOS peut demander une autorisation à la première ouverture
- Kumo a son propre profil et ne touche pas à l'install Firefox si déjà présente

## dessous

tout ce qui est à Kumo est dans `coquille/`. `ipad/` contient de quoi refaire la version iPad depuis la [source de Firefox 162.0.1](https://releases.mozilla.org/pub/firefox/releases/162.0.1/source/) ; seul `js/src/jit/arm64/vixl/Cpu-vixl.cpp` y est remplacé. `nuage/` est le côté Safari, `nuage/installateur/` l'installateur, et `nuage/moteur/` ce qui change dans WebKit.

les raccourcis sur l'accueil : dans `about:config`, `kumo.raccourcis`, par exemple `[["Wikipédia","https://fr.wikipedia.org/",""]]` et le logo du site vient tout seul après une visite

## Licences

Code : [MPL 2.0](LICENSE). Les dessins de chats appartiennent à Tao. Police Newsreader : OFL. uBlock Origin et 10ten : GPL 3. WebKit : LGPL et BSD (`nuage/moteur/licences/`). Listes anti-pub : EasyList, EasyPrivacy et Liste FR. yt-dlp, ffmpeg, LAME, libfido2, OpenSSL et les bibliothèques Rust gardent les leurs, jointes à l'app.

Kumo n'est ni fait ni soutenu par Mozilla ou Apple. Firefox est une marque de la Mozilla Foundation.
