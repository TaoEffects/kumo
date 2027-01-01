import { mot, langue } from "resource://kumo/mots.sys.mjs";
import { Kumo } from "resource://kumo/Kumo.sys.mjs";

const fenetre = window.browsingContext.topChromeWindow, P = Services.prefs;
const CIELS = { ambre: ["#f3b27c", "#e98a7c"], sauge: ["#a9cfae", "#74ab9c"], violette: ["#b79af0", "#8a6be0"], nuit: ["#4a5fc9", "#1f2a66"] };
const CHATS = ["B4", "B2", "B3", "A4", "A3", "A1"];

function el(nom, attributs = {}, ...enfants) {
  const e = document.createElement(nom);
  for (const [k, v] of Object.entries(attributs)) k.startsWith("on") ? e.addEventListener(k.slice(2), v) : e.setAttribute(k, v);
  e.append(...enfants);
  return e;
}
const lire = r => P.getCharPref("kumo." + r), noter = (r, v) => P.setCharPref("kumo." + r, v);
let rang = 0;
const bloc = (titre, phrase, large, ...contenu) => el("section", { class: "verre" + (large ? " large" : ""), style: `--n: ${++rang}` }, el("h2", {}, mot(titre)), ...(phrase ? [el("p", {}, mot(phrase))] : []), ...contenu);
const appui = (reglage, v, attributs, ...enfants) => el("button", { ...attributs, "aria-pressed": lire(reglage) == v, onclick: () => noter(reglage, v) }, ...enfants);
const choix = (reglage, valeurs) => el("div", { class: "choix", role: "group" }, ...valeurs.map(v => appui(reglage, v, {}, mot(v))));
function bascule(texte, phrase, actif, changer) {
  const b = el("button", { class: "ligne", role: "switch", "aria-checked": actif, onclick: () => { const v = b.getAttribute("aria-checked") != "true"; b.setAttribute("aria-checked", v); changer(v); } },
    el("span", {}, mot(texte), el("small", {}, mot(phrase))), el("i", { class: "bascule" }));
  return b;
}
const reglage = (texte, phrase, nom) => bascule(texte, phrase, P.getBoolPref(nom, true), v => P.setBoolPref(nom, v));
function lien(texte, phrase, action) {
  const s = document.createElementNS("http://www.w3.org/2000/svg", "svg"), p = document.createElementNS("http://www.w3.org/2000/svg", "path");
  s.setAttribute("viewBox", "0 0 24 24");
  p.setAttribute("d", "M10 6.500 15.500 12 10 17.500");
  s.append(p);
  return el("button", { class: "ligne", onclick: action }, el("span", {}, mot(texte), ...(phrase ? [el("small", {}, mot(phrase))] : [])), s);
}

// Moteur Safari : qui chasse les pubs ? Personne, l'app elle-même, ou uBlock Origin Lite.
function bloqueurs() {
  const ici = P.getCharPref("kumo.bloqueur"), v = ["aucun", "integre", ...(K.aUblock ? ["ublock"] : [])];
  return [el("div", { class: "ligne" }, el("span", {}, mot("bloqueur"), el("small", {}, mot("bloqueur_" + ici))), el("div", { class: "choix moteur", role: "group" }, ...v.map(n => el("button", { "aria-pressed": n == ici, onclick: () => { if (n != ici) { K.bloqueur = n; dire({ bloquer: n }); document.documentElement.classList.add("pose"); dessiner(); } } }, mot(n == "ublock" ? "ublockCourt" : n))))),
    ...(ici == "ublock" ? [lien("ublock", "ublockPhrase", () => dire({ faire: "ouvrirUblock" }))] : [])];
}
// Le moteur : un petit curseur. Kumo demande avant de redémarrer ; si on annule, rien ne bouge.
function moteur() {
  const ici = window.kumoSafari ? "safari" : "firefox";
  return el("div", { class: "choix moteur", role: "group", title: mot("moteurDemande") }, ...["safari", "firefox"].map(m => el("button", { "aria-pressed": m == ici, onclick: () => { if (m != ici) fenetre.kumo.changerMoteur(); } }, P.getBoolPref("kumo.minuscules", true) ? m : m[0].toUpperCase() + m.slice(1))));
}
function langues() {
  const dispo = Services.locale.availableLocales;
  return el("div", { class: "choix", role: "group", "aria-label": mot("langue") }, ...[["fr", "français"], ["ja", "日本語"], ["en", "english"]].map(([code, nom]) =>
    el("button", { lang: code, "aria-pressed": langue() == code, onclick: () => { const v = dispo.find(l => l.startsWith(code)); if (v) Services.locale.requestedLocales = [v]; } }, nom)));
}

