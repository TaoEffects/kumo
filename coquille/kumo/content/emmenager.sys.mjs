// Emménager : reprendre ses connexions, son historique, ses favoris et ses mots de passe d'un navigateur de la famille Chrome.
// Tout se passe sur le Mac. C'est macOS qui demande l'autorisation de lire la clé de Chrome ; sans elle, rien n'est lisible.
import { MigrationUtils } from "resource:///modules/MigrationUtils.sys.mjs";
import { Sqlite } from "resource://gre/modules/Sqlite.sys.mjs";
const SOURCES = [
  { nom: "Chrome", cle: "chrome", dossier: "Google/Chrome", service: "Chrome Safe Storage", compte: "Chrome" },
  { nom: "Brave", cle: "brave", dossier: "BraveSoftware/Brave-Browser", service: "Brave Browser Safe Storage", compte: "Brave Browser" },
  { nom: "Edge", cle: "chromium-edge", dossier: "Microsoft Edge", service: "Microsoft Edge Safe Storage", compte: "Microsoft Edge" },
  { nom: "Vivaldi", cle: "vivaldi", dossier: "Vivaldi", service: "Vivaldi Safe Storage", compte: "Vivaldi" },
];
const BASE = PathUtils.join(Services.dirsvc.get("Home", Ci.nsIFile).path, "Library", "Application Support");
const octets = t => new TextEncoder().encode(t), texte = new TextDecoder("utf-8", { fatal: true });
const site = h => { try { return Services.eTLD.getBaseDomainFromHost(h.replace(/^\./, "")); } catch { return h.replace(/^\./, ""); } };

async function clef(phrase) {
  const k = await crypto.subtle.importKey("raw", octets(phrase), "PBKDF2", false, ["deriveKey"]);
  return crypto.subtle.deriveKey({ name: "PBKDF2", salt: octets("saltysalt"), iterations: 1003, hash: "SHA-1" }, k, { name: "AES-CBC", length: 128 }, false, ["decrypt"]);
}

export const Emmenager = {
  // Les profils présents, le plus récemment utilisé d'abord.
  async sources() {
    const o = [];
    for (const s of SOURCES) {
      const racine = PathUtils.join(BASE, ...s.dossier.split("/"));
      if (!(await IOUtils.exists(racine))) continue;
      let noms = {};
      try { noms = JSON.parse(await IOUtils.readUTF8(PathUtils.join(racine, "Local State"))).profile.info_cache; } catch {}
      for (const d of await IOUtils.getChildren(racine)) {
        const id = PathUtils.filename(d);
        if (!/^(Default|Profile \d+)$/.test(id)) continue;
        for (const f of [PathUtils.join(d, "Network", "Cookies"), PathUtils.join(d, "Cookies")]) {
          if (!(await IOUtils.exists(f))) continue;
          o.push({ ...s, id, profil: noms[id]?.name ?? id, cookies: f, date: (await IOUtils.stat(f)).lastModified });
          break;
        }
      }
    }
    return o.sort((a, b) => b.date - a.date);
  },

  // Rend { repris, sites, rates }. Les sites repris remplacent ceux de Kumo en entier : un mélange des deux déconnecterait.
  async connexions(source, phrase = null) {
    phrase ??= Cc["@mozilla.org/profile/migrator/keychainmigrationutils;1"].getService(Ci.nsIKeychainMigrationUtils).getGenericPassword(source.service, source.compte);
    const k = await clef(phrase), iv = new Uint8Array(16).fill(32);
    // On lit une copie : Chrome peut rester ouvert. Elle est effacée juste après.
    const copie = PathUtils.join(PathUtils.tempDir, "kumo-" + Services.uuid.generateUUID().toString().slice(1, -1));
    let lignes, version, base;
    try {
      for (const q of ["", "-journal", "-wal"]) if (await IOUtils.exists(source.cookies + q)) await IOUtils.copy(source.cookies + q, copie + q);
      await IOUtils.setPermissions(copie, 0o600);
      base = await Sqlite.openConnection({ path: copie });
      version = +(await base.execute("SELECT value FROM meta WHERE key = 'version'"))[0].getResultByIndex(0);
      lignes = (await base.execute("SELECT host_key, path, name, value, encrypted_value, is_secure, is_httponly, has_expires, expires_utc / 1000 - 11644473600000 AS fin, samesite, source_scheme FROM cookies WHERE top_frame_site_key = ''"))
        .map(r => ["host_key", "path", "name", "value", "encrypted_value", "is_secure", "is_httponly", "has_expires", "fin", "samesite", "source_scheme"].map(c => r.getResultByName(c)));
    } finally {
      await base?.close().catch(() => {});
      for (const q of ["", "-journal", "-wal", "-shm"]) await IOUtils.remove(copie + q, { ignoreAbsent: true });
    }
    const pris = new Map();
    let rates = 0;
    for (const [hote, chemin, nom, clair, chiffre, sur, http, dure, fin, meme, schema] of lignes) {
      if (dure && fin < Date.now()) continue;
      let v = clair;
      try {
        const o = Uint8Array.from(chiffre);
        if (o.length) {
          if (String.fromCharCode(...o.slice(0, 3)) != "v10") throw new Error("format");
          let c = new Uint8Array(await crypto.subtle.decrypt({ name: "AES-CBC", iv }, k, o.slice(3)));
          if (version >= 24) c = c.slice(32); // l'empreinte du site, collée devant depuis Chrome 130
          v = texte.decode(c);
        }
      } catch { rates++; continue; }
      const s = site(hote);
      (pris.get(s) ?? pris.set(s, []).get(s)).push([hote, chemin, nom, v, !!sur, !!http, !dure, dure ? fin : Date.now() + 864e5 * 30, {}, { 0: Ci.nsICookie.SAMESITE_NONE, 1: Ci.nsICookie.SAMESITE_LAX, 2: Ci.nsICookie.SAMESITE_STRICT }[meme] ?? Ci.nsICookie.SAMESITE_UNSET, schema == 1 ? Ci.nsICookie.SCHEME_HTTP : Ci.nsICookie.SCHEME_HTTPS]);
    }
    let repris = 0;
    for (const [s, liste] of pris) {
      for (const c of Services.cookies.getCookiesFromHost(s, {})) Services.cookies.remove(c.host, c.name, c.path, c.originAttributes);
      for (const c of liste) {
        if (!c[6]) c[7] = Services.cookies.maybeCapExpiry?.(c[7]) ?? c[7];
        try { const r = Services.cookies.add(...c); r && r.result != Ci.nsICookieValidation.eOK ? rates++ : repris++; } catch { rates++; }
      }
    }
    return { repris, sites: pris.size, rates };
  },

  // Le reste : Firefox sait déjà faire.
  async reste(source, quoi) {
    const T = MigrationUtils.resourceTypes, m = await MigrationUtils.getMigrator(source.cle);
    if (!m) throw new Error("absent");
    const types = (quoi.historique ? T.HISTORY : 0) | (quoi.favoris ? T.BOOKMARKS : 0) | (quoi.motsdepasse ? T.PASSWORDS : 0);
    if (!types) return;
    await m.migrate(types, false, (await m.getSourceProfiles()).find(p => p.id == source.id) ?? { id: source.id, name: source.profil });
  },
};
