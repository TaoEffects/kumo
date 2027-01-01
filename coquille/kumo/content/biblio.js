// Une page pour trois listes : mots de passe, historique, favoris. Tout reste sur l'appareil.
import { mot, langue, el, icone, petit, chat, ouvrir, fenetre } from "chrome://kumo/content/commun.js";
import { PlacesUtils } from "resource://gre/modules/PlacesUtils.sys.mjs";

const VUES = [...(window.kumoSafari ? [] : ["motsdepasse"]), "historique", "favoris"], main = document.querySelector("main");
const liste = el("div", { class: "liste" }), champ = el("input", { type: "text", spellcheck: "false" }), actions = el("span", { style: "display: contents" }), tete = el("div");
const onglets = el("div", { class: "choix", role: "group" }, ...VUES.map(v => el("button", { "data-vue": v, onclick: () => { location.hash = v; } }, mot(v))));
const titre = el("h1");
main.append(el("header", {}, chat(), titre, onglets), el("div", { class: "outils" }, el("label", { class: "cherche verre" }, icone("cherche"), champ), actions), tete, liste);
document.documentElement.lang = Services.locale.appLocaleAsBCP47;
champ.placeholder = mot("accueil");

const vue = () => VUES.includes(location.hash.slice(1)) ? location.hash.slice(1) : "historique";
const action = (nom, f, classe = "") => el("button", { class: "action verre " + classe, onclick: f }, mot(nom));
const domaine = u => { try { return new URL(u).hostname.replace(/^www\./, "") || u; } catch { return u; } };
function dire(texte) {
  document.querySelector(".mot")?.remove();
  const m = el("div", { class: "mot verre", role: "status" }, texte);
  document.body.append(m);
  setTimeout(() => m.remove(), 2600);
}
const rang = (adresse, nom, sous, clic, ...suite) => el("div", { class: "rang", role: "button", tabindex: 0, onclick: clic, onkeydown: e => { if (e.key == "Enter" && e.target == e.currentTarget) clic(e); } },
  el("img", { src: "page-icon:" + adresse, alt: "", loading: "lazy" }), el("span", {}, el("b", { style: "font-weight: 450" }, nom), el("small", {}, sous)), ...suite);
const carte = (...r) => el("div", { class: "carte verre" }, ...r);
const rien = texte => el("div", { class: "carte verre rien" }, mot(texte));

// ---- Historique et favoris
async function lireBase(sql, params) {
  const base = await PlacesUtils.promiseDBConnection();
  return base.executeCached(sql, params);
}
const FILTRE = "(:q = '' OR h.title LIKE :m ESCAPE '/' OR h.url LIKE :m ESCAPE '/')";
const params = q => ({ q, m: "%" + q.replace(/[%_/]/g, "/$&") + "%" });
async function historique(q) {
  const r = await lireBase(`SELECT h.url, h.title, h.last_visit_date d FROM moz_places h WHERE h.hidden = 0 AND h.last_visit_date NOT NULL AND ${FILTRE} ORDER BY d DESC LIMIT 400`, params(q));
  const heure = new Intl.DateTimeFormat(Services.locale.appLocaleAsBCP47, { timeStyle: "short" }), jour = new Intl.DateTimeFormat(Services.locale.appLocaleAsBCP47, { weekday: "long", day: "numeric", month: "long" });
  const proche = new Intl.RelativeTimeFormat(Services.locale.appLocaleAsBCP47, { numeric: "auto" }), ici = new Date().setHours(0, 0, 0, 0);
  const blocs = []; let quand = null, c;
  for (const x of r) {
    const url = x.getResultByName("url"), d = new Date(x.getResultByName("d") / 1000), n = Math.round((new Date(d).setHours(0, 0, 0, 0) - ici) / 864e5);
    const nom = n > -2 ? proche.format(n, "day") : jour.format(d);
    if (nom != quand) { quand = nom; c = carte(); blocs.push(el("h2", {}, nom), c); }
    const l = rang(url, x.getResultByName("title") || domaine(url), domaine(url), e => ouvrir(url, e), el("time", {}, heure.format(d)), petit("croix", "enlever", async () => { await PlacesUtils.history.remove(url); l.remove(); }));
    c.append(l);
  }
  return blocs.length ? blocs : [rien("videHistorique")];
}
async function favoris(q) {
  const r = await lireBase(`SELECT b.guid, COALESCE(NULLIF(b.title, ''), h.title) title, h.url FROM moz_bookmarks b JOIN moz_places h ON h.id = b.fk JOIN moz_bookmarks p ON p.id = b.parent JOIN moz_bookmarks g ON g.id = p.parent
    WHERE b.type = 1 AND g.guid <> 'tags________' AND substr(h.url, 1, 6) <> 'place:' AND (${FILTRE} OR b.title LIKE :m ESCAPE '/') ORDER BY b.dateAdded DESC LIMIT 1000`, params(q));
  if (!r.length) return [rien("videFavoris")];
  return [carte(...r.map(x => {
    const url = x.getResultByName("url"), guid = x.getResultByName("guid");
    const l = rang(url, x.getResultByName("title") || domaine(url), domaine(url), e => ouvrir(url, e), petit("croix", "enlever", async () => { await PlacesUtils.bookmarks.remove(guid); l.remove(); }));
    return l;
  }))];
}