// Kumo ouvre-t-il les liens des autres apps ? macOS pose la question, la page montre la réponse.
const COQUE = window.kumoSafari ? null : Cc["@mozilla.org/browser/shell-service;1"]?.getService(Ci.nsIShellService);
const estDefaut = () => { try { return window.kumoSafari ? !!K.defaut : !!COQUE?.isDefaultBrowser(false, true); } catch { return false; } };
function defaut() {
  const oui = estDefaut();
  return el("button", { class: "defaut", "aria-pressed": oui, ...(oui ? { disabled: "" } : {}), onclick: () => { if (window.kumoSafari) dire({ faire: "defaut" }); else try { COQUE.setDefaultBrowser(false); } catch {} } }, mot(oui ? "defaut" : "defautMettre"));
}
function dessiner() {
  rang = 0;
  const id = Kumo.chat(), sombre = matchMedia("(prefers-color-scheme: dark)").matches, dixten = Kumo.dixten(fenetre);
  document.title = mot("reglages");
  document.documentElement.lang = Services.locale.appLocaleAsBCP47;
  document.querySelector("link[rel=icon]").href = `chrome://kumo/content/chats/${id}.svg`;
  const page = p => () => fenetre.openPreferences(p);
  document.querySelector("main").replaceChildren(
    el("header", {}, el("img", { src: `chrome://kumo/content/chats/${id}-${sombre ? "dark" : "light"}.png`, alt: "", "data-chat": id }), el("h1", {}, mot("reglages")), defaut(), langues()),
    bloc("ciel", "", false,
      el("div", { class: "vignettes", style: "--nb: 4" }, ...Object.entries(CIELS).map(([n, [a, b]]) => appui("theme", n, { class: "vignette ciel" }, el("i", { style: `background: linear-gradient(150deg, ${a}, ${b})` }), mot(n)))),
      choix("mode", ["auto", "clair", "sombre"])),
    bloc("chat", "", false,
      el("div", { class: "vignettes chats", style: "--nb: 4" },
        appui("chat", "auto", { class: "vignette chat", title: mot("chatAuto"), "aria-label": mot("chatAuto") }, el("i", { class: "auto", lang: "ja" }, "雲")),
        ...CHATS.map((c, i) => appui("chat", c, { class: "vignette chat", "aria-label": `${mot("chat")} ${i + 1}` }, el("i", { style: `background-image: url(chrome://kumo/content/chats/${c}-dock.png)` }))))),
    bloc("ecriture", "", false,
      reglage("minuscules", "minusculesPhrase", "kumo.minuscules"), reglage("plume", "plumePhrase", "kumo.plume"), reglage("rangement", "rangementPhrase", "kumo.rangement"), reglage("plusSuit", "plusSuitPhrase", "kumo.plusSuit")),
    bloc("lecture", "", false,
      ...(dixten ? [bascule("dixten", "dixtenPhrase", dixten.allume, () => Kumo.dixten(fenetre).changer())] : []),
      ...(window.kumoSafari ? bloqueurs() : [lien("ublock", "ublockPhrase", () => fenetre.kumo.ouvrirUblock())]),
      bascule("transparence", "transparencePhrase", P.getBoolPref("kumo.transparence", false), v => P.setBoolPref("kumo.transparence", v)),
      ...(window.kumoSafari ? [] : [bascule("legere", "legerePhrase", P.getBoolPref("kumo.leger", false), v => P.setBoolPref("kumo.leger", v))])),
    bloc("coffre", "", true, ...(ChromeUtils.importESModule("resource://kumo/moteur.sys.mjs").Moteur.present() ? [moteur()] : []), el("div", { class: "liens" }, ...(window.kumoSafari ? [...(K.autre ? [["emmenager", () => dire({ faire: "emmenager" })]] : []), ["historique", () => fenetre.kumo.ouvrirBiblio("historique")], ["favoris", () => fenetre.kumo.ouvrirBiblio("favoris")], ["motsApple", () => dire({ faire: "motsApple" })], ["telechargements", () => fenetre.kumo.ouvrirAttraper()]] : [...(P.getBoolPref("kumo.leger", false) ? [] : [["emmenager", () => fenetre.kumo.ouvrirPage("emmenager.html")]]), ["recherche", page("paneSearch")], ["vieprivee", page("panePrivacy")], ["motsdepasse", page("panePasswordsAutofill")], ["fichiers", page("paneDownloads")], 
      ["extensions", () => fenetre.BrowserAddonUI.openAddonsMgr("addons://list/extension")]]).map(([nom, action]) => el("button", { onclick: action }, mot(nom))))));
}
dessiner();

// Un choix change la couleur tout de suite, sans rejouer l'arrivée de la page.
const suivi = { observe(_s, _t, nom) { document.documentElement.classList.add("pose"); if (/theme|mode|chat|minuscules|app-locales/.test(nom ?? _t)) dessiner(); } };
P.addObserver("kumo.", suivi);
Services.obs.addObserver(suivi, "intl:app-locales-changed");
matchMedia("(prefers-color-scheme: dark)").addEventListener("change", dessiner);
addEventListener("unload", () => { P.removeObserver("kumo.", suivi); Services.obs.removeObserver(suivi, "intl:app-locales-changed"); }, { once: true });
// De retour dans Kumo après la question de macOS, ou après un tour dans les Réglages Système.
let vuDefaut = estDefaut();
const revoir = () => { if (estDefaut() == vuDefaut) return; vuDefaut = estDefaut(); document.documentElement.classList.add("pose"); dessiner(); };
addEventListener("kumo-defaut", revoir); addEventListener("focus", revoir); if (!window.kumoSafari) setInterval(() => document.hidden || revoir(), 1500);
