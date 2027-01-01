// Deux moteurs dans un seul Kumo. Un seul tourne à la fois ; en changeant, on laisse ses affaires dans un dossier commun et l'autre les reprend.
// Le fichier des connexions ne vit que le temps du redémarrage, lisible par ce compte seulement.
import { PlacesUtils } from "resource://gre/modules/PlacesUtils.sys.mjs";
const ACCUEIL = "chrome://kumo/content/accueil.html", LEUR_ACCUEIL = "kumo://pages/accueil.html";
const SUPPORT = PathUtils.join(Services.dirsvc.get("Home", Ci.nsIFile).path, "Library", "Application Support", "Kumo", "partage");
// Un profil d'essai a son propre dossier : il ne touche jamais aux vraies affaires.
const DOSSIER = () => Services.prefs.getStringPref("kumo.partage", "") || SUPPORT;
const lieu = n => PathUtils.join(DOSSIER(), n);
const lire = async n => { try { return JSON.parse(await IOUtils.readUTF8(lieu(n))); } catch { return null; } };
async function poser(n, v) { const t = lieu(n); await IOUtils.writeUTF8(t, "", { tmpPath: t + ".tmp" }); await IOUtils.setPermissions(t, 0o600); await IOUtils.writeUTF8(t, typeof v == "string" ? v : JSON.stringify(v)); }
// Les réglages que les deux moteurs comprennent.
const OUI = ["minuscules", "rangement", "plusSuit", "plume", "transparence"], CHOIX = { mode: ["auto", "clair", "sombre"], chat: ["auto", "A1", "A3", "A4", "B2", "B3", "B4"] };
const reglages = () => ({ ...Object.fromEntries(OUI.map(k => [k, Services.prefs.getBoolPref("kumo." + k, !/plusSuit|transparence/.test(k))])), ...Object.fromEntries(Object.keys(CHOIX).map(k => [k, Services.prefs.getCharPref("kumo." + k, "auto")])), langue: Services.locale.appLocaleAsBCP47.slice(0, 2), zoom: +Services.prefs.getStringPref("kumo.zoom", "1") || 1 });
function regler(r = {}, fenetre = null) {
  if (r.zoom >= .3 && r.zoom <= 5) fenetre?.kumo?.zoomer(r.zoom);
  for (const k of OUI) if (typeof r[k] == "boolean" || r[k] === 0 || r[k] === 1) Services.prefs.setBoolPref("kumo." + k, !!r[k]);
  for (const k in CHOIX) if (CHOIX[k].includes(r[k])) Services.prefs.setCharPref("kumo." + k, r[k]);
  const l = ["fr", "ja", "en"].includes(r.langue) && Services.locale.availableLocales.find(l => l.startsWith(r.langue));
  if (l && !Services.locale.appLocaleAsBCP47.startsWith(r.langue)) Services.locale.requestedLocales = [l];
}
const web = u => /^https?:/.test(u);