// ---- Mots de passe : chiffrés par Firefox dans le profil ; on redemande la session du Mac avant d'en montrer un.
const L = Services.logins;
let ouvertJusqua = 0;
async function deverrouiller() {
  if (Date.now() < ouvertJusqua) return true;
  const r = await Cc["@mozilla.org/security/osreauthenticator;1"].getService(Ci.nsIOSReauthenticator).asyncReauthenticateUser(mot("verrou"), mot("verrou"), fenetre).catch(() => [false]);
  if (r[0]) ouvertJusqua = Date.now() + 3e5;
  return !!r[0];
}
function copier(texte, secret) {
  const t = Cc["@mozilla.org/widget/transferable;1"].createInstance(Ci.nsITransferable), s = Cc["@mozilla.org/supports-string;1"].createInstance(Ci.nsISupportsString);
  t.init(null);
  // Un mot de passe ne part ni dans l'historique du presse-papiers, ni vers les autres appareils, et s'efface après 30 secondes.
  t.isPrivateData = secret;
  t.addDataFlavor("text/plain");
  s.data = texte;
  t.setTransferData("text/plain", s);
  Services.clipboard.setData(t, null, Ci.nsIClipboard.kGlobalClipboard);
  dire(mot("copie"));
  if (secret) fenetre.setTimeout(async () => {
    const v = await fenetre.navigator.clipboard.readText().catch(() => "");
    if (v == texte) Services.clipboard.emptyClipboard(Ci.nsIClipboard.kGlobalClipboard);
  }, 30000);
}
function formulaire(ancien = null) {
  const c = (nom, type, valeur) => el("input", { type, placeholder: mot(nom), "aria-label": mot(nom), value: valeur ?? "", autocomplete: "off", spellcheck: "false" });
  const site = c("site", "text", ancien?.origin), nom = c("identifiant", "text", ancien?.username), secret = c("secret", "password", ancien?.password);
  if (ancien) site.disabled = true;
  const f = el("form", { class: "carte verre", onsubmit: async e => {
    e.preventDefault();
    let origine;
    try { origine = ancien?.origin ?? new URL(/^https?:/.test(site.value) ? site.value : "https://" + site.value.trim()).origin; } catch { return dire(mot("siteFaux")); }
    if (!secret.value) return secret.focus();
    const neuf = Cc["@mozilla.org/login-manager/loginInfo;1"].createInstance(Ci.nsILoginInfo);
    neuf.init(origine, ancien ? ancien.formActionOrigin : "", ancien?.httpRealm ?? null, nom.value, secret.value, ancien?.usernameField ?? "", ancien?.passwordField ?? "");
    try { ancien ? await (L.modifyLoginAsync ?? L.modifyLogin).call(L, ancien, neuf) : await L.addLoginAsync(neuf); } catch { return dire(mot("dejaLa")); }
    tete.replaceChildren();
    dessiner();
  } }, site, nom, secret, el("div", {}, el("button", { class: "action", type: "button", onclick: () => tete.replaceChildren() }, mot("annuler")), el("button", { class: "action plein", type: "submit" }, mot("garder"))));
  tete.replaceChildren(f);
  (ancien ? secret : site).focus();
}
// Apple ne laisse aucun autre navigateur lire son trousseau : on passe par le fichier que son app sait créer.
function guide() {
  tete.replaceChildren(el("div", { class: "carte verre guide" }, el("b", {}, mot("importTitre")), el("ol", {}, ...[1, 2, 3].map(n => el("li", {}, mot("import" + n)))), el("small", {}, mot("importNote")),
    el("div", {}, el("button", { class: "action", onclick: () => tete.replaceChildren() }, mot("annuler")), el("button", { class: "action plein", onclick: importer }, mot("choisirFichier")))));
}
async function importer() {
  const p = Cc["@mozilla.org/filepicker;1"].createInstance(Ci.nsIFilePicker);
  p.init(fenetre.browsingContext, mot("choisirFichier"), Ci.nsIFilePicker.modeOpen);
  p.appendFilter("CSV", "*.csv; *.tsv");
  if (await new Promise(r => p.open(r)) != Ci.nsIFilePicker.returnOK) return;
  await lireFichier(p.file.path);
}
export async function lireFichier(chemin) {
  const { LoginCSVImport } = ChromeUtils.importESModule("resource://gre/modules/LoginCSVImport.sys.mjs");
  let r;
  try { r = await LoginCSVImport.importFromCSV(chemin); } catch { return dire(mot("importRate")); }
  const nb = k => r.filter(x => x.result == k).length, n = nb("added") + nb("modified"), ratees = r.filter(x => /error/.test(x.result)).length;
  // Ce fichier contient tous les mots de passe en clair : on propose de l'effacer tout de suite.
  tete.replaceChildren(el("div", { class: "carte verre guide" }, el("b", {}, `${n} ${mot("importFini")}${ratees ? ` · ${ratees} ${mot("importIgnores")}` : ""}`), el("p", {}, mot("importEfface")),
    el("div", {}, el("button", { class: "action", onclick: () => tete.replaceChildren() }, mot("garderFichier")), el("button", { class: "action plein", onclick: async () => { await IOUtils.remove(chemin); tete.replaceChildren(); dire(mot("efface")); } }, mot("effacerFichier")))));
  dessiner();
}
async function motsdepasse(q) {
  const m = q.toLowerCase(), tous = (await L.getAllLogins()).filter(l => !l.origin.startsWith("chrome:") && (l.origin + " " + l.username).toLowerCase().includes(m)).sort((a, b) => domaine(a.origin).localeCompare(domaine(b.origin)));
  if (!tous.length) return [rien(q ? "videRecherche" : "videMots")];
  return [carte(...tous.map(l => {
    const sous = l.username || mot("sansNom");
    const r = rang(l.origin, domaine(l.origin), sous, () => { if (l.username) copier(l.username, false); },
      petit("oeil", "voir", async () => {
        const s = r.querySelector("small");
        if (s.dataset.vu) { s.textContent = sous; delete s.dataset.vu; } else if (await deverrouiller()) { s.textContent = l.password; s.dataset.vu = 1; }
      }),
      petit("copier", "copierMot", async () => { if (await deverrouiller()) copier(l.password, true); }),
      petit("crayon", "modifier", async () => { if (await deverrouiller()) formulaire(l); }),
      petit("croix", "enlever", async () => { if (Services.prompt.confirm(fenetre, mot("enlever"), `${mot("enleverSur")} ${domaine(l.origin)}`)) { await (L.removeLoginAsync ?? L.removeLogin).call(L, l); r.remove(); } }));
    return r;
  }))];
}

