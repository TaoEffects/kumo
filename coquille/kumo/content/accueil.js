import { mot } from "resource://kumo/mots.sys.mjs";
import { PlacesUtils } from "resource://gre/modules/PlacesUtils.sys.mjs";
import { Kumo } from "resource://kumo/Kumo.sys.mjs";

const champ = document.querySelector("input");
const chrome = () => window.browsingContext.topChromeWindow;
const systeme = Services.scriptSecurityManager.getSystemPrincipal();

plume(champ);
champ.placeholder = mot("accueil");
document.documentElement.lang = Services.locale.appLocaleAsBCP47;

function chat() {
  const id = Kumo.chat(), image = document.querySelector(".chat");
  image.dataset.chat = id;
  image.src = `chrome://kumo/content/chats/${id}-${matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light"}.png`;
  document.querySelector("link[rel=icon]").href = `chrome://kumo/content/chats/${id}.svg`;
}
chat();
const suivi = { observe: chat };
Services.prefs.addObserver("kumo.", suivi);
addEventListener("unload", () => Services.prefs.removeObserver("kumo.", suivi), { once: true });
matchMedia("(prefers-color-scheme: dark)").addEventListener("change", chat);

// Raccourcis : [nom, adresse, logo]. Le logo est une image (data:), un tracé 24x24, ou rien :
// dans ce cas on prend celui de l'onglet, connu dès la première visite, et la première lettre en attendant.
for (const [nom, adresse, signe] of Kumo.raccourcis()) {
  const a = document.createElement("a"), b = document.createElement("b");
  a.href = adresse;
  b.className = "verre";
  if (/^M[\d. ]{3}/.test(signe)) {
    const s = document.createElementNS("http://www.w3.org/2000/svg", "svg"), p = document.createElementNS("http://www.w3.org/2000/svg", "path");
    s.setAttribute("viewBox", "0 0 24 24");
    p.setAttribute("d", signe);
    s.append(p);
    b.append(s);
  } else {
    const plein = /^data:image\//.test(signe), logo = new Image();
    b.classList.toggle("plein", plein);
    logo.alt = "";
    logo.src = plein ? signe : "page-icon:" + adresse + "#size=64";
    if (plein) b.append(logo);
    else {
      b.textContent = signe || nom[0];
      PlacesUtils.favicons.getFaviconForPage(Services.io.newURI(adresse), 64).then(f => { if (f) b.replaceChildren(logo); }, () => {});
    }
  }
  a.append(b, Services.prefs.getBoolPref("kumo.minuscules", true) ? nom.toLocaleLowerCase() : nom);
  document.querySelector("nav").append(a);
}
document.querySelector("nav").addEventListener("click", e => {
  const a = e.target.closest("a");
  if (!a) return;
  e.preventDefault();
  chrome().openTrustedLinkIn(a.href, e.metaKey ? "tabshifted" : "current");
});

// Une adresse ouvre le site, le reste part dans le moteur de recherche par défaut (Google).
document.querySelector("form").addEventListener("submit", e => {
  e.preventDefault();
  const texte = champ.value.trim();
  if (!texte) return;
  const { FIXUP_FLAG_ALLOW_KEYWORD_LOOKUP: M, FIXUP_FLAG_FIX_SCHEME_TYPOS: F } = Ci.nsIURIFixup;
  const { preferredURI, postData } = Services.uriFixup.getFixupURIInfo(texte, M | F);
  if (/^(javascript|data)$/.test(preferredURI.scheme)) return;
  chrome().openTrustedLinkIn(preferredURI.spec, "current", { postData, triggeringPrincipal: systeme });
});
champ.addEventListener("keydown", e => {
  if (e.key == "Escape" && !e.isComposing) { champ.value = ""; champ.dispatchEvent(new Event("input")); }
});
// Dès que l'onglet reçoit le clavier, on écrit ici. Sur iPad, seulement quand on touche la recherche : sinon le clavier s'ouvre tout seul.
if (Services.prefs.getBoolPref("kumo.leger", false)) champ.blur();
else {
  addEventListener("focus", () => { if (!document.activeElement || document.activeElement == document.body) champ.focus(); });
  champ.focus();
}
