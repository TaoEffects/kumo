// Petits outils partagés par les pages de Kumo.
import { mot, langue } from "resource://kumo/mots.sys.mjs";
import { Kumo } from "resource://kumo/Kumo.sys.mjs";
export { mot, langue, Kumo };
export const fenetre = window.browsingContext.topChromeWindow;
export function el(nom, attributs = {}, ...enfants) {
  const e = document.createElement(nom);
  for (const [k, v] of Object.entries(attributs)) k.startsWith("on") ? e.addEventListener(k.slice(2), v) : e.setAttribute(k, v);
  e.append(...enfants);
  return e;
}
const TRACES = { cherche: "M11 5a6 6 0 1 0 0 12 6 6 0 0 0 0-12M15.500 15.500 19 19", croix: "M8 8l8 8M16 8l-8 8", copier: "M9 9h9.500v10.500H9zM6 15V4.500h9.500", oeil: "M3.500 12c2-4 5-6 8.500-6s6.500 2 8.500 6c-2 4-5 6-8.500 6s-6.500-2-8.500-6zM12 9.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5", crayon: "M5 19l.8-3.800L15.500 5.500l3 3L8.800 18.200z" };
export function icone(nom) {
  const N = "http://www.w3.org/2000/svg", s = document.createElementNS(N, "svg"), p = document.createElementNS(N, "path");
  s.setAttribute("viewBox", "0 0 24 24"); p.setAttribute("d", TRACES[nom]); s.append(p);
  return s;
}
export const petit = (nom, texte, action) => el("button", { class: "petit", title: mot(texte), "aria-label": mot(texte), onclick: e => { e.stopPropagation(); action(e); } }, icone(nom));
export function chat() {
  const id = Kumo.chat(), sombre = matchMedia("(prefers-color-scheme: dark)").matches;
  document.querySelector("link[rel=icon]").href = `chrome://kumo/content/chats/${id}.svg`;
  return el("img", { src: `chrome://kumo/content/chats/${id}-${sombre ? "dark" : "light"}.png`, alt: "", "data-chat": id });
}
export const ouvrir = (adresse, e) => fenetre.openTrustedLinkIn(adresse, e?.metaKey ? "tabshifted" : "current");
