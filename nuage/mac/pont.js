// Le pont : ce que la barre et les pages de Kumo demandent d'habitude à Firefox, fourni ici par l'app (moteur de Safari, sur Mac).
// Chargé avant barre.js, accueil.js, reglages.js et biblio.js, qui restent les mêmes fichiers des deux côtés. « K » est posé par l'app.
"use strict";
(() => {
  const g = globalThis, dire = m => webkit.messageHandlers.kumo.postMessage(m), P = "kumo://pages/";
  g.kumoSafari = true; g.dire = dire;
  addEventListener("error", e => dire({ erreur: `${e.message} ${(e.filename ?? "").split("/").pop()}:${e.lineno}` })); addEventListener("unhandledrejection", e => dire({ erreur: "promesse " + (e.reason?.stack ?? e.reason) }));
  g.requestIdleCallback ??= (f, o) => setTimeout(() => f({ timeRemaining: () => 10, didTimeout: false }), Math.min(o?.timeout ?? 50, 50));

  // ---- Réglages : lus dans K, écrits par l'app, suivis partout
  const DEFAUT = { "kumo.lueur": true, "kumo.minuscules": true, "kumo.plume": true, "kumo.rangement": true }, cle = n => n.replace(/^kumo\./, "");
  const lire = (n, d) => n == "kumo.leger" ? false : n.startsWith("kumo.") && cle(n) in K ? K[cle(n)] : DEFAUT[n] ?? d, suivis = new Set();
  const prevenir = n => { for (const [b, o] of [...suivis]) if (n.startsWith(b)) try { (o.observe ?? o).call(o, null, "nsPref:changed", n); } catch (e) { console.error(e); } };
  const noter = (n, v) => { if (K[cle(n)] === v) return; K[cle(n)] = v; dire({ reglage: cle(n), valeur: v }); prevenir(n); };
  const prefs = { getBoolPref: (n, d) => !!lire(n, d), getCharPref: (n, d) => String(lire(n, d) ?? ""), getStringPref: (n, d) => String(lire(n, d) ?? ""), setBoolPref: noter, setCharPref: noter, setStringPref: noter,
    addObserver(n, o) { suivis.add([n, o]); }, removeObserver(n, o) { for (const x of suivis) if (x[0] == n && x[1] == o) suivis.delete(x); } };
  const sujets = new Map(), LANGUES = { fr: "fr", ja: "ja-JP-mac", en: "en-US" };
  const obs = { addObserver(o, s) { sujets.set(s, [...(sujets.get(s) ?? []), o]); }, removeObserver(o, s) { sujets.set(s, (sujets.get(s) ?? []).filter(x => x != o)); } };
  const annoncer = s => { for (const o of sujets.get(s) ?? []) try { (o.observe ?? o).call(o, g, s, null); } catch (e) { console.error(e); } };
  // Un thème change : les feuilles de style sont redemandées, sans éclair (l'ancienne part quand la neuve est là).
  const rhabiller = () => { for (const l of document.querySelectorAll('link[rel="stylesheet"]')) { const n = l.cloneNode(); n.href = l.href.split("?")[0] + "?" + K.theme + K.mode; n.onload = () => l.remove(); l.after(n); } };
  g.pontReglages = neufs => { // l'app annonce un changement, venu d'ici ou d'ailleurs
    const change = Object.keys(neufs).filter(k => JSON.stringify(K[k]) != JSON.stringify(neufs[k])), theme = g.pontTheme != neufs.theme; Object.assign(K, neufs); if (theme) { g.pontTheme = K.theme; rhabiller(); }
    if (change.includes("langue")) { change.push("minuscules"); annoncer("intl:app-locales-changed"); } for (const k of change) prevenir("kumo." + k);
  };
  g.pontTheme = K.theme;

  const uri = s => { let u = null; try { u = new URL(s); } catch {} const scheme = u?.protocol.slice(0, -1) ?? ""; return { spec: s ?? "", displaySpec: s ?? "", specIgnoringRef: (s ?? "").split("#")[0], scheme, host: u?.hostname ?? "", displayHostPort: u?.host ?? "" }; };
  // Domaine principal : les suffixes à deux étages les plus courants suffisent pour ranger les onglets.
  const base = u => { const p = u.host.split("."), n = /^(co|com|org|net|gov|ac|ne|or|go|gouv|edu)$/.test(p.at(-2)) && p.at(-1).length == 2 ? 3 : 2; if (/^[\d.]+$/.test(u.host) || p.length < 2) throw new Error("adresse seule"); return p.slice(-n).join("."); };
  g.Services = {
    prefs, obs, eTLD: { getBaseDomain: base }, io: { newURI: uri }, sysinfo: {}, appinfo: {}, scriptSecurityManager: { getSystemPrincipal: () => null },
    locale: { get appLocaleAsBCP47() { return LANGUES[K.langue] ?? "fr"; }, availableLocales: Object.values(LANGUES), set requestedLocales([l]) { const v = l.slice(0, 2); K.langue = v; dire({ reglage: "langue", valeur: v }); annoncer("intl:app-locales-changed"); prevenir("kumo.minuscules"); } },
    wm: { getEnumerator: () => [g, ...Array.from({ length: Math.max(0, (g.pontFenetres ?? 1) - 1) }, () => ({ closed: false }))] }, startup: { quit: () => dire({ faire: "quitter" }) }, prompt: { confirm: () => true }, scriptloader: { loadSubScript() {} },
    uriFixup: { getFixupURIInfo: t => ({ preferredURI: { spec: t, scheme: "texte" }, postData: null }) }, // l'app décide : adresse ou recherche
  };
  g.Ci = { nsIURIFixup: {}, nsIAppStartup: {}, nsIClipboardHelper: {}, nsIMacSharingService: {} };
  g.Cu = { reportError: e => console.error(e) };
  g.Cc = new Proxy({}, { get: (_, n) => ({ getService: () => /clipboardhelper/.test(n) ? { copyString: t => dire({ copier: t }) } : /macsharing/.test(n) ? { shareUrlWithPicker: () => dire({ faire: "partager" }) } : {} }) });

  // ---- Modules
  const MOTS = {};
  const mot = c => { c = MOTS[c] ?? c; const m = (K.tous?.[K.langue] ?? K.mots)[c] ?? c; return K.minuscules ? m.toLocaleLowerCase() : m; };
  const CHATS = { ambre: "A4", sauge: "B3", violette: "B4", nuit: "B2" };
  const Kumo = { chat: () => (K.chat == "auto" ? CHATS[K.theme] : K.chat) ?? "B4", raccourcis: () => K.raccourcis ?? [], dixten: () => K.aDixten ? { allume: !!K.dixten, changer: () => dire({ faire: "dixten" }) } : null };
  const ligne = o => ({ getResultByName: n => o[n] }), filtrer = (l, q) => l.filter(x => !q || (x[0] + " " + x[1]).toLowerCase().includes(q.toLowerCase()));
  const donnees = async n => (await fetch(`kumo://donnees/${n}.json`)).json();
  const PlacesUtils = {
    promiseDBConnection: async () => ({ executeCached: async (sql, { q }) => filtrer(await donnees(/moz_bookmarks/.test(sql) ? "favoris" : "historique"), q).slice(0, 1000).map(([url, title, d]) => ligne({ url, title, d: d * 1e6, guid: url })) }),
    history: { remove: async u => dire({ enlever: u, de: "historique" }) }, bookmarks: { remove: async u => dire({ enlever: u, de: "favoris" }) },
    favicons: { getFaviconForPage: async u => (await fetch("page-icon:" + u.spec).then(r => r.ok && r.headers.get("x-vide") != "1", () => false)) ? {} : null },
  };
  // Téléchargements et vidéos attrapées : l'app fait le travail et raconte.
  const travaux = new Map(); let numero = 0; const vues = new Set(), dl = new Map();
  const PHRASES = {};
  const Attraper = { pret: () => !!K.outils, lancer(url, format, suivi) {
    const n = ++numero; let ok, non; const fini = new Promise((a, b) => { ok = a; non = b; }); fini.catch(() => {}); travaux.set(n, { suivi, ok, non }); suivi({ etape: "prepare", part: null }); dire({ attraper: format, numero: n });
    return { fini, annuler: () => { dire({ annuler: n }); return fini.catch(() => {}); } };
  } };
  g.pontTravail = (n, e) => { const t = travaux.get(n); if (!t) return; if (e.chemin) { t.suivi({ etape: "fini", part: 1, titre: e.titre }); t.ok(e); travaux.delete(n); } else if (e.rate) { t.suivi({ etape: "rate", part: null }); t.non(Object.assign(new Error(e.rate), { code: e.rate })); travaux.delete(n); } else t.suivi(e); };
  g.pontTelechargement = e => {
    let d = dl.get(e.id); const neuf = !d; d ??= { id: e.id, startTime: new Date(), launch: () => dire({ lancer: d.target.path }), cancel: async () => dire({ annulerDl: d.id }), removePartialData: async () => {}, refresh: async () => {} }; dl.set(e.id, d);
    Object.assign(d, { target: { path: e.chemin, exists: true }, stopped: !!e.fini, succeeded: !!e.fini && !e.erreur, canceled: e.erreur == "annule", error: e.erreur && e.erreur != "annule" ? {} : null, hasProgress: e.part != null, progress: Math.round((e.part ?? 0) * 100) });
    for (const v of vues) neuf ? v.onDownloadAdded(d) : v.onDownloadChanged(d);
  };
  const liste = { add: async () => {}, remove: async d => { dl.delete(d.id); dire({ oublierDl: d.id }); for (const v of vues) v.onDownloadRemoved(d); }, addView: async v => vues.add(v), removeView: v => vues.delete(v) };
  const Downloads = { PUBLIC: 1, PRIVATE: 2, getList: async () => liste, createDownload: async () => ({ refresh: async () => {} }), getPreferredDownloadsDirectory: async () => "TELECHARGEMENTS" };
  class Fichier { constructor(c) { this.path = c; } launch() { dire({ lancer: this.path }); } reveal() { dire({ montrer: this.path }); } }
  const MODULES = { "Kumo.sys": { Kumo }, "mots.sys": { mot, langue: () => K.langue }, "attraper.sys": { Attraper }, "moteur.sys": { Moteur: { present: () => !!K.autre, partir: async () => dire({ moteur: "firefox" }) } }, "Downloads.sys": { Downloads }, "PlacesUtils.sys": { PlacesUtils },
    "Sanitizer.sys": { Sanitizer: { showUI: () => dire({ faire: "viderHistorique" }) } } };
  g.ChromeUtils = { importESModule: u => MODULES[u.split("/").pop().replace(/\.mjs$/, "")] ?? {}, generateQI: () => () => {} };
  g.PathUtils = { filename: c => c.split("/").pop() }; g.FileUtils = { File: Fichier }; g.PrivateBrowsingUtils = { isWindowPrivate: () => !!K.prive }; g.WebExtensionPolicy = { getByID: () => null };

  // ---- Une petite photo du haut de la page, pour la teinte de la barre. Safari n'a pas de filtre de dessin : on adoucit et on sature à la main (70 points de large).
  g.pontPhoto = async () => {
    const u = await webkit.messageHandlers.questions.postMessage({ photo: 1 }); if (!u) throw new Error("pas de photo"); const i = new Image(); i.src = u; await i.decode(); const w = i.width, h = i.height, c = Object.assign(document.createElement("canvas"), { width: w, height: h }), x = c.getContext("2d", { willReadFrequently: true });
    c.close = () => {}; x.drawImage(i, 0, 0); if ("filter" in x) return c; const d = x.getImageData(0, 0, w, h), a = d.data, nuit = matchMedia("(prefers-color-scheme: dark)").matches, s = nuit ? 1.9 : 1.6, l = nuit ? .55 : 1, N = [.054, .242, .399, .242, .054].map(v => v / .991);
    for (const [pas, n, m] of [[1, w, h], [w, h, w]]) { const b = a.slice(); for (let j = 0; j < m; j++) for (let k = 0; k < n; k++) { const ou = pas == 1 ? j * w + k : k * w + j; for (let q = 0; q < 3; q++) { let v = 0; for (let t = -2; t <= 2; t++) { const e = Math.max(0, Math.min(n - 1, k + t)); v += b[(pas == 1 ? j * w + e : e * w + j) * 4 + q] * N[t + 2]; } a[ou * 4 + q] = v; } } }
    for (let p = 0; p < a.length; p += 4) { const g = .213 * a[p] + .715 * a[p + 1] + .072 * a[p + 2]; for (let q = 0; q < 3; q++) a[p + q] = Math.max(0, Math.min(255, g + (a[p + q] - g) * s)) * l; } x.putImageData(d, 0, 0); return c;
  };

  // ---- La fenêtre vue depuis une page (accueil, réglages, bibliothèque)
  const PAGES = { "biblio.html#motsdepasse": "motsApple" };
  const aller = (u, ou) => { const c = PAGES[u.split("/").pop()]; c ? dire({ faire: c }) : dire({ aller: u, ou: ou == "tabshifted" ? "neuf" : ou ?? "current" }); };
  const appeler = new Proxy({}, { get: (_, f) => (...a) => dire({ barre: f, mots: a.filter(x => typeof x == "string") }) });
  const fenetre = { openTrustedLinkIn: (u, ou) => aller(u, ou), kumo: { ...Object.fromEntries(["ouvrirUblock", "ouvrirMenu", "ouvrirAttraper", "chercher"].map(f => [f, appeler[f]])), ouvrirPage: p => aller(P + p, "page"), ouvrirBiblio: v => v == "telechargements" ? appeler.ouvrirAttraper() : aller(P + "biblio.html#" + v, "page"), changerMoteur: () => dire({ moteur: "firefox" }), organiser() {} },
    openPreferences() {}, BrowserAddonUI: { openAddonsMgr() {} }, setTimeout: setTimeout.bind(g), navigator, browsingContext: null };
  fenetre.browsingContext = { topChromeWindow: fenetre }; g.browsingContext ??= { topChromeWindow: fenetre };
  g.pontFenetre = { uri, aller, mot, annoncer };
})();
