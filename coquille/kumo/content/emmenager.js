import { mot, el, chat } from "chrome://kumo/content/commun.js";
const { Emmenager } = ChromeUtils.importESModule("resource://kumo/emmenager.sys.mjs");
document.title = mot("emmenager");
const main = document.querySelector("main"), sources = await Emmenager.sources(), choix = { connexions: true, historique: true, favoris: true, motsdepasse: true };
let source = sources[0];
const etat = el("div");
const ligne = n => { const b = el("button", { class: "rang", role: "switch", "aria-checked": "true", onclick: () => { choix[n] = !choix[n]; b.setAttribute("aria-checked", choix[n]); } }, el("span", {}, el("b", { style: "font-weight: 450" }, mot("em_" + n)), el("small", {}, mot("em_" + n + "P"))), el("i", { class: "bascule" })); return b; };
main.append(el("header", {}, chat(), el("h1", {}, mot("emmenager"))));
if (!source) main.append(el("div", { class: "carte verre rien" }, mot("em_rien")));
else {
  const onglets = el("div", { class: "choix" }, ...sources.map(s => el("button", { "aria-pressed": s == source, onclick: e => { source = s; for (const b of onglets.children) b.setAttribute("aria-pressed", b == e.currentTarget); } }, `${s.nom} · ${s.profil}${sources.filter(x => x.nom == s.nom && x.profil == s.profil).length > 1 ? ` · ${new Date(s.date).toLocaleDateString(Services.locale.appLocaleAsBCP47, { day: "numeric", month: "short" })}` : ""}`)));
  const go = el("button", { class: "action plein", onclick: partir }, mot("em_go"));
  main.append(...(sources.length > 1 ? [el("div", { style: "display: flex; margin-bottom: 1rem" }, onglets)] : []), el("div", { class: "carte verre" }, ...Object.keys(choix).map(ligne)),
    el("div", { class: "carte verre guide" }, el("p", { style: "margin: 0 0 .9rem" }, mot("em_note")), el("div", {}, go)), etat);
  async function partir() {
    if (!Object.values(choix).some(Boolean)) return;
    go.disabled = true;
    const dits = [], dire = t => etat.replaceChildren(el("div", { class: "carte verre guide" }, ...[...dits, ...(t ? [t] : [])].map(x => el("div", { style: "display: block" }, x))));
    dire(mot("em_cours"));
    if (choix.connexions) try {
      const r = await Emmenager.connexions(source);
      dits.push(`${r.repris} ${mot("em_ok")} · ${r.sites} ${mot("em_sites")}${r.rates ? ` · ${r.rates} ${mot("importIgnores")}` : ""}`);
    } catch (e) { dits.push(mot("em_refus")); Cu.reportError("kumo emménager : " + (e.result ?? e.name)); }
    dire(mot("em_cours"));
    if (choix.historique || choix.favoris || choix.motsdepasse) try { await Emmenager.reste(source, choix); dits.push(mot("em_reste")); } catch (e) { dits.push(mot("em_resteRate")); Cu.reportError("kumo emménager : " + (e.result ?? e.name)); }
    dire("");
    go.disabled = false;
  }
}
