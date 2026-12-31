// Attraper : enregistre la vidéo ou le son d'une page, avec yt-dlp, deno et ffmpeg rangés dans l'app.
import { Subprocess } from "resource://gre/modules/Subprocess.sys.mjs";
const lazy = {};
ChromeUtils.defineESModuleGetters(lazy, {
  Downloads: "resource://gre/modules/Downloads.sys.mjs",
  DownloadPaths: "resource://gre/modules/DownloadPaths.sys.mjs",
  FileUtils: "resource://gre/modules/FileUtils.sys.mjs",
  ctypes: "resource://gre/modules/ctypes.sys.mjs",
  setTimeout: "resource://gre/modules/Timer.sys.mjs",
  clearTimeout: "resource://gre/modules/Timer.sys.mjs",
});
const { join } = PathUtils;

const SOURCE = "https://github.com/yt-dlp/yt-dlp/releases";
const OUTILS = join(Services.dirsvc.get("GreD", Ci.nsIFile).path, "outils");
// Dans le profil : le yt-dlp mis à jour, son cache, et un dossier de travail par vidéo.
const BASE = join(PathUtils.profileDir, "kumo-attraper"), TRAVAIL = join(BASE, "travail"), CACHE = join(BASE, "cache");
const PROGRAMME = "yt-dlp_macos", REGLAGE = "kumo.attraper.ytdlp";

const PHRASES = {
  adresse: "Cette adresse ne peut pas contenir de vidéo.",
  absent: "Il manque les outils pour attraper les vidéos.",
  annule: "Annulé.",
  protegee: "Cette vidéo est protégée : on ne peut pas l'attraper.",
  direct: "C'est du direct : attends la fin pour l'attraper.",
  liste: "Ouvre d'abord une vidéo.",
  robot: "Le site veut vérifier que tu n'es pas un robot. Réessaie plus tard.",
  privee: "Cette vidéo est privée.",
  age: "Cette vidéo est réservée aux adultes connectés.",
  pays: "Cette vidéo n'est pas disponible dans ton pays.",
  compte: "Il faut être connecté au site pour voir cette vidéo.",
  disparue: "Cette vidéo n'existe plus.",
  rien: "Aucune vidéo trouvée sur cette page.",
  refus: "Le site a refusé. Réessaie plus tard.",
  internet: "Pas d'internet, ou le site ne répond pas.",
  place: "Il n'y a plus assez de place sur le Mac.",
  empreinte: "La mise à jour reçue est abîmée : rien n'a changé.",
  rate: "Ça n'a pas marché. Réessaie plus tard.",
};
// Ce que dit yt-dlp, du plus précis au plus vague.
const SIGNES = [
  [/\bDRM\b/i, "protegee"],
  [/not a bot|captcha|unusual traffic/i, "robot"],
  [/live event will begin|premieres in|is (currently )?(live|offline)|livestream/i, "direct"],
  [/confirm your age|age.restricted|inappropriate for some/i, "age"],
  [/private/i, "privee"],
  [/(your|this) (country|location|region)|geo.?restrict/i, "pays"],
  [/log.?in|sign.?in|cookies|members.only|registered users|subscribers|HTTP Error 401/i, "compte"],
  [/No space left/i, "place"],
  [/HTTP Error (404|410)|unavailable|removed|terminated|does not exist/i, "disparue"],
  [/Unsupported URL|no (video|media|formats)|format is not available/i, "rien"],
  [/HTTP Error (403|429)|forbidden/i, "refus"],
  [/resolve|nodename|unreachable|refused|timed? ?out|reset by peer|Unable to (connect|download)|HTTP Error 5/i, "internet"],
];
// L'erreur porte aussi un code, pour pouvoir traduire la phrase, et le texte d'origine.
const erreur = (code, detail = "") => Object.assign(new Error(PHRASES[code]), { code, detail });
const comprendre = texte => erreur(SIGNES.find(([signe]) => signe.test(texte))?.[1] ?? "rate", texte);

