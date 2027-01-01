# Kumo 雲

un petit navigateur tout doux, basé sur Firefox : une seule barre et un chat sur un nuage

![Kumo sur Mac et sur iPad](docs/1-kumo.jpg)

## ses atouts

- **une barre simple:** clique sur l'onglet ouvert pour chercher ou écrire une adresse.
- **thèmes stylés:** (nuit, ambre, sauge, violette), en clair et en sombre, et six chats.
- **uBlock Origin** et **10ten** préinstallés, pour comprendre un mot japonais en passant dessus.
- **onglets intelligents:** même site côte à côte, en paquet quand ça se serre (ils reviennent toujours à l'ouverture)
- **emménager:** reprend tes connexions, ton historique, tes favoris et tes mots de passe de Chrome, Brave, Edge ou Vivaldi, rien ne sort de ton Mac
- Français, 日本語, English.
-  **allégé:** sans ia, sans compte, sans pages sponsorisées, sans télémétrie (Kumo contacte encore Mozilla et Google pour les listes de sites dangereux et des vérifications de version, et les auteurs d'uBlock et de 10ten pour leurs listes)

![Une page dans Kumo](docs/2-page.jpg)
![Les petits réglages](docs/3-reglages.jpg)
![Les autres couleurs](docs/5-couleurs.jpg)

## installer sur Mac

dans le Terminal :

```bash
git clone https://github.com/TaoEffects/kumo.git && cd kumo && ./installer.sh
```

le script prend Firefox ESR chez Mozilla, vérifie son empreinte et sa signature, puis construit Kumo dans Applications. Il demande les outils d'Apple (`xcode-select --install`).
Kumo pèse environ 300 Mo, plus 190 Mo pour attraper les vidéos ; `SANS_OUTILS=1 ./installer.sh` s'en passe.

essayé sur un Mac à puce Apple, le script prévoit aussi les Mac Intel (Ventura mini), mais **pas encore essayé**

## installer sur un iPad sous macOS

pour un iPad qui tourne déjà sous macOS 12 via [Refract](https://github.com/TaoEffects/refract) (pas sous iPadOS) : prends une des deux apps dans les [Releases](https://github.com/TaoEffects/kumo/releases/tag/v0.2.0) et glisse-la dans Applications.

- **`Kumo-iPad`** : la version complète, sur Firefox
- **`Kumo-leger-iPad`** : un prototype beaucoup plus fluide, sur le moteur de Safari. Il bloque les pubs mais n'a pas encore les mots de passe ni 10ten, et son moteur date de 2024 : **évite la banque et les comptes importants dessus**

pour `Kumo-iPad` :

- compilé pour les puces A8 et A8X : 0 instruction émulée sur 7 899 relevés pendant l'usage, sur un iPad mini 4
- même dessin, moins d'effets, et de gros boutons pour le doigt
- pas de bouton MP4/MP3 : ses outils sont trop lourds pour l'iPad donc j'ai zappé pour l'instant

![Kumo sur iPad](docs/4-ipad.jpg)

## bon à savoir

- c'est une **première version**, faite pour un usage personnel (encore des ajouts prévus)
- **pas de maj auto:** Il faut reprendre une nouvelle version de Kumo pour avoir les corrections de sécurité de Firefox. Faudra check ici de temps en temps
- sur iPad, pour économiser la mémoire, les sites ne sont **pas isolés** dans des processus séparés donc faut éviter d'y faire des choses sensibles
- l'app est signée localement, sans l'accord payant d'Apple : macOS peut demander une autorisation à la première ouverture
- Kumo a son propre profil et ne touche pas à l'install Firefox si déjà présente

## dessous

tout ce qui est à Kumo est dans `coquille/`. `ipad/` contient de quoi refaire la version iPad depuis la [source de Firefox 162.0.1](https://releases.mozilla.org/pub/firefox/releases/162.0.1/source/) ; seul `js/src/jit/arm64/vixl/Cpu-vixl.cpp` y est remplacé. `nuage/` est Kumo léger, et `nuage/moteur/` ce qui change dans WebKit.

les raccourcis sur l'accueil : dans `about:config`, `kumo.raccourcis`, par exemple `[["Wikipédia","https://fr.wikipedia.org/",""]]` et le logo du site vient tout seul après une visite

## Licences

Code : [MPL 2.0](LICENSE). Les dessins de chats appartiennent à moi (Tao). Police Newsreader : OFL. uBlock Origin et 10ten : GPL 3. WebKit : LGPL et BSD (`nuage/moteur/licences/`). Listes anti-pub : EasyList, EasyPrivacy et Liste FR. yt-dlp, deno et ffmpeg sont pris chez leurs auteurs à l'installation, avec leurs licences.

Kumo n'est ni fait ni soutenu par Mozilla ou Apple. Firefox est une marque de la Mozilla Foundation.
