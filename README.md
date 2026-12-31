# Kumo 雲

Un petit navigateur tout doux, posé sur Firefox : une seule barre, un chat sur un nuage, et rien de trop.

![Kumo sur Mac et sur iPad](docs/1-kumo.jpg)

## Ce qu'il a

- **Une seule barre.** Clique sur l'onglet ouvert pour chercher ou écrire une adresse.
- **Quatre ciels** (nuit, ambre, sauge, violette), en clair et en sombre, et six chats.
- **uBlock Origin** déjà là. **10ten** aussi, pour comprendre un mot japonais en passant dessus.
- **Des onglets bien rangés** : même site côte à côte, en paquet quand ça se serre. Ils reviennent toujours à l'ouverture.
- **Attraper une vidéo** en MP4 ou juste le son en MP3 (Mac à puce Apple). Rien n'est contourné : une vidéo protégée, privée ou réservée à un compte est refusée. N'attrape que ce que tu as le droit de garder.
- Français, 日本語, English.
- Sans IA, sans compte, sans pages sponsorisées, mesures d'usage coupées.

![Une page dans Kumo](docs/2-page.jpg)
![Les petits réglages](docs/3-reglages.jpg)
![Les autres couleurs](docs/5-couleurs.jpg)

## Installer sur Mac

Dans le Terminal :

```bash
git clone https://github.com/TaoEffects/kumo.git && cd kumo && ./installer.sh
```

Le script prend Firefox ESR chez Mozilla, vérifie son empreinte et sa signature, puis construit Kumo dans Applications. Il demande les outils d'Apple (`xcode-select --install`).
Kumo pèse environ 300 Mo, plus 190 Mo pour attraper les vidéos ; `SANS_OUTILS=1 ./installer.sh` s'en passe.

Essayé sur un Mac à puce Apple. Le script prévoit aussi les Mac Intel, mais ce n'est **pas essayé**.

## Installer sur un iPad sous macOS

Pour un iPad Air 2 ou mini 4 qui tourne déjà sous macOS 12 avec [Refract](https://github.com/TaoEffects/refract) (pas sous iPadOS) : prends `Kumo-iPad` dans les [Releases](https://github.com/TaoEffects/kumo/releases/latest) et glisse l'app dans Applications.

- Compilé pour les puces A8 et A8X : 0 instruction émulée sur 7 899 relevés pendant l'usage, sur un iPad mini 4.
- Même dessin, moins d'effets, et de gros boutons pour le doigt.
- Les vidéos restent noires si macOS a démarré sans l'option `iosurface_debug=0x14`.
- Pas de bouton MP4/MP3 : ses outils sont trop lourds pour l'iPad.

![Kumo sur iPad](docs/4-ipad.jpg)

## Bon à savoir

- C'est une **première version**, faite pour un usage personnel.
- **Pas de mise à jour automatique.** Il faut reprendre une nouvelle version de Kumo pour avoir les corrections de sécurité de Firefox. Regarde ici de temps en temps.
- Sur iPad, pour économiser la mémoire, les sites ne sont **pas isolés** dans des processus séparés. Évite d'y faire des choses sensibles.
- L'app est signée localement, sans l'accord payant d'Apple : macOS peut demander une autorisation à la première ouverture.
- Les sites de vidéo protégée (Netflix…) ne sont pas essayés.
- Kumo a son propre profil et ne touche pas à ton Firefox.

## Dessous

Tout ce qui est à Kumo est dans `coquille/`. `ipad/` contient de quoi refaire la version iPad depuis la [source de Firefox 162.0.1](https://releases.mozilla.org/pub/firefox/releases/162.0.1/source/) ; seul `js/src/jit/arm64/vixl/Cpu-vixl.cpp` y est remplacé.

Raccourcis sur l'accueil : dans `about:config`, `kumo.raccourcis`, par exemple `[["Wikipédia","https://fr.wikipedia.org/",""]]`. Le logo du site vient tout seul après une visite.

## Licences

Code : [MPL 2.0](LICENSE). Les dessins de chats appartiennent à TaoFx. Police Newsreader : OFL. uBlock Origin et 10ten : GPL 3. yt-dlp, deno et ffmpeg sont pris chez leurs auteurs à l'installation, avec leurs licences.

Kumo n'est ni fait ni soutenu par Mozilla. Firefox est une marque de la Mozilla Foundation.