// Seulement http et https, et jamais le nom ni le mot de passe écrits dans l'adresse.
// L'accueil de YouTube, une chaîne ou une liste : yt-dlp y prendrait une vidéo au hasard.
function verifier(url) {
  const u = URL.parse(url);
  if (!u || !/^https?:$/.test(u.protocol)) throw erreur("adresse");
  if (/(^|\.)youtube\.com$/.test(u.hostname) && !/^\/(watch\?(.*&)?v=|(shorts|live|embed|clip|v)\/)/.test(u.pathname + u.search)) throw erreur("liste");
  u.username = u.password = "";
  return u.href;
}

// Arrête un programme et tous ses enfants : on le fige d'abord, pour qu'il n'en lance pas d'autres.
function tuer(pid) {
  if (!pid) return;
  const c = lazy.ctypes, lib = c.open("/usr/lib/libSystem.B.dylib");
  try {
    const signal = lib.declare("kill", c.default_abi, c.int, c.int, c.int), liste = c.int.array(64);
    const enfants = lib.declare("proc_listchildpids", c.default_abi, c.int, c.int, liste.ptr, c.int);
    const finir = p => {
      const l = liste();
      signal(p, 17); // SIGSTOP
      for (let i = 0, n = Math.min(enfants(p, l.address(), 256), 64); i < n; i++) finir(l[i]);
      signal(p, 9);
    };
    finir(pid);
  } finally { lib.close(); }
}

// Le yt-dlp de l'app, ou celui du profil s'il est plus récent.
async function choisir() {
  const app = { version: (await IOUtils.readUTF8(join(OUTILS, "VERSIONS.txt"))).match(/^yt-dlp (\S+)/)[1], chemin: join(OUTILS, "yt-dlp", PROGRAMME) };
  const version = Services.prefs.getCharPref(REGLAGE, ""), chemin = join(BASE, "yt-dlp-" + version, PROGRAMME);
  return version > app.version && (await IOUtils.exists(chemin)) ? { version, chemin } : app;
}

const encours = new Set();
let menage;
// Un travail : son dossier, son programme, et de quoi l'arrêter.
class Travail {
  dossier = join(TRAVAIL, Services.uuid.generateUUID().toString().slice(1, 9));
  arreter() { this.arrete = true; tuer(this.pid); }
  // Lance un programme dans un environnement vide et donne chaque ligne à `ligne`. Rend ce qu'il a écrit comme erreurs.
  async lancer(command, args, ligne) {
    const proc = await Subprocess.call({
      command, arguments: args, stderr: "pipe", workdir: this.dossier,
      environment: { PATH: "/usr/bin:/bin", HOME: this.dossier, TMPDIR: this.dossier, DENO_DIR: join(CACHE, "deno"), LANG: "en_US.UTF-8" },
    });
    this.pid = proc.pid;
    if (this.arrete) tuer(proc.pid);
    proc.stdin.close();
    const lire = async (tuyau, f) => {
      let reste = "", bout;
      while ((bout = await tuyau.readString())) {
        const lignes = (reste + bout).split("\n");
        reste = lignes.pop();
        lignes.forEach(f);
      }
      if (reste) f(reste);
    };
    const erreurs = [];
    await Promise.all([lire(proc.stdout, ligne), lire(proc.stderr, l => erreurs.push(l))]);
    const { exitCode } = await proc.wait();
    this.pid = null;
    if (this.arrete) throw erreur("annule");
    return { exitCode, erreurs: erreurs.join("\n") };
  }
  async ytdlp(url, args, ligne) {
    // Au premier essai, efface ce qu'un arrêt brutal aurait laissé.
    await (menage ??= IOUtils.remove(TRAVAIL, { recursive: true, ignoreAbsent: true }));
    await IOUtils.makeDirectory(this.dossier);
    const { exitCode, erreurs } = await this.lancer((await choisir()).chemin, [
      "--no-config", "--no-plugin-dirs", "--no-warnings", "--no-playlist", "--playlist-items", "1", "--cache-dir", CACHE, "--socket-timeout", "15",
      "--no-js-runtimes", "--js-runtimes", "deno:" + join(OUTILS, "deno"), "--ffmpeg-location", join(OUTILS, "ffmpeg"), ...args, "--", url,
    ], ligne);
    if (exitCode) throw comprendre(erreurs);
  }
  // Lance le travail, puis efface son dossier quoi qu'il arrive.
  async faire(f) {
    encours.add(this);
    try { return await f(); } finally {
      encours.delete(this);
      tuer(this.pid); // seulement si une erreur est venue d'ici pendant qu'il tournait
      await IOUtils.remove(this.dossier, { recursive: true, ignoreAbsent: true }).catch(Cu.reportError);
    }
  }
}
// Quitter Kumo arrête tout : rien ne continue dans son dos.
Services.obs.addObserver(() => encours.forEach(t => t.arreter()), "quit-application-granted");