const REMPLIR = { motsdepasse, historique, favoris };
const ACTIONS = {
  motsdepasse: () => [action("ajouter", () => formulaire()), action("importer", guide)],
  historique: () => [action("effacerHistorique", () => { ChromeUtils.importESModule("resource:///modules/Sanitizer.sys.mjs").Sanitizer.showUI(fenetre); })],
  favoris: () => window.kumoSafari ? [] : [action("organiser", () => fenetre.kumo.organiser())],
};
let tour = 0;
async function dessiner() {
  const v = vue(), n = ++tour;
  document.title = titre.textContent = mot(v);
  for (const b of onglets.children) b.setAttribute("aria-pressed", b.dataset.vue == v);
  const contenu = await REMPLIR[v](champ.value.trim());
  if (n == tour) liste.replaceChildren(...contenu);
}
function changer() { tete.replaceChildren(); champ.value = ""; actions.replaceChildren(...ACTIONS[vue()]()); dessiner(); }
addEventListener("hashchange", changer);
let attente;
champ.addEventListener("input", () => { clearTimeout(attente); attente = setTimeout(dessiner, 120); });
// Après « effacer l'historique », la liste se remet à jour toute seule.
addEventListener("focus", () => { if (vue() == "historique") dessiner(); });
changer();
window.biblio = { lireFichier, formulaire, dessiner };