export const Moteur = {
  present() { const f = Services.dirsvc.get("XREExeF", Ci.nsIFile).parent; f.append("Kumo-safari"); return f.exists(); },

  async partir(fenetre, relancer = true) {
    await IOUtils.makeDirectory(DOSSIER(), { permissions: 0o700 });
    const g = fenetre.gBrowser, base = await PlacesUtils.promiseDBConnection();
    const onglets = g.tabs.map(t => [t.linkedBrowser.currentURI.spec, t.label]).map(([u, t]) => (web(u) ? [u, t] : [LEUR_ACCUEIL, "kumo."]));
    await poser("historique.json", (await base.executeCached("SELECT url, title, last_visit_date / 1000000 d FROM moz_places WHERE hidden = 0 AND last_visit_date NOT NULL ORDER BY d DESC LIMIT 4000")).map(r => [r.getResultByName("url"), r.getResultByName("title") ?? "", r.getResultByName("d")]).filter(x => web(x[0])));
    await poser("favoris.json", (await base.executeCached("SELECT h.url, COALESCE(NULLIF(b.title, ''), h.title, '') t, b.dateAdded / 1000000 d FROM moz_bookmarks b JOIN moz_places h ON h.id = b.fk JOIN moz_bookmarks p ON p.id = b.parent JOIN moz_bookmarks q ON q.id = p.parent WHERE b.type = 1 AND q.guid <> 'tags________' GROUP BY h.url ORDER BY d DESC")).map(r => [r.getResultByName("url"), r.getResultByName("t"), r.getResultByName("d")]).filter(x => web(x[0])));
    const meme = { [Ci.nsICookie.SAMESITE_LAX]: "lax", [Ci.nsICookie.SAMESITE_STRICT]: "strict", [Ci.nsICookie.SAMESITE_NONE]: "none" };
    await poser("connexions.json", Services.cookies.cookies.filter(c => !Object.values(c.originAttributes).some(Boolean)).map(c => ({ hote: c.host, chemin: c.path, nom: c.name, valeur: c.value, sur: c.isSecure, http: c.isHttpOnly, fin: c.isSession ? null : c.expiry, meme: meme[c.sameSite] ?? "" })));
    await poser("onglets.json", { de: "firefox", actuel: g.tabs.indexOf(g.selectedTab), theme: Services.prefs.getCharPref("kumo.theme"), reglages: reglages(), onglets });
    await poser("moteur", "safari");
    if (!relancer) return;
    const app = Services.dirsvc.get("XREExeF", Ci.nsIFile).parent.parent.parent.path, p = Cc["@mozilla.org/process/util;1"].createInstance(Ci.nsIProcess);
    p.init(new fenetre.FileUtils.File("/bin/sh"));
    const args = ["-c", '(while kill -0 "$1" 2>/dev/null; do sleep .2; done; sleep .3; /usr/bin/open "$2") >/dev/null 2>&1 &', "sh", String(Services.appinfo.processID), app];
    p.runw(false, args, args.length);
    fenetre.kumo.quitter();
  },

  // Au démarrage : y a-t-il des affaires laissées par l'autre moteur ?
  async arriver(fenetre) {
    const o = await lire("onglets.json");
    if (o?.de != "safari") return;
    const connexions = (await lire("connexions.json")) ?? [], oublies = (await lire("oublies.json")) ?? {};
    for (const n of ["onglets.json", "connexions.json", "oublies.json"]) await IOUtils.remove(lieu(n), { ignoreAbsent: true });
    const meme = { lax: Ci.nsICookie.SAMESITE_LAX, strict: Ci.nsICookie.SAMESITE_STRICT, none: Ci.nsICookie.SAMESITE_NONE };
    for (const c of connexions) {
      const fin = c.fin ?? Date.now() + 864e5 * 30;
      try { if (fin > Date.now()) Services.cookies.add(c.hote, c.chemin || "/", c.nom, c.valeur, !!c.sur, !!c.http, c.fin == null, Services.cookies.maybeCapExpiry?.(fin) ?? fin, {}, meme[c.meme] ?? Ci.nsICookie.SAMESITE_UNSET, c.sur ? Ci.nsICookie.SCHEME_HTTPS : Ci.nsICookie.SCHEME_UNSET); } catch {}
    }
    // Ce qui a été effacé là-bas l'est ici aussi, avant d'ajouter le reste.
    if (oublies.avant) await PlacesUtils.history.removeVisitsByFilter({ endDate: new Date(oublies.avant * 1000) });
    for (const u of oublies.historique ?? []) await PlacesUtils.history.remove(u).catch(() => {});
    for (const u of oublies.favoris ?? []) await PlacesUtils.bookmarks.fetch({ url: u }, b => PlacesUtils.bookmarks.remove(b.guid)).catch(() => {});
    const h = ((await lire("historique.json")) ?? []).filter(x => web(x[0])).map(([url, title, d]) => ({ url, title, visits: [{ date: new Date(Math.min(d * 1000, Date.now())) }] }));
    const connus = new Set((await (await PlacesUtils.promiseDBConnection()).execute("SELECT url || ' ' || (last_visit_date / 1000000) k FROM moz_places WHERE last_visit_date NOT NULL")).map(r => r.getResultByName("k")));
    const neufs = h.filter(x => !connus.has(x.url + " " + Math.round(+x.visits[0].date / 1000)));
    if (neufs.length) await PlacesUtils.history.insertMany(neufs).catch(Cu.reportError);
    for (const [url, title] of ((await lire("favoris.json")) ?? []).reverse()) if (web(url) && !(await PlacesUtils.bookmarks.fetch({ url }))) await PlacesUtils.bookmarks.insert({ parentGuid: PlacesUtils.bookmarks.unfiledGuid, url, title }).catch(Cu.reportError);
    if (["nuit", "ambre", "sauge", "violette"].includes(o.theme)) Services.prefs.setCharPref("kumo.theme", o.theme);
    regler(o.reglages, fenetre);
    // Les onglets de là-bas remplacent ceux d'ici ; seul celui qu'on regardait se charge.
    const { SessionStore } = ChromeUtils.importESModule("resource:///modules/sessionstore/SessionStore.sys.mjs");
    await SessionStore.promiseAllWindowsRestored;
    const g = fenetre.gBrowser, vieux = [...g.tabs], systeme = Services.scriptSecurityManager.getSystemPrincipal(), liste = (o.onglets ?? []).filter(x => web(x[0]) || x[0].startsWith("kumo:"));
    if (!liste.length) return;
    const poses = liste.map(([u, t], i) => { const ici = web(u) ? u : u.endsWith("/emmenager.html") ? "chrome://kumo/content/emmenager.html" : ACCUEIL, actuel = i == o.actuel; return g.addTab(ici, { triggeringPrincipal: systeme, createLazyBrowser: !actuel && web(u), lazyTabTitle: !actuel && web(u) ? t || undefined : undefined }); });
    g.selectedTab = poses[o.actuel] ?? poses[0];
    for (const t of vieux) g.removeTab(t, { animate: false, skipSessionStore: true });
  },
};