const FORMATS = {
  // H.264 et AAC, lisibles partout, dans la meilleure définition ; sinon ce qu'il y a de mieux, rangé dans un MP4.
  mp4: ["-f", "bv*[vcodec^=avc1]+ba[acodec^=mp4a]/b[vcodec^=?avc1][acodec^=?mp4a]/bv*+ba/b", "-S", "res,vcodec:h264,acodec:aac", "--merge-output-format", "mp4", "--remux-video", "mp4"],
  mp3: ["-f", "ba/b", "-x", "--audio-format", "mp3", "--audio-quality", "0", "--embed-metadata", "--embed-thumbnail", "--convert-thumbnails", "jpg"],
};
const INFOS = "%(.{title,duration,thumbnail,is_live,requested_formats})j";

export const Attraper = {
  // Vrai si les trois programmes sont là.
  pret: () => [["yt-dlp", PROGRAMME], ["deno"], ["ffmpeg"]].every(n => new lazy.FileUtils.File(join(OUTILS, ...n)).exists()),

  // Ce qu'il y a à attraper sur cette page, ou null. Jamais plus de 20 secondes.
  async regarder(url) {
    const t = new Travail(), minuterie = lazy.setTimeout(() => t.arreter(), 19000);
    let infos = null;
    try {
      const adresse = verifier(url);
      await t.faire(() => t.ytdlp(adresse, ["--print", INFOS], l => { if (l.startsWith("{")) infos = JSON.parse(l); }));
    } catch (e) { return null; } finally { lazy.clearTimeout(minuterie); }
    if (!infos) return null;
    return { titre: infos.title, duree: infos.duration ?? null, vignette: infos.thumbnail ?? null, direct: !!infos.is_live };
  },

  // Attrape la vidéo ("mp4") ou le son ("mp3") et le range dans le dossier des téléchargements.
  lancer(url, format, suivi = () => {}) {
    const t = new Travail();
    let titre = null, fichier = null, direct = false, poids = [], ids = [], dernier = 0;
    const dire = (etape, part = null, message = "") => suivi({ etape, part, titre, message });
    // Vidéo et son arrivent souvent en deux fichiers : chacun compte selon sa taille.
    const avancer = p => {
      const n = Math.max(ids.indexOf(p.id), 0), total = p.total_bytes ?? p.total_bytes_estimate;
      const part = total ? Math.min(p.downloaded_bytes / total, 1) : p.status == "finished" ? 1 : null;
      if (part == null) return dire("telecharge");
      dire("telecharge", dernier = Math.max(dernier, poids.slice(0, n).reduce((a, b) => a + b, 0) + part * poids[n]));
    };
    const lignes = {
      INFOS(i) {
        titre = i.title;
        if ((direct = !!i.is_live)) return t.arreter();
        const f = i.requested_formats ?? [{}], tailles = f.map(x => x.filesize ?? x.filesize_approx), somme = tailles.reduce((a, b) => a + b, 0);
        ids = f.map(x => x.format_id);
        poids = tailles.map(x => (somme ? x / somme : 1 / f.length));
        dire("telecharge", 0);
      },
      PART: avancer,
      CONVERTIT: () => dire("convertit"),
      FICHIER(f) { fichier = f; },
    };
    const fini = t.faire(async () => {
      if (!Object.hasOwn(FORMATS, format)) throw erreur("rate", "format inconnu : " + format);
      const adresse = verifier(url);
      if (!Attraper.pret()) throw erreur("absent");
      dire("prepare");
      await t.ytdlp(adresse, [
        ...FORMATS[format], "--no-simulate", "--progress", "--newline", "--progress-delta", "0.2", "--no-mtime", "-N", "4", "-o", "%(title).180B.%(ext)s",
        "--progress-template", 'download:KUMO PART {"id":%(info.format_id)j,"p":%(progress.{status,downloaded_bytes,total_bytes,total_bytes_estimate})j}',
        "--print", "before_dl:KUMO INFOS " + INFOS, "--print", "post_process:KUMO CONVERTIT 0", "--print", "after_move:KUMO FICHIER %(filepath)j",
      ], l => {
        const [, quoi, json] = l.match(/KUMO (\w+) (.*)/) ?? [];
        if (!quoi || t.arrete) return;
        const d = JSON.parse(json);
        lignes[quoi](quoi == "PART" ? { id: d.id, ...d.p } : d);
      });
      if (!fichier) throw erreur("rien");
      // Le fichier n'arrive dans les téléchargements qu'une fois fini, sans jamais en écraser un autre.
      const dossier = await lazy.Downloads.getPreferredDownloadsDirectory();
      await IOUtils.makeDirectory(dossier);
      const cible = lazy.DownloadPaths.createNiceUniqueFile(new lazy.FileUtils.File(join(dossier, PathUtils.filename(fichier))));
      await IOUtils.move(fichier, cible.path);
      dire("fini", 1);
      return { chemin: cible.path, titre };
    }).catch(e => {
      const vraie = direct ? erreur("direct") : e.code in PHRASES ? e : erreur("rate", String(e));
      dire("rate", null, vraie.message);
      throw vraie;
    });
    fini.catch(() => {}); // l'erreur passe aussi par `suivi`
    return { fini, annuler: () => { t.arreter(); return fini.catch(() => {}); } };
  },

  // Prend le dernier yt-dlp officiel, dans le profil : l'app signée ne change pas. Rend { version, change }.
  async mettreAJour() {
    const actuelle = (await choisir()).version, t = new Travail();
    const prendre = async (adresse, method = "GET") => {
      const r = await fetch(adresse, { method, credentials: "omit", cache: "no-store" }).catch(e => { throw erreur("internet", String(e)); });
      if (!r.ok) throw erreur("internet", adresse + " : " + r.status);
      return r;
    };
    const version = (await prendre(SOURCE + "/latest", "HEAD")).url.split("/").pop();
    if (!/^\d{4}\.\d\d\.\d\d[\d.]*$/.test(version)) throw erreur("rate", "version illisible : " + version);
    if (version <= actuelle) return { version: actuelle, change: false };
    return t.faire(async () => {
      const lieu = `${SOURCE}/download/${version}/`, zip = join(t.dossier, "yt-dlp.zip"), neuf = join(t.dossier, "neuf"), place = join(BASE, "yt-dlp-" + version);
      const attendue = (await (await prendre(lieu + "SHA2-256SUMS")).text()).match(/^([0-9a-f]{64}) [ *]yt-dlp_macos\.zip$/m)?.[1];
      await IOUtils.makeDirectory(t.dossier);
      await IOUtils.write(zip, new Uint8Array(await (await prendre(lieu + "yt-dlp_macos.zip")).arrayBuffer()));
      if (!attendue || (await IOUtils.computeHexDigest(zip, "sha256")) != attendue) throw erreur("empreinte");
      await t.lancer("/usr/bin/ditto", ["-x", "-k", zip, neuf], () => {});
      // On ne l'adopte que s'il démarre et dit la bonne version.
      let dite = "";
      const { erreurs } = await t.lancer(join(neuf, PROGRAMME), ["--no-config", "--version"], l => { dite += l; });
      if (dite != version) throw erreur("rate", "yt-dlp ne démarre pas : " + erreurs);
      await IOUtils.remove(place, { recursive: true, ignoreAbsent: true });
      await IOUtils.move(neuf, place);
      Services.prefs.setCharPref(REGLAGE, version);
      // Les anciens s'en vont, sauf si un téléchargement s'en sert encore.
      if (encours.size == 1) for (const d of await IOUtils.getChildren(BASE)) if (/\/yt-dlp-[^/]+$/.test(d) && d != place) await IOUtils.remove(d, { recursive: true });
      return { version, change: true };
    });
  },
};
