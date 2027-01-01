import { mot, el, chat, ouvrir } from "chrome://kumo/content/commun.js";
document.title = mot("apropos");
document.querySelector("main").className = "apropos";
const lien = (texte, adresse) => el("button", { onclick: e => ouvrir(adresse, e) }, mot(texte));
document.querySelector("main").append(chat(), el("h1", {}, "kumo", el("i", {}, ".")),
  el("p", {}, `${Services.prefs.getCharPref("kumo.version", "")}  ·  ${mot("moteur")} ${Services.appinfo.version}`),
  el("p", {}, mot("aproposPhrase")), el("p", {}, mot("zero")),
  el("div", { class: "choix" }, lien("nouveautes", "https://github.com/TaoEffects/kumo/releases"), lien("licences", "about:license")),
  el("small", {}, mot("mozilla")));
