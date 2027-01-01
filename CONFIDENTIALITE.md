# zéro donnée

Kumo n'envoie **aucune donnée** : pas de compte, pas de statistiques, pas d'identifiant, pas de rapport de plantage, pas de publicité. Il n'existe aucun serveur Kumo, donc rien ne peut y arriver.

Historique, favoris, mots de passe et réglages restent sur le Mac.

## qui est contacté, et pourquoi

Un navigateur contacte forcément les sites ouverts. Voici tout le reste, mesuré sur un Mac, un iPad mini 4 et un iPad Air 2, avec un profil neuf laissé ouvert sans rien faire (Kumo 0.3.0, janvier 2027). Ces serveurs **donnent une liste ou un fichier** et voient, comme tout serveur, l'adresse internet du Mac. Ils ne reçoivent ni les sites visités, ni un nom, sauf l'exception indiquée plus bas.

### moteur Safari

Kumo ouvert sur son accueil : **aucune connexion**.

| quand | qui | pourquoi |
|---|---|---|
| en naviguant | Apple, avec les listes de Google | l'alerte « site frauduleux » de macOS |
| 10ten allumé | `data.10ten.life` | son dictionnaire |
| connexion avec un iPhone | `cable.auth.com` (Apple) ou `cable.ua5v.com` (Google, pour un Android) | relie le Mac au téléphone, le temps d'une connexion ; le contenu est chiffré |

Les listes anti-pub sont dans l'app : rien à télécharger.

### moteur Firefox

| qui | pourquoi |
|---|---|
| **Mozilla**, et seulement pour ce moteur : `firefox.settings.services.mozilla.com`, `firefox-settings-attachments.cdn.mozilla.net`, `content-signature-2.cdn.mozilla.net` | listes de sécurité (certificats révoqués, extensions dangereuses) et fichiers de traduction. C'est Firefox qui fonctionne ainsi, pas un ajout de Kumo |
| **Google** : `safebrowsing.googleapis.com` | la liste des sites dangereux. Exception : si une adresse ressemble à une adresse de la liste, un bout de son empreinte (pas l'adresse elle-même) est envoyé pour vérifier |
| les auteurs des listes d'uBlock Origin : `ublockorigin.github.io`, `ublockorigin.pages.dev`, `cdn.jsdelivr.net`, `filters.adtidy.org`, `pgl.yoyo.org`, `curbengh.github.io`, `malware-filter.gitlab.io`, `publicsuffix.org` | listes anti-pub à jour |
| `data.10ten.life` | le dictionnaire de 10ten |

### seulement sur demande

- enregistrer une vidéo : le site de la vidéo, et GitHub pour tenir yt-dlp à jour
- vidéos protégées (éteint d'office) : Mozilla et Google, pour le lecteur Widevine
- chercher : le moteur de recherche. Rien n'est envoyé pendant la frappe
- l'installateur : GitHub

## ce que Kumo a coupé

- toute la télémétrie de Firefox, éteinte et verrouillée, ainsi que ses études, ses rapports de plantage, ses suggestions et ses contenus sponsorisés
- les rapports d'erreur de 10ten, qui partaient chez Bugsnag
- les vérifications de version des extensions, les modules vidéo de Google et de Cisco, la position par Google
- les connexions d'avance vers des sites pas encore ouverts

Un garde dans Kumo refuse en plus toute connexion du moteur ou d'une extension vers les serveurs de mesure connus, même si un réglage changeait.

## la fenêtre de conditions de Firefox

Kumo ne l'affiche pas : elle annonce des envois de données que Kumo ne fait pas. Rien n'est enregistré comme accepté. Le code de Firefox reste sous [MPL 2.0](LICENSE).

## vérifier

La mesure est refaisable. `python3 scripts/ecouter-safari.py /Applications/Kumo.app 40` note les connexions du moteur Safari ; avec une adresse en plus, il montre qu'il sait les voir. `python3 scripts/ecouter.py /Applications/Kumo.app dossier-neuf 240` ouvre le moteur Firefox sur un profil neuf et note chaque serveur contacté.
