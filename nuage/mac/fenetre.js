// La fenêtre de Firefox, en tout petit : onglets, champ et panneaux, tenus par l'app. Juste ce dont barre.js a besoin.
"use strict";
(() => {
  const g = globalThis, { uri, aller, mot } = pontFenetre, id = n => document.getElementById(n), P = "kumo://pages/";
  const el = (n, c, ...e) => { const x = document.createElement(n); if (c) x.className = c; x.append(...e); return x; };
  const bande = id("tabbrowser-tabs"), boite = id("tabbrowser-arrowscrollbox"), fixes = id("pinned-tabs-container"), champ = id("urlbar"), entree = champ.querySelector("input"), vue = champ.querySelector(".urlbarView"), resultats = champ.querySelector(".urlbarView-results");
  const par = new Map(); let E = { onglets: [] }, plein = false;
  boite.scrollbox = boite; bande.arrowScrollbox = boite;
  // Un onglet qui change de largeur après coup (titre plus long, onglet choisi) : la bulle se remet à sa taille.
  const tailles = new ResizeObserver(l => { let neuf = false; for (const { target: o } of l) { const v = Math.round(o.offsetWidth); if (o.large != null && o.large != v && !o.closing) neuf = true; o.large = v; } if (neuf) evt(bande, "TabAnimationEnd"); });
  boite.ensureElementIsVisible = (o, sec) => { const a = o.getBoundingClientRect(), b = boite.getBoundingClientRect(), d = a.left < b.left ? a.left - b.left : a.right > b.right ? a.right - b.right : 0; if (d) boite.scrollBy({ left: d, behavior: sec ? "instant" : "smooth" }); };
  boite.addEventListener("wheel", e => { if (!e.deltaX && e.deltaY) { boite.scrollLeft += e.deltaY; e.preventDefault(); } }, { passive: false });
  const evt = (o, n, detail) => o.dispatchEvent(new CustomEvent(n, { bubbles: true, detail }));

  // ---- Onglets
  function creer(d) {
    const x = el("button", "tab-close-button"); x.innerHTML = '<svg viewBox="0 0 12 12"><path d="M2.600 2.600l6.800 6.800M9.400 2.600l-6.800 6.800"/></svg>'; x.tabIndex = -1;
    const image = el("img", "tab-icon-image"), nom = el("span", "tab-label"); image.alt = ""; image.onerror = () => image.removeAttribute("src");
    const o = el("div", "tabbrowser-tab", el("div", "tab-stack", el("div", "tab-background"), el("div", "tab-content", el("div", "tab-icon-stack", el("div", "tab-throbber"), image), el("div", "tab-label-container", nom), x)));
    Object.assign(o, { id_: d.id, closing: false, lastAccessed: Date.now(), linkedBrowser: { currentURI: uri(d.url), focus: () => { document.activeElement?.blur?.(); dire({ focus: 1 }); }, browsingContext: { currentWindowGlobal: { getActor: () => ({ sendQuery: async () => ({ x: 0, y: 0, l: innerWidth }), sendAsyncMessage() {} }), drawSnapshot: () => pontPhoto() } } } });
    Object.defineProperties(o, { pinned: { get: () => o.hasAttribute("pinned") }, selected: { get: () => o.hasAttribute("selected") }, label: { get: () => nom.textContent }, image: { get: () => image.getAttribute("src") ?? "" } });
    x.addEventListener("mousedown", e => e.stopPropagation()); x.onclick = e => { e.stopPropagation(); gBrowser.removeTab(o); };
    o.addEventListener("mousedown", e => { if (e.button == 0 && !o.selected && !e.target.closest(".k-nombre")) gBrowser.selectedTab = o; });
    o.addEventListener("auxclick", e => { if (e.button == 1) gBrowser.removeTab(o); });
    o.addEventListener("contextmenu", e => { e.preventDefault(); dire({ contexte: o.id_ }); });
    par.set(d.id, o); maj(o, d); tailles.observe(o); return o;
  }
  function maj(o, d) {
    const change = [], nom = o.querySelector(".tab-label"), image = o.querySelector(".tab-icon-image"); o.d = d;
    if (nom.textContent != d.titre) { nom.textContent = d.titre; o.setAttribute("label", d.titre); change.push("label"); }
    if (o.linkedBrowser.currentURI.spec != d.url) { o.linkedBrowser.currentURI = uri(d.url); change.push("adresse"); }
    if ((image.getAttribute("src") ?? "") != (d.icone ?? "")) { d.icone ? image.setAttribute("src", d.icone) : image.removeAttribute("src"); change.push("image"); }
    let son = o.querySelector(".tab-audio-button"); if (d.son && !son) { son = el("button", "tab-audio-button"); son.addEventListener("mousedown", e => e.stopPropagation()); son.onclick = e => { e.stopPropagation(); dire({ muet: o.id_ }); }; o.querySelector(".tab-label-container").before(son); change.push("soundplaying"); } else if (!d.son && son) { son.remove(); change.push("soundplaying"); }
    if (son && son.dataset.son != d.son) { son.dataset.son = d.son; son.title = mot(d.son == 2 ? "remettreSon" : "couperSon"); son.innerHTML = `<svg viewBox="0 0 24 24"><path d="M5 9.500h3.500L13 6v12l-4.500-3.500H5z${d.son == 2 ? "M16 9.500l5 5M21 9.500l-5 5" : "M16 9.500a3.500 3.500 0 0 1 0 5M18.500 7a7 7 0 0 1 0 10"}"/></svg>`; }
    if (o.hasAttribute("busy") != !!d.occupe) { o.toggleAttribute("busy", !!d.occupe); change.push("busy"); }
    return change;
  }
  const enfants = () => [...fixes.children, ...boite.children].filter(o => o.classList.contains("tabbrowser-tab"));
  function choisir(o) { const v = gBrowser.selectedTab; if (v == o) return; v?.removeAttribute("selected"); o.setAttribute("selected", "true"); o.lastAccessed = Date.now(); evt(o, "TabSelect"); }
  const ecouteurs = [];
  function partir(o) { // comme Firefox : l'onglet s'annonce, perd « fadein », puis s'en va
    if (o.closing) return; o.closing = true; par.delete(o.id_); evt(o, "TabClose"); requestAnimationFrame(() => { o.removeAttribute("fadein"); setTimeout(() => { o.remove(); evt(bande, "TabAnimationEnd"); }, 190); });
  }
  g.pontEtat = n => {
    g.pontFenetres = n.fenetres;
    const premier = !E.pret; E = { ...n, pret: true }; const neufs = [], ids = new Set(n.onglets.map(d => d.id));
    for (const [i, o] of [...par]) if (!ids.has(i)) partir(o);
    const avant = new Map([[fixes, null], [boite, null]]); // dans chaque rangée, le dernier onglet vivant déjà placé
    for (const d of n.onglets) {
      let o = par.get(d.id); const c = o ? maj(o, d) : null; if (!o) { o = creer(d); neufs.push(o); } if (o.pinned != !!d.epingle) { o.toggleAttribute("pinned", !!d.epingle); o.change = d.epingle ? "TabPinned" : "TabUnpinned"; }
      const ou = d.epingle ? fixes : boite, v = avant.get(ou); let suivant = v ? v.nextElementSibling : ou.firstElementChild; while (suivant?.closing) suivant = suivant.nextElementSibling;
      if (suivant != o) { v ? v.after(o) : ou.prepend(o); if (c) evt(o, "TabMove"); } avant.set(ou, o); if (o.change) { evt(o, o.change); o.change = null; } if (c?.length) evt(o, "TabAttrModified", { changed: c });
    }
    const a = par.get(n.actuel); for (const o of neufs) { if (premier) o.setAttribute("fadein", "true"); evt(o, "TabOpen"); } if (a) choisir(a);
    if (!premier) requestAnimationFrame(() => { for (const o of neufs) o.setAttribute("fadein", "true"); });
    if (plein != !!n.plein) { plein = !!n.plein; document.documentElement.toggleAttribute("inFullscreen", plein); g.kumo?.ranger(true); }
    boite.toggleAttribute("overflowing", boite.scrollWidth > boite.clientWidth + 1);
    for (const e of ecouteurs) { e.onLocationChange(); } if (champ.getAttribute("k-ouvert") == null) gURLBar.handleRevert();
  };
  g.gBrowser = {
    tabContainer: bande, tabpanels: id("tabbrowser-tabpanels"), get pinnedTabCount() { return fixes.querySelectorAll(":scope > :not([k-part])").length; }, multiSelectedTabsCount: 0, get tabs() { return enfants(); }, get visibleTabs() { return this.tabs; }, get browsers() { return []; },
    get selectedTab() { return enfants().find(o => o.hasAttribute("selected")) ?? null; }, set selectedTab(o) { if (o.selected) return; choisir(o); dire({ choisir: o.id_ }); },
    get selectedBrowser() { return this.selectedTab.linkedBrowser; }, get currentURI() { return this.selectedBrowser.currentURI; }, get contentTitle() { return this.selectedTab.label; }, get canGoBack() { return !!E.recule; }, get canGoForward() { return !!E.avance; },
    removeTab(o) { dire({ fermer: o.id_ }); if (this.tabs.filter(t => !t.closing).length > 1) { if (o.selected) { const l = this.tabs.filter(t => !t.closing), i = l.indexOf(o); choisir(l[i + 1] ?? l[i - 1]); } partir(o); } },
    moveTabTo(o, { tabIndex }) { const ou = o.pinned ? fixes : boite, l = this.tabs.filter(t => t != o), s = l[tabIndex]; s && s.parentNode == ou ? s.before(o) : tabIndex <= 0 || (!o.pinned && tabIndex <= fixes.children.length) ? ou.prepend(o) : ou.append(o); evt(o, "TabMove"); dire({ ordre: this.tabs.filter(t => !t.closing).map(t => t.id_) }); },
    addProgressListener(e) { ecouteurs.push(e); }, adoptTab() {}, replaceTabWithWindow(o, { screenX, screenY }) { g.kumo.ranger(); dire({ detacher: o.id_, x: screenX + 200, y: screenY + 30 }); },
  };
  boite.getBoundingClientRect; g.gBrowserInit = { delayedStartupFinished: true }; g.PopupNotifications = {}; g.PlacesCommandHook = { showPlacesOrganizer() {} }; g.LoginHelper = {}; g.openPreferences = () => {};
  g.BrowserCommands = Object.fromEntries(Object.entries({ back: "reculer", forward: "avancer", stop: "arreter", reload: "recharger", reloadSkipCache: "rechargerTout", openTab: "nouveau", tryToCloseWindow: "fermerFenetre" }).map(([n, f]) => [n, () => dire({ faire: f })]));
  g.minimize = () => dire({ faire: "reduire" }); Object.defineProperty(g, "fullScreen", { get: () => plein, set: v => { if (v != plein) dire({ faire: "pleinEcran" }); } }); let zoom = 1; g.ZoomManager = { get zoom() { return E.zoom ?? 1; } }; const z = v => { E.zoom = v; dire({ zoom: v }); }, pas = [.3, .5, .67, .8, .9, 1, 1.1, 1.2, 1.33, 1.5, 1.7, 2, 2.4, 3, 4, 5];
  g.FullZoom = { reset: () => z(1), reduce: () => z(pas.findLast(v => v < (E.zoom ?? 1) - .001) ?? .3), enlarge: () => z(pas.find(v => v > (E.zoom ?? 1) + .001) ?? 5) }; g.toolbar ??= { visible: true };
  g.openTrustedLinkIn = (u, ou) => aller(u, ou); g.switchToTabHavingURI = u => aller(u.spec, "page");

  // ---- Champ de recherche : adresse jolie, complétée, et la liste du carnet
  const joli = () => { const u = gBrowser.selectedTab ? gBrowser.currentURI : uri(""); if (!/^(https?|file)$/.test(u.scheme)) return ""; let s = u.spec; try { s = decodeURI(s); } catch {} return s; }; // en entier, comme côté Firefox quand on ouvre le champ
  let tour = 0, rangs = [], ici = 0, efface = false;
  const ouverte = () => !vue.hidden;
  const fermerVue = () => { tour++; if (vue.hidden) return; vue.hidden = true; champ.removeAttribute("open"); resultats.replaceChildren(); rangs = []; };
  const gras = (t, q) => { const f = [], m = q.trim().split(/\s+/).filter(Boolean).map(x => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")); if (!m.length) return [t]; for (const b of t.split(new RegExp(`(${m.join("|")})`, "ig"))) if (b) f.push(new RegExp(`^(${m.join("|")})$`, "i").test(b) ? el("strong", "", b) : b); return f; };
  function choix(i) { ici = (i + rangs.length) % rangs.length; rangs.forEach((r, n) => { r.toggleAttribute("selected", n == ici); r.firstChild.toggleAttribute("selected", n == ici); }); }
  const LOUPE = "data:image/svg+xml," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.700" stroke-linecap="round"><path d="M11 5a6 6 0 1 0 0 12 6 6 0 0 0 0-12M15.500 15.500 19 19"/></svg>');
  function rang(r, q) {
    const icone = r.type == "search" ? el("i", "urlbarView-favicon") : el("img", "urlbarView-favicon"); if (r.type == "search") icone.style.cssText = `display:block;background:var(--k-accent);mask:url("${LOUPE}") center/contain no-repeat;-webkit-mask:url("${LOUPE}") center/contain no-repeat`; else icone.src = "page-icon:" + r.url;
    const titre = el("span", "urlbarView-title", ...gras(r.titre, q)), dedans = el("span", "urlbarView-row-inner", el("span", "urlbarView-no-wrap", icone, titre));
    if (r.type == "switchtab") dedans.append(el("span", "urlbarView-action", mot("dejaOuvert"))); else if (r.sous) dedans.append(el("span", "urlbarView-url", ...gras(r.sous, q)));
    const l = el("div", "urlbarView-row", dedans); l.setAttribute("type", r.type); l.r = r; l.addEventListener("mousedown", e => e.preventDefault()); l.onclick = e => aller_(r, e.metaKey); return l;
  }
  function aller_(r, neuf) { const c = r.onglet; fermerVue(); entree.blur(); if (c != null && !neuf) { const o = par.get(c); if (o) gBrowser.selectedTab = o; } else dire({ aller: r.url ?? r.texte, ou: neuf ? "neuf" : "current" }); dire({ focus: 1 }); }
  async function proposer() {
    const q = entree.value, n = ++tour; if (!q.trim()) return fermerVue(); const r = await webkit.messageHandlers.questions.postMessage({ q, actuel: gBrowser.selectedTab.id_ }); if (n != tour) return;
    // L'adresse connue se complète toute seule, la suite sélectionnée : continuer à écrire la remplace.
    if (r.complete && !efface && entree.selectionStart == q.length && r.complete.toLowerCase().startsWith(q.toLowerCase()) && r.complete.length > q.length) { entree.value = q + r.complete.slice(q.length); entree.setSelectionRange(q.length, entree.value.length); r.liste[0] = { type: "autofill", titre: entree.value, url: "https://" + entree.value }; }
    rangs = r.liste.slice(0, 8).map(x => rang(x, q)); resultats.replaceChildren(...rangs); choix(0); if (vue.hidden) { vue.hidden = false; champ.setAttribute("open", ""); }
  }
  entree.addEventListener("input", e => { efface = /^delete/.test(e.inputType ?? ""); if (!e.isComposing) proposer(); }); entree.addEventListener("compositionend", () => proposer());
  entree.addEventListener("keydown", e => {
    if (e.isComposing || e.keyCode == 229) return;
    if (/^Arrow(Up|Down)$/.test(e.key) && rangs.length) { e.preventDefault(); choix(ici + (e.key == "ArrowDown" ? 1 : -1)); const r = rangs[ici].r; if (ici && r.url) entree.value = r.url.replace(/^https:\/\//, ""); }
    else if (e.key == "Enter") { e.preventDefault(); const r = ouverte() && rangs[ici]?.r; aller_(r && (ici || r.url) ? r : { texte: entree.value }, e.metaKey); }
    else if (e.key == "Escape" && ouverte()) { e.preventDefault(); fermerVue(); }
  });
  entree.addEventListener("focus", () => champ.setAttribute("focused", "")); entree.addEventListener("blur", () => { champ.removeAttribute("focused"); fermerVue(); });
  g.gURLBar = { inputField: entree, view: { get isOpen() { return ouverte(); }, close: fermerVue }, get value() { return entree.value; }, set value(v) { entree.value = v; }, focus() { dire({ focus: 2 }); entree.focus(); champ.setAttribute("focused", ""); }, select() { entree.select(); }, handleRevert() { entree.value = joli(); } };
  g.pontFlou = () => { if (document.activeElement == entree) entree.blur(); }; // la page a repris le clavier

  // ---- Panneaux : mêmes gestes que ceux de Firefox
  let panneau = null;
  const cree = document.createElement.bind(document);
  document.createXULElement = n => {
    const p = cree("div"); p.setAttribute("popover", "manual"); p.tabIndex = -1; p.state = "closed"; let fin = 0;
    p.openPopup = (ancre, ou, dx, dy) => {
      clearTimeout(fin); if (panneau && panneau != p) panneau.hidePopup(); panneau = p; p.removeAttribute("animate"); p.state = "open"; etaler(); if (!p.matches(":popover-open")) p.showPopover(); const a = ancre.getBoundingClientRect(), l = p.offsetWidth;
      p.style.left = Math.max(0, Math.min(/^bottomright/.test(ou) ? a.right - l + dx : a.left + dx, innerWidth - l)) + "px"; p.style.top = a.bottom + dy + "px"; p.dispatchEvent(new Event("popupshowing")); dire({ focus: 2 }); p.focus({ preventScroll: true }); p.dispatchEvent(new Event("popupshown"));
    };
    p.hidePopup = () => { if (p.state != "open") return; p.state = "closed"; if (panneau == p) panneau = null; p.setAttribute("animate", "cancel"); p.dispatchEvent(new Event("popuphidden")); fin = setTimeout(() => { p.hidePopover(); etaler(); }, 140); if (champ.getAttribute("k-ouvert") == null) dire({ focus: 1 }); };
    return p;
  };
  let avale = false; // le clic qui ferme un menu ne fait que ça, même sur le bouton qui l'a ouvert
  addEventListener("mousedown", e => { avale = false; if (panneau && !panneau.contains(e.target)) { avale = true; e.preventDefault(); e.stopImmediatePropagation(); panneau.hidePopup(); } }, true);
  for (const n of ["mouseup", "click"]) addEventListener(n, e => { if (avale) { e.preventDefault(); e.stopImmediatePropagation(); if (n == "click") avale = false; } }, true);
  addEventListener("keydown", e => { if (panneau && e.key == "Escape") { e.preventDefault(); e.stopImmediatePropagation(); panneau.hidePopup(); } }, true);

  // ---- Chercher dans la page : la barre de Firefox, en bas, habillée par kumo.css
  const texte = el("input", "findbar-textbox"), avis = el("span", "findbar-find-status"), fleche = (n, d, f) => { const b = el("button", "k-trouve"); b.title = mot(n); b.innerHTML = `<svg viewBox="0 0 24 24"><path d="${d}"/></svg>`; b.onclick = f; return b; };
  const trouve = document.createElement("findbar"); trouve.hidden = true; texte.type = "text"; texte.spellcheck = false;
  async function trouver(arriere = false) { const q = texte.value; if (!q) { avis.textContent = ""; return; } const oui = await webkit.messageHandlers.questions.postMessage({ trouver: q, arriere }); if (q == texte.value) { avis.textContent = oui ? "" : mot("introuvable"); texte.toggleAttribute("rate", !oui); } }
  const finTrouver = () => { if (trouve.hidden) return; trouve.hidden = true; dire({ bas: 0 }); etaler(); dire({ focus: 1 }); };
  trouve.append(texte, fleche("precedent", "M6.500 14 12 8.500 17.500 14", () => trouver(true)), fleche("suivant", "M6.500 10 12 15.500 17.500 10", () => trouver()), avis, fleche("fermer", "M8 8l8 8M16 8l-8 8", finTrouver)); document.body.append(trouve);
  texte.oninput = () => trouver(); texte.onkeydown = e => { if (e.isComposing) return; if (e.key == "Enter") { e.preventDefault(); trouver(e.shiftKey); } if (e.key == "Escape") { e.preventDefault(); finTrouver(); } };
  g.pontTrouver = () => { texte.placeholder = mot("trouver"); trouve.hidden = false; dire({ bas: 62 }); etaler(); dire({ focus: 2 }); texte.focus(); texte.select(); };
  g.pontSuivant = arriere => trouve.hidden && !texte.value ? g.pontTrouver() : trouver(arriere);
  g.pontBouge = () => g.kumo?.lueur();
  g.pontVideo = i => { const o = par.get(i); if (o) g.kumo?.video(o.linkedBrowser); };
  // Après un clic dans la barre, le clavier revient à la page.
  addEventListener("mouseup", () => setTimeout(() => { if (!panneau && champ.getAttribute("k-ouvert") == null && trouve.hidden) dire({ focus: 1 }); }, 0));

  // ---- Ce que l'app doit savoir : jusqu'où la barre déborde sur la page, et où prendre la fenêtre pour la déplacer
  let dit = "";
  function etaler() { const r = champ.getAttribute("k-ouvert") != null && champ.getBoundingClientRect(), b = !trouve.hidden && trouve.getBoundingClientRect(), m = { etendue: panneau || document.querySelector("#mainPopupSet > :popover-open") ? "tout" : r || b ? "champ" : "barre", zones: [r, b].filter(Boolean).map(r => [r.x, r.y, r.width, r.height].map(Math.round)) }, t = JSON.stringify(m); if (t != dit) { dit = t; dire(m); } }
  new MutationObserver(etaler).observe(champ, { attributes: true, attributeFilter: ["k-ouvert", "open", "style"] }); new ResizeObserver(etaler).observe(champ);
  id("navigator-toolbox").addEventListener("mousedown", e => { if (e.button || e.target.closest(".k-bouton, .tabbrowser-tab, #urlbar, .k-menu") || champ.getAttribute("k-ouvert") != null) return; dire(e.detail == 2 ? { faire: "zoomer" } : { faire: "glisser" }); });
  addEventListener("contextmenu", e => { if (e.target != entree) e.preventDefault(); });
  new ResizeObserver(() => boite.toggleAttribute("overflowing", boite.scrollWidth > boite.clientWidth + 1)).observe(boite);
  // La couleur du cadre, calculée ici une fois pour toutes : l'app la peint derrière la page.
  function cadre() {
    const s = getComputedStyle(document.documentElement), c = Object.assign(document.createElement("canvas"), { width: 3, height: 1 }).getContext("2d", { willReadFrequently: true }), f = s.getPropertyValue("--k-fond"), t = n => `rgb(${s.getPropertyValue(n)})`; const d = document.createElement("i"); document.body.append(d);
    const l = [["--k-teinte", 26], ["--k-teinte2", 20], ["--k-teinte3", 22]].map(([n, p], i) => { d.style.color = `color-mix(in oklab, ${t(n)} ${p}%, ${f})`; c.fillStyle = getComputedStyle(d).color; c.fillRect(i, 0, 1, 1); return [...c.getImageData(i, 0, 1, 1).data].slice(0, 3); });
    d.style.color = "var(--k-trait)"; c.clearRect(0, 0, 1, 1); c.fillStyle = getComputedStyle(d).color; c.fillRect(0, 0, 1, 1); const trait = [...c.getImageData(0, 0, 1, 1).data]; d.remove(); dire({ cadre: l, trait });
  }
  addEventListener("load", () => { cadre(); document.fonts.load('480 17px "Newsreader Kumo"').then(() => dire({ pret: 1 }), () => dire({ pret: 1 })); }); matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => setTimeout(cadre, 30)); g.pontCadre = cadre;
  Services.prefs.addObserver("kumo.theme", () => setTimeout(cadre, 120)); Services.prefs.addObserver("kumo.chat", () => dire({ etat: 1 }));
  K.traduit ? (id("translations-button").onclick = () => dire({ faire: "traduire" })) : id("translations-button").remove();
  pontEtat(K.etat);
})();
