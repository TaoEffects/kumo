// La barre de Kumo. Chargée dans chaque fenêtre par Kumo.sys.mjs.
"use strict";
{
  const HTML = "http://www.w3.org/1999/xhtml";
  const ACCUEIL = "chrome://kumo/content/accueil.html";
  const TRANSPARENCE = "kumo.transparence";
  const { Kumo } = ChromeUtils.importESModule("resource://kumo/Kumo.sys.mjs");
  const UBLOCK = "uBlock0@raymondhill.net";
  // Version légère (iPad) : même dessin, rien qui glisse. Tout ce qui s'anime demande d'abord à « lent ».
  const LEGER = "kumo.leger", leger = () => Services.prefs.getBoolPref(LEGER, false);
  const calme = matchMedia("(prefers-reduced-motion: reduce)"), lent = { get matches() { return calme.matches || leger(); } };
  const id = n => document.getElementById(n);

  const TRACES = {
    retour: "M14 6.500 8.500 12l5.500 5.500", avancer: "M10 6.500 15.500 12 10 17.500", plus: "M12 6v12M6 12h12",
    recharger: "M18.500 12a6.500 6.500 0 1 1-2.200-4.900M16.700 3.800v3.500h-3.500", stop: "M8 8l8 8M16 8l-8 8",
    partager: "M12 14.500V4.500M8.500 7.500 12 4l3.500 3.500M6 12.500v4.500a3 3 0 0 0 3 3h6a3 3 0 0 0 3-3v-4.500",
    attraper: "M12 4.500v9M8.500 10.500l3.500 3.500 3.500-3.500M5.500 14.500v2a3 3 0 0 0 3 3h7a3 3 0 0 0 3-3v-2", mp4: "M6.500 6.500h11a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2h-11a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2zM10.500 9.500v5l4-2.500z", mp3: "M9.500 17V6.500l8-1.500v10.500M9.500 17a2 2 0 1 1-4 0 2 2 0 0 1 4 0zM17.500 15.500a2 2 0 1 1-4 0 2 2 0 0 1 4 0z",
    motsdepasse: "M14.500 5a4.500 4.500 0 1 0-3.900 6.700L5 17.300V19.500h2.800v-2h2v-2h2l1.500-1.500M16 8h.01",
    dossier: "M4.500 8a2 2 0 0 1 2-2h3l2 2h6a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2h-11a2 2 0 0 1-2-2z",
    points: "M6.500 12h.01M12 12h.01M17.500 12h.01",
    lien: "M10.500 13.500a3.500 3.500 0 0 0 5 0l3-3a3.500 3.500 0 0 0-5-5l-.8.8M13.500 10.500a3.500 3.500 0 0 0-5 0l-3 3a3.500 3.500 0 0 0 5 5l.8-.8",
    historique: "M12 4.500a7.500 7.500 0 1 0 0 15 7.500 7.500 0 0 0 0-15M12 8.500V12l2.500 1.500", favoris: "M8.500 5h7A1.500 1.500 0 0 1 17 6.500V19l-5-3.500L7 19V6.500A1.500 1.500 0 0 1 8.500 5z",
    telechargements: "M12 5v10M8 11.500l4 4 4-4M6 19.500h12",
    ublock: "M12 4 6 6.200v5c0 4 2.500 7 6 8.300 3.500-1.300 6-4.300 6-8.300v-5z",
    transparence: "M12 4.500c3.500 4 5.300 6.700 5.300 9a5.300 5.300 0 0 1-10.600 0c0-2.300 1.800-5 5.300-9z", reglages: "M6 8.500h7M17 8.500h1M6 15.500h1M11 15.500h7M15 6.500v4M9 13.500v4",
    moins: "M6.500 12h11", davantage: "M12 6.500v11M6.500 12h11", auto: "M12 5a7 7 0 1 0 0 14 7 7 0 0 0 0-14v14", clair: "M12 8.500a3.500 3.500 0 1 0 0 7 3.500 3.500 0 0 0 0-7M12 4v.5M12 19.500v.5M4 12h.5M19.500 12h.5M6.300 6.300l.4.4M17.300 17.300l.4.4M6.300 17.700l.4-.4M17.300 6.700l.4-.4",
    sombre: "M18.500 14.200A7 7 0 0 1 9.800 5.500a7 7 0 1 0 8.700 8.700z",
  };
  const LETTRES = { traduire: "あ", dixten: "文" };
  const { mot } = ChromeUtils.importESModule("resource://kumo/mots.sys.mjs");

  function el(nom, attributs = {}, ...enfants) {
    const e = document.createElementNS(HTML, nom);
    for (const [k, v] of Object.entries(attributs)) k.startsWith("on") ? e.addEventListener(k.slice(2), v) : e.setAttribute(k, v);
    e.append(...enfants);
    return e;
  }
  function icone(nom, classe) {
    if (LETTRES[nom]) return el("b", { lang: "ja", "aria-hidden": "true" }, LETTRES[nom]);
    const s = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    s.setAttribute("viewBox", "0 0 24 24");
    if (classe) s.setAttribute("class", classe);
    const p = document.createElementNS("http://www.w3.org/2000/svg", "path");
    p.setAttribute("d", TRACES[nom]);
    if (nom == "points") p.setAttribute("stroke-width", "2.5");
    s.append(p);
    return s;
  }
  // L'action part dès l'appui. Le clic ne sert qu'au clavier et à VoiceOver.
  function bouton(nom, action) {
    let fait = false;
    return el("button", { id: "k-" + nom, class: "k-bouton", "data-mot": nom,
      onmousedown: e => { if (e.button == 0) { fait = true; action(e); } },
      onclick: e => { if (!fait) action(e); fait = false; } }, icone(nom));
  }

  // Un seul moteur pour tout ce qui glisse : des ressorts qui gardent leur vitesse quand la cible change.
  class Ressort {
    constructor(x) { this.x = this.but = x; this.v = 0; }
    vers(but) { this.but = but; }
    saute(x) { this.x = this.but = x; this.v = 0; }
    avance(dt) {
      if (this.pose) return true;
      const k = 340, c = 33.5; // réponse d'environ un tiers de seconde, à peine un soupçon de rebond
      for (let reste = dt; reste > 0; reste -= 0.004) {
        const h = Math.min(reste, 0.004);
        this.v += (k * (this.but - this.x) - c * this.v) * h;
        this.x += this.v * h;
      }
      if (Math.abs(this.x - this.but) < 0.04 && Math.abs(this.v) < 0.8) this.saute(this.but);
      return this.pose;
    }
    get pose() { return this.x == this.but && this.v == 0; }
  }

  const lentille = el("div", { id: "k-lentille" }, el("i"), el("div", { class: "k-verre" }));
  const piste = el("div", { id: "k-piste" }, lentille);
  const reflet = el("div", { id: "k-reflet", class: "k-reflet" }), eclat = el("div", { class: "k-reflet" });
  const verre = () => el("div", { class: "k-verre" });
  const barre = document.getElementById("TabsToolbar");
  const voile = el("div", { id: "k-voile" });
  const items = document.querySelector("#TabsToolbar .toolbar-items");

  const gauche = el("div", { class: "k-groupe" },
    bouton("retour", e => BrowserCommands.back(e)), bouton("avancer", e => BrowserCommands.forward(e)));
  const recharger = bouton("recharger", e => {
    if (recharger.hasAttribute("occupe")) return BrowserCommands.stop();
    if (!lent.matches) recharger.querySelector(".k-tour").animate([{ rotate: "0deg" }, { rotate: "360deg" }], { duration: 720, easing: "cubic-bezier(.3,.1,.1,1)" });
    e.shiftKey ? BrowserCommands.reloadSkipCache() : BrowserCommands.reload();
  });
  recharger.firstChild.setAttribute("class", "k-tour");
  recharger.append(icone("stop", "k-stop"));
  const partager = bouton("partager", () => ouvrirPartage());
  const points = bouton("points", () => ouvrirMenu());
  const attrape = bouton("attraper", () => ouvrirAttraper());
  attrape.dataset.mot = "telechargements";
  const droite = el("div", { class: "k-groupe" }, bouton("plus", () => BrowserCommands.openTab()), recharger, partager, attrape, points);
  // Au doigt, les trois pastilles de macOS sont trop petites : les nôtres font 44 px et montrent toujours leur signe.
  const feu = (nom, trace, action) => el("button", { class: "k-feu", id: "k-" + nom, "data-mot": nom, onclick: action }, (() => { const s = icone("plus"); s.firstChild.setAttribute("d", trace); return s; })());
  const feux = el("div", { id: "k-feux" },
    feu("fermer", "M8 8l8 8M16 8l-8 8", () => BrowserCommands.tryToCloseWindow()), feu("reduire", "M7 12h10", () => window.minimize()),
    feu("agrandir", "M8 13v3h3M16 11V8h-3", () => { window.fullScreen = !window.fullScreen; }));
  barre.prepend(feux);
  items.prepend(piste, gauche);
  barre.prepend(verre(), reflet);
  barre.append(el("div", { id: "k-lisere" }, eclat));
  items.append(droite);
  // Les boutons d'origine restent en place, invisibles : Firefox y attache ses panneaux. VoiceOver les ignore.
  for (const b of document.querySelectorAll("#nav-bar toolbarbutton, #page-action-buttons > *")) b.setAttribute("aria-hidden", "true");


  // ---- Mouvement
  // Firefox range les onglets d'un coup à leur place finale. On les redessine là où ils étaient (translate),
  // puis les ressorts les amènent à destination, avec la lentille, dans la même image.
  const places = new WeakMap(), lx = new Ressort(0), ll = new Ressort(0), sx = new Ressort(0);
  const actifs = new Set();
  const PLUS = "kumo.plusSuit", plusSuit = () => Services.prefs.getBoolPref(PLUS, false), plus = id("k-plus"), px = new Ressort(0);
  let prise = null; // l'onglet qu'on déplace
  let image = 0, avant = 0, bande = { g: 0, l: 0 }, pret = false;
  const glisse = () => gBrowser.tabContainer.hasAttribute("movingtab");
  function reveiller() { if (!image) { avant = 0; image = requestAnimationFrame(pas); } }
  // Rangement : les onglets d'un même site se suivent, par ordre alphabétique. Quand la barre est trop serrée,
  // les gros paquets se replient en un seul onglet avec leur nombre ; un clic dessus ouvre la liste.
  const RANGE = "kumo.rangement", ordre = new Intl.Collator(undefined, { numeric: true, sensitivity: "base" });
  let serre = false;
  function site(o) {
    const u = o.linkedBrowser?.currentURI;
    if (!u || !/^https?$/.test(u.scheme)) return "";
    try { return Services.eTLD.getBaseDomain(u); } catch { return u.host; }
  }
  function paquets() {
    const m = new Map();
    for (const o of gBrowser.visibleTabs) {
      const c = !o.pinned && !o.closing && site(o);
      if (c) m.has(c) ? m.get(c).push(o) : m.set(c, [o]);
    }
    return m;
  }
  function empiler() {
    const tous = gBrowser.visibleTabs.filter(o => !o.closing), replies = new Map();
    if (Services.prefs.getBoolPref(RANGE, true)) {
      const place = bande.l - 260, par = n => place / Math.max(1, n - 1);
      const min = leger() ? 118 : 100; // plus large au doigt
      serre = par(tous.length) < (serre ? min + 22 : min); // un peu de marge, pour ne pas hésiter entre les deux
      let n = tous.length;
      if (serre) for (const p of [...paquets().values()].filter(p => p.length > 2).sort((a, b) => b.length - a.length)) {
        if (par(n) >= min + 22) break;
        const chef = p.find(o => o.selected) ?? p.reduce((a, b) => (b.lastAccessed > a.lastAccessed ? b : a));
        for (const o of p) replies.set(o, o == chef ? p.length : 0);
        n -= p.length - 1;
      }
    } else serre = false;
    for (const o of tous) {
      const n = replies.get(o);
      o.toggleAttribute("k-cache", n === 0);
      let b = o.querySelector(".k-nombre");
      if (n > 0 && !b) {
        b = el("button", { class: "k-nombre", onmousedown: e => { e.stopPropagation(); if (e.button == 0) ouvrirPile(o); }, onclick: e => e.stopPropagation() });
        o.querySelector(".tab-label-container").after(b);
      }
      if (n > 0) b.textContent = n; else b?.remove();
      // Replié, le paquet porte le nom du site plutôt qu'un titre au hasard.
      const nom = o.querySelector(".tab-label-container");
      n > 0 ? nom.setAttribute("k-site", site(o).split(".")[0]) : nom.removeAttribute("k-site");
    }
  }
  function ouvrirPile(chef) {
    const c = site(chef);
    panneau("pile", chef, p => (paquets().get(c) ?? []).sort((a, b) => ordre.compare(a.label, b.label)).map(o => {
      const l = ligne(p, "", () => { gBrowser.selectedTab = o; }, o.label);
      l.prepend(el("img", { src: o.image || "chrome://global/skin/icons/defaultFavicon.svg", width: 18, height: 18, alt: "" }));
      l.toggleAttribute("ici", o.selected);
      l.append(el("i", { class: "k-croix", onclick: e => { e.stopPropagation(); gBrowser.removeTab(o); l.remove(); } }, icone("stop")));
      return l;
    }), true);
  }
  let tri = 0;
  function trierBientot() { clearTimeout(tri); tri = setTimeout(trier, 900); }
  const posees = new WeakSet(); // un onglet placé à la main reste où il a été mis
  function trier() {
    if (!Services.prefs.getBoolPref(RANGE, true)) return;
    if (prise || glisse() || etat == "ouvert" || barre.matches(":hover")) return trierBientot(); // jamais sous la souris
    const m = paquets(), libres = gBrowser.visibleTabs.filter(o => !o.pinned && !o.closing), voulus = [], vus = new Set();
    for (const o of libres) {
      const c = !posees.has(o) && site(o);
      if (!c) voulus.push(o);
      else if (!vus.has(c)) { vus.add(c); voulus.push(...m.get(c).filter(o => !posees.has(o)).sort((a, b) => ordre.compare(a.label, b.label))); }
    }
    const debut = gBrowser.pinnedTabCount;
    voulus.forEach((o, i) => { if (gBrowser.tabs[debut + i] != o) gBrowser.moveTabTo(o, { tabIndex: debut + i }); });
  }
  function ranger(sec = false) {
    if (plusSuit() != plus.hasAttribute("suit")) { // le + : à sa place, ou juste après le dernier onglet
      sec = plus.toggleAttribute("suit", plusSuit()) || true;
      document.documentElement.toggleAttribute("k-plus-suit", plusSuit());
      plusSuit() ? items.append(plus) : (droite.prepend(plus), plus.style.translate = "");
    }
    document.documentElement.toggleAttribute("k-petit", innerWidth < 720);
    const saut = sec || !pret || lent.matches, b = items.getBoundingClientRect(), t = gBrowser.tabContainer.getBoundingClientRect();
    bande = { g: t.left - b.left, l: t.width, ecran: t.left };
    piste.style.left = bande.g + "px";
    piste.style.width = bande.l + "px";
    gBrowser.tabContainer.style.setProperty("--k-bande", bande.l + "px");
    if (glisse()) return reveiller();
    empiler();
    // De l'air entre les onglets tant qu'il y a de la place.
    const montres = gBrowser.visibleTabs.filter(o => !o.closing && !o.hasAttribute("k-cache"));
    const pris = montres.reduce((n, o) => n + o.getBoundingClientRect().width, 0);
    gBrowser.tabContainer.style.setProperty("--k-ecart", Math.max(0, Math.min(12, Math.floor((bande.l - pris - 40) / Math.max(1, montres.length)))) + "px");
    for (const o of gBrowser.tabs) {
      if (o.closing || o.hidden || o.hasAttribute("k-cache") || !o.hasAttribute("fadein")) {
        if (o.hasAttribute("k-cache") && places.delete(o)) o.style.translate = o.style.clipPath = "";
        actifs.delete(o);
        continue;
      }
      const r = o.getBoundingClientRect();
      let p = places.get(o);
      if (!p) {
        places.set(o, p = { x: new Ressort(0), l: new Ressort(0), dx: 0, n: 0, d: 0 });
        p.x.saute(r.left - t.left);
        p.l.saute(saut ? r.width : r.width * 0.55);
        if (!saut) o.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 220, easing: "ease-out" });
      }
      const x = p.n = r.left - p.dx - t.left;
      saut ? p.l.saute(r.width) : p.l.vers(r.width);
      if (prise?.o == o) { if (o.selected) saut ? ll.saute(r.width) : ll.vers(r.width); actifs.add(o); continue; }
      saut ? p.x.saute(x + p.d) : p.x.vers(x + p.d);
      if (o.selected) {
        if (saut) { lx.saute(x); ll.saute(r.width); } else { lx.vers(x); ll.vers(r.width); }
      }
      actifs.add(o);
      const nom = o.querySelector(".tab-label");
      o.toggleAttribute("k-long", nom.scrollWidth > nom.clientWidth + 1);
    }
    pret = true;
    if (plusSuit()) {
      const bout = montres.reduce((n, o) => { const q = places.get(o); return q ? Math.max(n, q.n + q.l.but) : n; }, 0);
      const x = Math.min(bout + 4, bande.l);
      saut ? px.saute(x) : px.vers(x);
    }
    const ici = gBrowser.selectedTab, m = places.get(ici);
    if (m && !prise && !ici.pinned && (m.x.but < -1 || m.x.but + m.l.but > bande.l + 1)) requestAnimationFrame(() => gBrowser.tabContainer.arrowScrollbox.ensureElementIsVisible(ici, true));
    dessiner(0);
    reveiller();
  }
  // Défilement de la bande : tout se décale ensemble, sans animation.
  function defiler() {
    const t = gBrowser.tabContainer.getBoundingClientRect(), p = places.get(gBrowser.selectedTab);
    if (!p || glisse()) return;
    const d = gBrowser.selectedTab.getBoundingClientRect().left - p.dx - t.left - p.n;
    if (!d) return;
    for (const o of gBrowser.tabs) { const q = !o.pinned && places.get(o); if (q) { q.n += d; if (prise?.o != o) { q.x.x += d; q.x.but += d; } } }
    if (!prise) { lx.x += d; lx.but += d; }
    dessiner(0);
  }
  function dessiner(dt) {
    let fini = prise ? tenir(dt) : true;
    for (const o of actifs) {
      const p = places.get(o);
      if (!p || !o.isConnected || o.closing) { // sorti de la file en plein mouvement : on ne laisse rien traîner
        actifs.delete(o);
        o.style.translate = o.style.clipPath = "";
        if (p) { p.x.saute(p.x.but); p.l.saute(p.l.but); p.dx = 0; }
        continue;
      }
      fini = p.x.avance(dt) & p.l.avance(dt) & fini;
      p.dx = p.x.x - p.n;
      o.style.translate = p.dx ? p.dx + "px" : "";
      const manque = p.l.but - p.l.x;
      o.style.clipPath = manque > 0.5 ? `inset(0 ${manque}px 0 0 round 26px)` : "";
      if (p.x.pose && p.l.pose) actifs.delete(o);
    }
    if (glisse()) {
      const r = gBrowser.selectedTab.getBoundingClientRect();
      lx.saute(r.left - bande.ecran); ll.saute(r.width);
      fini = false;
    } else fini = lx.avance(dt) & ll.avance(dt) & fini;
    lentille.style.transform = `translateX(${lx.x}px)`;
    lentille.style.width = Math.max(ll.x, taille()) + "px";
    if (plus.hasAttribute("suit")) { fini = px.avance(dt) & fini; plus.style.translate = bande.g + px.x + "px"; }
    fini = sx.avance(dt) & fini;
    reflet.style.transform = eclat.style.transform = `translateX(${sx.x}px)`;
    return dessinerChamp(dt) & fini;
  }
  function pas(t) {
    const dt = avant ? Math.min((t - avant) / 1000, 0.014) /* après une image lente, on reprend sans bond */ : 1 / 120;
    avant = t;
    image = dessiner(dt * (window.kumo?.ralenti ?? 1)) ? 0 : requestAnimationFrame(pas);
  }

  // ---- Déplacer un onglet : il colle à la souris, les voisins s'écartent, puis il se pose avec son élan.
  // Rien ne change dans Firefox avant le lâcher : pas de recalcul de la barre pendant le geste.
  const elastique = d => 34 * (1 - 1 / (d / 70 + 1));
  function saisir(o, e) {
    ranger();
    const p = places.get(o);
    if (!p) return;
    const liste = gBrowser.visibleTabs.filter(t => !t.closing && !t.hasAttribute("k-cache") && t.pinned == o.pinned && places.has(t));
    prise = { o, p, liste, de: liste.indexOf(o), vers: liste.indexOf(o), ecart: e.clientX - bande.ecran - p.x.x, souris: e.clientX, v: 0, dehors: false };
    o.setAttribute("k-prise", "");
    lentille.setAttribute("k-prise", "");
    reveiller();
  }
  function tenir(dt) {
    const { o, p, liste, de } = prise, w = p.l.but, un = places.get(liste[0]), fin = places.get(liste.at(-1)), boite = gBrowser.tabContainer.arrowScrollbox.scrollbox;
    // Au bord d'une barre trop pleine, elle défile toute seule.
    const s = prise.souris - bande.ecran, pousse = o.pinned ? 0 : s < 30 && un.n < -1 ? -1 : s > bande.l - 30 && fin.n + fin.l.but > bande.l + 1 ? 1 : 0;
    if (pousse && dt) boite.scrollBy({ left: pousse * 620 * dt, behavior: "instant" });
    const min = Math.max(un.n, 0), max = Math.max(min, Math.min(fin.n + fin.l.but, bande.l) - w);
    let x = s - prise.ecart;
    x = x < min ? min - elastique(min - x) : x > max ? max + elastique(x - max) : x;
    if (dt) prise.v = prise.v * 0.65 + (x - p.x.x) / dt * 0.35;
    p.x.saute(x);
    actifs.add(o);
    if (o.selected) lx.saute(x);
    let vers = de;
    for (let i = 0; i < liste.length; i++) {
      const q = places.get(liste[i]), milieu = q.n + q.l.but / 2;
      if (i < de && x < milieu) { vers = i; break; }
      if (i > de && x + w > milieu) vers = i;
    }
    if (vers != prise.vers) {
      prise.vers = vers;
      const voisin = places.get(liste[de ? de - 1 : 1]), trou = !voisin ? 0 : de ? p.n - voisin.n - voisin.l.but : voisin.n - p.n - w;
      liste.forEach((t, i) => {
        if (t == o) return;
        const q = places.get(t);
        q.d = i > de && i <= vers ? -(w + trou) : i < de && i >= vers ? w + trou : 0;
        calme.matches ? q.x.saute(q.n + q.d) : q.x.vers(q.n + q.d);
        actifs.add(t);
      });
    }
    return !pousse;
  }
  function lacher(annule = false, e = null) {
    if (!prise) return;
    const { o, p, liste, de, vers, v, dehors } = prise;
    prise = null;
    lentille.removeAttribute("k-prise");
    o.removeAttribute("k-dehors");
    for (const t of liste) { const q = places.get(t); if (q) q.d = 0; }
    p.x.v = Math.max(-1800, Math.min(1800, v));
    if (o.selected) lx.v = p.x.v;
    actifs.add(o);
    setTimeout(() => o.removeAttribute("k-prise"), 240); // il reste au-dessus le temps de se poser
    if (!annule && dehors && e) {
      // Lâché sur une autre fenêtre de Kumo : il y va. Lâché dans le vide : il a la sienne.
      const autre = [...Services.wm.getEnumerator("navigator:browser")].find(w => w != window && !w.closed && w.kumo && w.PrivateBrowsingUtils.isWindowPrivate(w) == PrivateBrowsingUtils.isWindowPrivate(window)
        && e.screenX >= w.screenX && e.screenX <= w.screenX + w.outerWidth && e.screenY >= w.screenY && e.screenY <= w.screenY + 80);
      if (autre) return void autre.gBrowser.adoptTab(o, { tabIndex: autre.gBrowser.tabs.length, selectTab: true });
      if (gBrowser.tabs.length > 1) return void gBrowser.replaceTabWithWindow(o, { screenX: Math.round(e.screenX - 200), screenY: Math.round(e.screenY - 30) });
    }
    if (!annule && vers != de) { posees.add(o); gBrowser.moveTabTo(o, { tabIndex: gBrowser.tabs.indexOf(liste[vers]) }); }
    ranger();
  }
  let appui = null;
  addEventListener("mousemove", e => {
    if (!prise && !appui) return;
    if (!(e.buttons & 1)) { appui = null; return lacher(); }
    if (!prise) {
      if (Math.abs(e.clientX - appui.x) < (leger() ? 18 : 5)) return; // un doigt tremble toujours un peu
      const { o } = appui;
      appui = null;
      if (o.isConnected && !o.closing && !serre && etat == "ferme") saisir(o, e);
      return;
    }
    prise.souris = e.clientX;
    const b = barre.getBoundingClientRect(), dehors = e.clientY > b.bottom + 56 || e.clientY < -40;
    if (dehors != prise.dehors) prise.o.toggleAttribute("k-dehors", prise.dehors = dehors);
    reveiller();
  }, true);
  addEventListener("mouseup", e => { appui = null; if (prise) lacher(false, e); }, true);
  addEventListener("keydown", e => { if (prise && e.key == "Escape") { e.preventDefault(); e.stopPropagation(); lacher(true); } }, true);

  barre.addEventListener("mousemove", e => {
    if (leger()) return;
    const x = e.clientX - barre.getBoundingClientRect().left;
    lent.matches ? sx.saute(x) : sx.vers(x);
    reveiller();
  });
  barre.addEventListener("mouseenter", e => sx.saute(e.clientX - barre.getBoundingClientRect().left));

  // ---- Recherche : un verre qui sort de l'onglet ouvert, et qui y rentre
  const champ = id("urlbar");
  const fond = { g: new Ressort(0), d: new Ressort(0), h: new Ressort(0), b: new Ressort(0) };
  const MARGE = 8, HAUT = MARGE + 6;
  let etat = "ferme", voulu = false, boite = { g: 0, l: 0, h: 46 };
  const taille = () => leger() ? 52 : 46;
  // Le champ part de la taille de l'onglet, puis grandit avec ce qu'on écrit.
  let tape = false;
  const regle = document.createElementNS(HTML, "canvas").getContext("2d");
  regle.font = '400 16px system-ui, "Hiragino Sans"';
  function placerRecherche() {
    const r = document.documentElement.style, x = bande.ecran + lx.but, l = ll.but;
    regle.font = `400 ${leger() ? 17.5 : 16}px system-ui, "Hiragino Sans"`; // la même taille que dans leger.css
    const texte = regle.measureText(gURLBar.inputField.value || gURLBar.inputField.placeholder).width;
    // Pile la taille du texte, autant de vide à droite qu'à gauche. La liste de résultats, elle, a besoin d'un peu de largeur.
    let avant = 14; // les icônes que Firefox met parfois devant l'adresse
    for (let e = champ.querySelector(".urlbar-input-box")?.previousElementSibling; e; e = e.previousElementSibling) avant += e.getBoundingClientRect().width;
    boite.l = Math.min(Math.max(120, texte + avant + 18, gURLBar.view.isOpen ? (leger() ? 420 : 280) : 0), 640, innerWidth - 32);
    boite.g = Math.max(16, Math.min(x, innerWidth - boite.l - 16));
    r.setProperty("--k-x", x - MARGE + "px");
    r.setProperty("--k-l", l + "px");
    r.setProperty("--k-cible", boite.l + "px");
    r.setProperty("--k-gauche", boite.g + "px");
  }
  function viser(ouvert, saut) {
    const x = bande.ecran + lx.but;
    const but = ouvert ? { g: boite.g, d: boite.g + boite.l, h: HAUT, b: HAUT + boite.h } : { g: x, d: x + ll.but, h: HAUT, b: HAUT + taille() };
    for (const c in fond) saut ? fond[c].saute(but[c]) : fond[c].vers(but[c]);
  }
  function dessinerChamp(dt) {
    if (etat == "ferme") return true;
    let fini = true;
    for (const c in fond) fini = fond[c].avance(dt) & fini;
    const s = champ.style, bas = HAUT + boite.h;
    s.setProperty("--k-inset", `${fond.h.x - HAUT}px ${boite.g + boite.l - fond.d.x}px ${bas - fond.b.x}px ${fond.g.x - boite.g}px`);
    s.setProperty("--k-coupe", Math.max(0, bas - fond.b.x) + "px");
    s.setProperty("--k-coupe-d", Math.max(0, boite.g + boite.l - fond.d.x + fond.g.x - boite.g) + "px");
    s.setProperty("--k-colle", `${fond.g.x - boite.g}px ${fond.h.x - HAUT}px`);
    if (fini && etat == "rentre") {
      etat = "ferme";
      champ.removeAttribute("k-ouvert");
      champ.removeAttribute("k-ferme");
    }
    return fini;
  }
  function ouvrirChamp() {
    if (etat == "ouvert") return;
    placerRecherche();
    boite.h = champ.offsetHeight || taille();
    if (etat == "ferme") { tape = false; placerRecherche(); viser(false, true); }
    etat = "ouvert";
    // Au premier plan de la fenêtre, quelle que soit la version de Firefox.
    if (!champ.matches(":popover-open")) { champ.setAttribute("popover", "manual"); champ.showPopover(); }
    champ.setAttribute("k-ouvert", "");
    champ.removeAttribute("k-ferme");
    document.documentElement.setAttribute("k-recherche", "");
    viser(true, lent.matches);
    dessinerChamp(0);
    reveiller();
  }
  function fermerChamp() {
    if (etat != "ouvert") return;
    etat = "rentre";
    champ.setAttribute("k-ferme", "");
    document.documentElement.removeAttribute("k-recherche");
    viser(false, lent.matches);
    reveiller();
  }
  function etirer() {
    if (etat != "ouvert") return;
    placerRecherche();
    viser(true, lent.matches);
    dessinerChamp(0);
    reveiller();
  }
  // La liste de résultats change de hauteur : le verre suit en douceur au lieu de sauter.
  new ResizeObserver(() => {
    const h = champ.offsetHeight;
    if (!h || h == boite.h) return;
    boite.h = h;
    if (etat == "ouvert") { fond.b.vers(HAUT + h); dessinerChamp(0); reveiller(); }
  }).observe(champ);
  // Le verre s'ouvre et se ferme d'après l'état réel du champ, quel que soit le chemin (clic, ⌘L, nouvel onglet, Échap).
  function accorder() {
    const dedans = champ.contains(document.activeElement);
    // Sur l'accueil, on écrit dans la page : le champ de la barre ne s'ouvre que si on clique sur l'onglet.
    if (dedans && !voulu && !gURLBar.view.isOpen && gBrowser.currentURI.spec == ACCUEIL && !gURLBar.value) return gBrowser.selectedBrowser.focus();
    dedans || gURLBar.view.isOpen ? ouvrirChamp() : fermerChamp();
    if (!dedans) voulu = false;
    etirer();
  }
  function quitterChamp() {
    voulu = false;
    gURLBar.handleRevert();
    gURLBar.view.close();
    gBrowser.selectedBrowser.focus();
    accorder();
  }
  function chercher() {
    voulu = true;
    gURLBar.focus();
    gURLBar.select();
    accorder();
  }

  // ---- État de l'onglet ouvert
  function domaine(onglet) {
    const uri = onglet.linkedBrowser?.currentURI;
    if (!uri || !/^https?$/.test(uri.scheme)) return { texte: uri?.scheme == "file" ? "fichier" : "" };
    const hote = uri.displayHostPort.replace(/^www\./, "");
    return uri.scheme == "http" && !["localhost", "127.0.0.1"].includes(uri.host) ? { texte: `${hote} · ${mot("danger")}`, danger: true } : { texte: hote };
  }
  function actualiser(onglet = gBrowser.selectedTab) {
    let d = onglet.querySelector(".k-domaine");
    if (!d) { d = el("span", { class: "k-domaine" }); onglet.querySelector(".tab-label-container")?.append(d); }
    const attente = onglet.querySelector(".tab-throbber");
    if (attente && !attente.firstElementChild) attente.append(el("i", { class: "k-nuage" }, el("b"), el("b"), el("b")));
    const { texte, danger } = domaine(onglet);
    const neuf = d.textContent != texte;
    if (neuf) d.textContent = texte;
    d.toggleAttribute("danger", !!danger);
    onglet.toggleAttribute("k-nu", !texte);
    if (neuf || !onglet.style.getPropertyValue("--k-d")) onglet.style.setProperty("--k-d", Math.ceil(d.getBoundingClientRect().width) + "px");
    if (onglet.linkedBrowser.currentURI?.spec == "about:privatebrowsing" && onglet.label != mot("prive")) {
      onglet.setAttribute("label", mot("prive"));
      onglet.querySelector(".tab-label").textContent = mot("prive");
      onglet.querySelector(".tab-icon-image")?.setAttribute("src", `chrome://kumo/content/chats/${Kumo.chat()}.svg`);
    }
    if (!onglet.selected) return;
    transparence();
    id("k-retour").setAttribute("aria-disabled", !gBrowser.canGoBack);
    id("k-avancer").setAttribute("aria-disabled", !gBrowser.canGoForward);
    const occupe = onglet.hasAttribute("busy");
    recharger.toggleAttribute("occupe", occupe);
    lentille.toggleAttribute("occupe", occupe);
    const web = /^https?$/.test(onglet.linkedBrowser.currentURI?.scheme);
    partager.setAttribute("aria-disabled", !web);
    montrerAttraper();
  }

  // ---- Attraper une vidéo (MP4) ou son son (MP3)
  // Un seul bouton et une seule liste pour tous les téléchargements. S'il y a une vidéo dans la page, il propose de l'attraper.
  const videos = new WeakMap(); // navigateur -> adresse où une vidéo a joué
  const { Attraper } = ChromeUtils.importESModule("resource://kumo/attraper.sys.mjs");
  let peut = null, prises = [];
  const adresse = n => n.currentURI?.specIgnoringRef;
  function video(n) { videos.set(n, adresse(n)); montrerAttraper(); }
  function montrerAttraper() {
    const n = gBrowser.selectedBrowser, la = videos.get(n) == adresse(n) && (peut ??= Attraper.pret());
    attrape.toggleAttribute("video", !!la);
    const actives = prises.filter(p => p.actif), part = actives.reduce((s, p) => s + (p.part ?? 0), 0) / (actives.length || 1);
    attrape.toggleAttribute("actif", actives.length > 0);
    attrape.style.setProperty("--part", part);
    attrape.toggleAttribute("neuf", !actives.length && prises.some(p => p.neuf));
  }
  function lancerAttraper(format) {
    const p = { date: Date.now(), source: adresse(gBrowser.selectedBrowser), titre: gBrowser.contentTitle, format, actif: true, part: null, etape: "prepare", lignes: null };
    prises.push(p);
    p.travail = Attraper.lancer(adresse(gBrowser.selectedBrowser), format, s => { p.etape = s.etape; p.part = s.part; p.titre = s.titre ?? p.titre; montrerAttraper(); p.dire?.(); });
    p.travail.fini.then(r => { p.chemin = r.chemin; p.etape = "fini"; p.neuf = true; noter(p); }, e => { p.etape = "rate"; p.code = e.code; if (e.code == "annule") prises = prises.filter(x => x != p); })
      .finally(() => { p.actif = false; montrerAttraper(); p.dire?.(); });
  }
  const { Downloads } = ChromeUtils.importESModule("resource://gre/modules/Downloads.sys.mjs");
  const listeDL = Downloads.getList(PrivateBrowsingUtils.isWindowPrivate(window) ? Downloads.PRIVATE : Downloads.PUBLIC);
  // Une vidéo attrapée rejoint aussi la liste des téléchargements.
  async function noter(p) {
    try {
      const d = await Downloads.createDownload({ source: { url: p.source, isPrivate: PrivateBrowsingUtils.isWindowPrivate(window) }, target: p.chemin });
      Object.assign(d, { succeeded: true, stopped: true, hasProgress: true, progress: 100, startTime: new Date() });
      await d.refresh();
      d.kumo = true;
      await (await listeDL).add(d);
    } catch (e) { Cu.reportError(e); }
  }
  // Les téléchargements ordinaires passent par le même bouton et la même liste.
  async function suivreDL() {
    const suivis = new Map(), l = await listeDL;
    const vue = {
      onDownloadAdded(d) {
        if (d.kumo) return;
        if (d.stopped && !(d.succeeded && d.target.exists !== false)) return;
        const p = { titre: PathUtils.filename(d.target.path), format: "telechargements", actif: !d.stopped, chemin: d.stopped ? d.target.path : null, date: +d.startTime, part: null, etape: d.stopped ? "fini" : "telecharge", ouvrir: () => d.launch(), oublier: () => l.remove(d), travail: { annuler: () => d.cancel().then(() => d.removePartialData()) } };
        suivis.set(d, p);
        prises.push(p);
        vue.onDownloadChanged(d);
      },
      onDownloadChanged(d) {
        const p = suivis.get(d);
        if (!p) return;
        p.titre = PathUtils.filename(d.target.path);
        p.part = d.hasProgress ? d.progress / 100 : null;
        const finit = p.actif && d.stopped;
        p.actif = !d.stopped;
        if (!d.stopped) p.etape = "telecharge";
        else if (d.succeeded) { p.etape = "fini"; p.chemin = d.target.path; }
        else if (d.canceled) { p.etape = "rate"; p.code = "annule"; prises = prises.filter(x => x != p); }
        else if (d.error) { p.etape = "rate"; p.code = d.error.becauseBlocked ? "bloque" : "rate"; }
        if (finit && p.code != "annule") p.neuf = true;
        montrerAttraper();
        p.dire?.();
      },
      onDownloadRemoved(d) { const p = suivis.get(d); suivis.delete(d); if (p) { prises = prises.filter(x => x != p); montrerAttraper(); } },
    };
    await l.addView(vue);
    addEventListener("unload", () => l.removeView(vue), { once: true });
  }
  suivreDL().catch(Cu.reportError);
  function rangee(q, p) {
    const etat = el("small"), nom = el("b"), jauge = el("i", { class: "k-jauge" });
    const image = el("img", { width: 28, height: 28, alt: "" });
    const petit = (n, trace, f) => el("i", { class: "k-croix", role: "button", title: mot(n), "aria-label": mot(n), onclick: e => { e.stopPropagation(); f(); } }, icone(trace));
    const montrer = petit("montrer", "dossier", () => { q.hidePopup(); new FileUtils.File(p.chemin).reveal(); });
    const fermer = petit(p.actif ? "annuler" : "enlever", "stop", () => {
      if (p.actif) return void p.travail.annuler();
      prises = prises.filter(x => x != p);
      p.oublier?.();
      l.remove();
      montrerAttraper();
    });
    const l = el("button", { class: "k-ligne k-prise-video", role: "menuitem", onclick: () => {
      if (!p.chemin) return;
      q.hidePopup();
      p.ouvrir ? p.ouvrir() : new FileUtils.File(p.chemin).launch();
    } }, image, el("span", {}, nom, etat, jauge), montrer, fermer);
    p.dire = () => {
      nom.textContent = l.title = p.titre;
      etat.textContent = p.etape == "rate" ? mot("rate_" + p.code) : p.etape == "telecharge" && p.part != null ? Math.round(p.part * 100) + " %" : mot("etape_" + p.etape);
      jauge.style.setProperty("--part", p.part ?? 0);
      const fichier = "moz-icon://" + encodeURIComponent(p.chemin ? PathUtils.filename(p.chemin) : /^mp[34]$/.test(p.format) ? "a." + p.format : p.titre) + "?size=32";
      if (image.src != fichier) image.src = fichier;
      l.toggleAttribute("actif", p.actif);
      montrer.hidden = !p.chemin;
      fermer.title = mot(p.actif ? "annuler" : "enlever");
      if (p.code == "annule") l.remove();
    };
    p.dire();
    return l;
  }
  function ouvrirAttraper() {
    for (const p of prises) p.neuf = false;
    montrerAttraper();
    panneau("attraper", attrape, q => {
      const choix = attrape.hasAttribute("video") ? [...["mp4", "mp3"].map(f => ligne(q, f, () => { lancerAttraper(f); setTimeout(ouvrirAttraper, 180); })), trait()] : [];
      const liste = [...prises].sort((a, b) => b.actif - a.actif || b.date - a.date).slice(0, 6).map(p => rangee(q, p));
      return [...choix, ...(liste.length ? liste : [el("p", { class: "k-vide" }, mot("vide"))]), trait(), ligne(q, "dossier", async () => new FileUtils.File(await Downloads.getPreferredDownloadsDirectory()).launch(), mot("tout"))];
    });
  }

  // ---- Menus
  const cartes = {};
  function panneau(nom, ancre, remplir, dessous = false) {
    let p = cartes[nom];
    if (!p) {
      p = cartes[nom] = document.createXULElement("panel");
      p.id = "k-menu-" + nom;
      p.className = "k-menu";
      p.setAttribute("type", "arrow");
      p.setAttribute("noautofocus", "true");
      p.setAttribute("consumeoutsideclicks", "true");
      p.append(el("div", { class: "k-carte", role: "menu" }));
      p.addEventListener("popupshown", () => p.ancre.setAttribute("aria-expanded", "true"));
      p.addEventListener("popuphidden", () => p.ancre.removeAttribute("aria-expanded"));
      p.addEventListener("popupshowing", () => {
        if (leger()) return void p.firstElementChild.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 110, easing: "ease-out" });
        if (lent.matches) return;
        const c = p.firstElementChild;
        const doux = "cubic-bezier(.2,.9,.25,1)";
        c.animate([{ transform: "scale(.88)" }, { transform: "none" }], { duration: 380, easing: doux });
        c.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 110, easing: "ease-out" });
        [...c.children].forEach((l, i) => i && l.animate([{ opacity: 0, transform: "translateY(-8px)" }, { opacity: 1, transform: "none" }],
          { duration: 300, delay: 12 * Math.min(i, 14), easing: doux, fill: "backwards" }));
      });
      p.addEventListener("keydown", e => {
        const pas = { ArrowDown: 1, ArrowUp: -1 }[e.key];
        if (!pas) return;
        const l = [...p.querySelectorAll("button")], i = l.indexOf(document.activeElement);
        l[(i + pas + l.length) % l.length].focus();
        e.preventDefault();
      });
      id("mainPopupSet").append(p);
    }
    if (p.state != "closed") return p.hidePopup();
    p.ancre = ancre;
    p.firstElementChild.replaceChildren(verre(), ...remplir(p));
    if (dessous) {
      p.firstElementChild.style.transformOrigin = "40px -12px";
      p.openPopup(ancre, "bottomleft topleft", -14, 0);
      return p;
    }
    // Posé dans la page, à 18 px du bord : la barre de défilement reste visible. Le menu grandit depuis son bouton.
    const b = barre.getBoundingClientRect(), a = ancre.getBoundingClientRect();
    p.firstElementChild.style.transformOrigin = `calc(100% - ${b.right - 18 - a.left - a.width / 2}px) -20px`;
    p.openPopup(barre, "bottomright topright", -10, 4);
    return p;
  }
  const ligne = (p, nom, action, texte = mot(nom)) => el("button", { class: "k-ligne", role: "menuitem", onclick: e => { p.hidePopup(); action(e); } }, ...(TRACES[nom] || LETTRES[nom] ? [icone(nom)] : []), el("span", {}, texte));
  const trait = () => el("div", { class: "k-trait" });
  function bascule(nom, actif, action) {
    const b = el("button", { class: "k-ligne", role: "menuitemcheckbox", "aria-checked": actif, onclick: async () => {
      const suite = b.getAttribute("aria-checked") != "true";
      b.setAttribute("aria-checked", suite);
      await action(suite);
    } }, icone(nom), el("span", {}, mot(nom)), el("i", { class: "k-bascule" }));
    return b;
  }
  function ligneZoom() {
    const valeur = el("button", { title: "100 %", onclick: () => { FullZoom.reset(); bientot(); } });
    const lire = () => valeur.textContent = Math.round(ZoomManager.zoom * 100) + " %";
    const bientot = () => { lire(); setTimeout(lire, 60); };
    const b = (nom, f) => el("button", { title: mot(nom), "aria-label": mot(nom), onclick: () => { f(); bientot(); } }, icone(nom));
    lire();
    return el("div", { class: "k-choix k-zoom", role: "group", "aria-label": mot("zoom") }, b("moins", () => FullZoom.reduce()), valeur, b("davantage", () => FullZoom.enlarge()));
  }
  function ouvrirReglages() { switchToTabHavingURI(Services.io.newURI("chrome://kumo/content/reglages.html"), true, { triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal() }); }
  function ouvrirPage(page) { switchToTabHavingURI(Services.io.newURI("chrome://kumo/content/" + page), true, { ignoreFragment: "whenComparingAndReplace", triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal() }); }
  function ouvrirBiblio(vue) { vue == "telechargements" ? ouvrirAttraper() : ouvrirPage("biblio.html#" + vue); }
  function copierLien() {
    Cc["@mozilla.org/widget/clipboardhelper;1"].getService(Ci.nsIClipboardHelper).copyString(gBrowser.currentURI.displaySpec);
    const d = gBrowser.selectedTab.querySelector(".k-domaine");
    if (d) { d.textContent = mot("copie"); setTimeout(() => actualiser(), 1200); }
  }
  // Préparé à l'avance, pour que le premier menu s'ouvre aussi vite que les suivants.
  let partages = null;
  async function preparer() {
    document.fonts.load('480 17px "Newsreader Kumo"').then(() => ranger(true));
    partages = service().getSharingProviders?.("https://example.org/");
  }
  const service = () => Cc["@mozilla.org/widget/macsharingservice;1"].getService(Ci.nsIMacSharingService);
  function ouvrirUblock() {
    const { ExtensionParent } = ChromeUtils.importESModule("resource://gre/modules/ExtensionParent.sys.mjs");
    const ext = WebExtensionPolicy.getByID(UBLOCK)?.extension;
    if (ext) ExtensionParent.apiManager.global.browserActionFor(ext).triggerAction(window);
  }
  const { Moteur } = ChromeUtils.importESModule("resource://kumo/moteur.sys.mjs");
  function changerMoteur() { if (Services.prompt.confirm(window, mot("versSafari"), mot("moteurDemande"))) Moteur.partir(window).catch(Cu.reportError); }
  function ouvrirMenu() {
    const dixten = Kumo.dixten(window);
    // Les pubs, les couleurs et le moteur se règlent dans les petits réglages.
    panneau("points", points, p => {
      const page = [...(/^https?$/.test(gBrowser.currentURI.scheme) && id("translations-button") ? [ligne(p, "traduire", () => id("translations-button").click())] : []), ...(dixten ? [bascule("dixten", dixten.allume, dixten.changer)] : [])];
      return [
        ligneZoom(),
        trait(),
        ligne(p, "lien", copierLien),
        ligne(p, "historique", () => ouvrirBiblio("historique")),
        ligne(p, "favoris", () => ouvrirBiblio("favoris")),
        ligne(p, "motsdepasse", () => ouvrirBiblio("motsdepasse")),
        ligne(p, "telechargements", () => setTimeout(ouvrirAttraper, 180)),
        trait(),
        ...(page.length ? [...page, trait()] : []),
        ligne(p, "reglages", ouvrirReglages),
      ];
    });
  }
  function ouvrirPartage() {
    const uri = gBrowser.currentURI.spec, titre = gBrowser.contentTitle;
    // Les Firefox récents laissent macOS dessiner ce menu.
    if (!service().getSharingProviders) return service().shareUrlWithPicker(partager, [uri], [titre], titre, [], { label: mot("lien"), handler: copierLien });
    panneau("partager", partager, p => [
      ligne(p, "lien", copierLien),
      trait(),
      ...(partages ??= service().getSharingProviders(uri)).map(s => {
        const l = ligne(p, "", () => service().shareUrl(s.name, uri, titre), s.menuItemTitle);
        l.prepend(el("img", { src: s.image, width: 21, height: 21, alt: "" }));
        return l;
      }),
    ]);
  }

  // ---- Reflet : une petite photo du haut de la page, retournée sous le verre comme dans une vitre
  const toiles = [el("canvas"), el("canvas")];
  const halo = el("div", { id: "k-lueur" }, ...toiles);
  barre.prepend(halo);
  let tour = 0, photo = 0;
  let minuteur = 0;
  function lueurBientot() { // après l'animation, pas pendant
    clearTimeout(minuteur);
    minuteur = setTimeout(() => requestIdleCallback(() => lueur(), { timeout: 600 }), 420);
  }
  async function lueur(navigateur = gBrowser.selectedBrowser, ou = null) {
    if (navigateur != gBrowser.selectedBrowser || document.hidden || leger() || !Services.prefs.getBoolPref("kumo.lueur", false)) return;
    const n = ++photo, vue = /^(https?|file)$/.test(navigateur.currentURI?.scheme) && navigateur.browsingContext?.currentWindowGlobal;
    if (!vue) { for (const t of toiles) t.removeAttribute("vu"); return; }
    let vignette;
    try {
      ou ??= await vue.getActor("Kumo").sendQuery("ou");
      vignette = await vue.drawSnapshot(new DOMRect(ou.x, ou.y, ou.l, 74), 0.06, "rgba(0,0,0,0)"); // seulement le haut
    } catch { return; } // page quittée entre-temps
    if (n != photo) return vignette.close();
    const t = toiles[tour ^= 1], c = t.getContext("2d"), nuit = matchMedia("(prefers-color-scheme: dark)").matches;
    t.width = vignette.width;
    t.height = vignette.height + 4;
    c.filter = nuit ? "blur(1.5px) saturate(1.9) brightness(.55)" : "blur(1.5px) saturate(1.6)";
    c.drawImage(vignette, -3, -2, t.width + 6, t.height + 4);
    vignette.close();
    t.setAttribute("vu", "");
    toiles[tour ^ 1].removeAttribute("vu");
  }

  // ---- Réglages suivis en direct
  // Seules les pages web passent derrière la barre ; les réglages et l'accueil restent dessous.
  function transparence() {
    const web = /^https?$/.test(gBrowser.currentURI?.scheme);
    document.documentElement.toggleAttribute("k-transparence", web && Services.prefs.getBoolPref(TRANSPARENCE, false));
  }
  function changerTransparence() {
    transparence();
    const oui = Services.prefs.getBoolPref(TRANSPARENCE, false);
    for (const b of gBrowser.browsers) {
      try { b.browsingContext?.currentWindowGlobal?.getActor("Kumo").sendAsyncMessage("transparence", oui); } catch {} // page interne : rien à faire
    }
  }
  function mots() {
    for (const b of document.querySelectorAll("[data-mot]")) { b.title = mot(b.dataset.mot); b.setAttribute("aria-label", b.title); }
  }

  // Fermer la dernière fenêtre quitte Kumo pour de vrai. En quittant ainsi, les onglets sont gardés.
  const derniere = () => [...Services.wm.getEnumerator("navigator:browser")].filter(w => !w.closed).length < 2;
  // Fermé en plein écran, macOS garde parfois un bureau fantôme : on en sort d'abord, sans oublier le choix.
  let sortie = false;
  const fermer = () => Services.startup.quit(Ci.nsIAppStartup.eAttemptQuit);
  const quitter = () => {
    if (!window.fullScreen || sortie) return fermer();
    sortie = true;
    window.fullScreen = false;
    setTimeout(fermer, 1300);
  };
  addEventListener("close", e => { if (e.target == window || e.target == document) if (derniere()) { e.preventDefault(); e.stopImmediatePropagation(); quitter(); } }, true);
  const fermerFenetre = BrowserCommands.tryToCloseWindow;
  BrowserCommands.tryToCloseWindow = (...a) => derniere() ? quitter() : fermerFenetre.apply(BrowserCommands, a);

  // Tous les panneaux arrivent comme le menu : ils grandissent depuis leur attache.
  addEventListener("popupshowing", e => {
    const p = e.target;
    if (lent.matches || p.localName != "panel" || p.getAttribute("type") != "arrow" || p.classList.contains("k-menu")) return;
    const c = p.shadowRoot?.querySelector("[part~=content]");
    if (!c) return;
    c.style.transformOrigin = p.anchorNode?.id == "k-points" ? "calc(100% - 24px) 0" : "48px 0";
    c.animate([{ transform: "translateY(-10px) scale(.9)" }, { transform: "none" }], { duration: 380, easing: "cubic-bezier(.2,.9,.25,1)" });
    c.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 120, easing: "ease-out" });
  }, true);

  // Ce que Firefox propose et que Kumo n'a pas : IA, comptes, panneau latéral, barre à personnaliser, avis à donner.
  const DEHORS = "menu_newAIWindow menu_newClassicWindow menu_newUserContext goOfflineMenuitem viewToolbarsMenu viewSidebarMenuMenu chatsHistoryMenu recentChatsHeader sync-tabs-menuitem historyRemoteTabsPromo bookmarksRemoteTabsPromo bookmarksToolbarFolderMenu menu_mobileBookmarks profiles-menu sync-setup sync-enable sync-unverifieditem sync-syncnowitem sync-reauthitem menu_openFirefoxView menu_setAsDefault menu_referralsPage menu_openHelp help_reportBrokenSite feedbackPage helpSwitchDevice context-openlinksmartwindow context-openlinkincontainertab context-previewlink context-ask-chat context-sendimage context-sendvideo context-sendaudio context-use-mini-window context_reopenInContainer context_moveTabToGroup context_moveTabToNewGroup context_ungroupTab context_addNote context_askChat context_moveTabToSplitView context_separateSplitView";
  function epurer() {
    for (const e of DEHORS.split(" ").map(id)) if (e) { e.hidden = true; e.setAttribute("collapsed", "true"); }
    id("toolbar-context-menu")?.addEventListener("popupshowing", e => { if (e.target.id == "toolbar-context-menu") e.preventDefault(); }, true);
  }
  // Un seul zoom pour tous les sites : celui qu'on choisit devient le zoom de départ partout, et les anciens réglages site par site s'effacent.
  const ZOOM = "browser.content.full-zoom";
  function zoomer(v) {
    v = Math.round(v * 100) / 100;
    Services.prefs.setStringPref("kumo.zoom", String(v));
    const cps = Cc["@mozilla.org/content-pref/service;1"].getService(Ci.nsIContentPrefService2);
    cps.removeByName(ZOOM, null, { handleCompletion: () => cps.setGlobal(ZOOM, v, null), handleError() {}, handleResult() {} });
    for (const n of gBrowser.browsers) if (/^(https?|file)$/.test(n.currentURI?.scheme)) try { n.fullZoom = v; } catch {}
  }
  function unifierZoom() {
    for (const f of ["enlarge", "reduce", "reset"]) {
      const origine = FullZoom[f].bind(FullZoom);
      FullZoom[f] = async (...a) => { if (f == "reset") ZoomManager.zoom = 1; else await origine(...a); zoomer(ZoomManager.zoom); };
    }
  }
  function brancher() {
    if (!window.kumoSafari) unifierZoom();
    epurer();
    // Toutes les demandes (clé de sécurité, caméra, position, mots de passe) sortent de l'onglet ouvert.
    // Sans ça, Firefox les accroche à une icône cachée : elles s'ouvrent et se referment en boucle, invisibles.
    PopupNotifications._getVisibleAnchorElement = () => gBrowser.selectedTab;
    gBrowser.tabpanels.parentNode.append(voile);
    const onglets = gBrowser.tabContainer;
    for (const o of gBrowser.tabs) actualiser(o);
    onglets._lockTabSizing = () => {}; // sinon Firefox fige la largeur des onglets quand on en ferme un
    let prevu = false;
    const bientot = () => { if (!prevu) { prevu = true; queueMicrotask(() => { prevu = false; ranger(); }); } };
    onglets.addEventListener("TabSelect", () => { actualiser(); bientot(); /* une seule mise en place, même si dix choses changent à la fois */ if (leger()) lentille.animate([{ opacity: 0.35 }, { opacity: 1 }], { duration: 130, easing: "ease-out" }); lueurBientot(); });
    onglets.addEventListener("TabOpen", e => {
      actualiser(e.target);
      // Firefox pose « fadein » une image plus tard : c'est là que l'onglet prend sa place.
      new MutationObserver((_, m) => { m.disconnect(); ranger(); }).observe(e.target, { attributes: true, attributeFilter: ["fadein"] });
    });
    onglets.addEventListener("TabClose", e => {
      appui = null;
      lacher(true);
      const o = e.target, p = places.get(o);
      if (p && !lent.matches) {
        o.style.setProperty("--k-g", p.x.x + "px");
        o.style.setProperty("--k-l", p.l.x + "px");
        o.style.translate = o.style.clipPath = "";
        new MutationObserver((_, m) => { m.disconnect(); o.toggleAttribute("k-part", true); ranger(); }).observe(o, { attributes: true, attributeFilter: ["fadein"] });
      }
      setTimeout(ranger, 0);
    });
    for (const n of ["TabMove", "TabPinned", "TabUnpinned", "TabShow", "TabHide", "TabAnimationEnd"]) onglets.addEventListener(n, bientot);
    onglets.addEventListener("TabAttrModified", e => { actualiser(e.target); bientot(); if (e.detail.changed.includes("label")) trierBientot(); });
    onglets.addEventListener("mousedown", e => {
      const o = e.target.closest?.(".tabbrowser-tab");
      appui = e.button == 0 && o && !(e.metaKey || e.shiftKey || e.ctrlKey) && !gBrowser.multiSelectedTabsCount && !e.target.closest(".tab-close-button, .tab-audio-button, .k-nombre") ? { o, x: e.clientX } : null;
    }, true);
    onglets.addEventListener("dragstart", e => { if (serre || appui || prise) { e.preventDefault(); e.stopPropagation(); } }, true);
    const surRangement = () => { ranger(); trierBientot(); };
    Services.prefs.addObserver(RANGE, surRangement);
    addEventListener("unload", () => Services.prefs.removeObserver(RANGE, surRangement), { once: true });
    const surPlus = () => ranger(true);
    Services.prefs.addObserver(PLUS, surPlus);
    addEventListener("unload", () => Services.prefs.removeObserver(PLUS, surPlus), { once: true });
    trierBientot();
    onglets.arrowScrollbox.scrollbox.addEventListener("scroll", defiler);
    new MutationObserver(() => ranger(true)).observe(onglets, { attributes: true, attributeFilter: ["movingtab"] });
    new ResizeObserver(() => { ranger(true); placerRecherche(); if (etat == "ouvert") viser(true, true); }).observe(barre);

    // Un clic sur l'onglet déjà ouvert lance la recherche (pas pendant un glisser).
    // Un clic ailleurs dans la barre, la recherche ouverte, la referme simplement.
    let ferme = 0;
    id("navigator-toolbox").addEventListener("mousedown", e => {
      if (etat != "ouvert" || champ.contains(e.target)) return;
      ferme = performance.now();
      quitterChamp();
    }, true);
    let depart = null;
    onglets.addEventListener("mousedown", e => {
      const o = e.target.closest?.(".tabbrowser-tab");
      depart = performance.now() - ferme > 50 && e.button == 0 && o?.selected && !e.target.closest(".tab-close-button, .k-bouton, .tab-audio-button") && !e.metaKey && !e.shiftKey ? { o, x: e.screenX, y: e.screenY } : null;
    }, true);
    onglets.addEventListener("mouseup", e => {
      if (depart && e.target.closest?.(".tabbrowser-tab") == depart.o && Math.hypot(e.screenX - depart.x, e.screenY - depart.y) < (leger() ? 18 : 5)) chercher();
      depart = null;
    });
    new MutationObserver(() => setTimeout(accorder, 0)).observe(champ, { attributes: true, attributeFilter: ["focused", "open"] });
    addEventListener("focus", () => setTimeout(accorder, 0), true);
    champ.addEventListener("input", () => { tape = true; etirer(); });
    // Une invite courte : celle de Firefox ne tient pas dans un petit champ.
    Services.scriptloader.loadSubScript("chrome://kumo/content/plume.js", window);
    plume(gURLBar.inputField);
    const invite = () => { if (gURLBar.inputField.placeholder != mot("chercher")) gURLBar.inputField.placeholder = mot("chercher"); };
    new MutationObserver(invite).observe(gURLBar.inputField, { attributes: true, attributeFilter: ["placeholder"] });
    invite();
    champ.addEventListener("keydown", e => {
      if (e.isComposing || e.keyCode == 229) return; // saisie japonaise en cours : Entrée et Échap valident les kanji
      if (e.key == "Enter" && gURLBar.value) {
        setTimeout(() => { if (!gURLBar.view.isOpen && champ.contains(document.activeElement)) gBrowser.selectedBrowser.focus(); accorder(); }, 60);
      }
      if (e.key == "Escape" && !e.defaultPrevented) quitterChamp();
    });

    gBrowser.addProgressListener({
      QueryInterface: ChromeUtils.generateQI(["nsIWebProgressListener", "nsISupportsWeakReference"]),
      onLocationChange: () => actualiser(), onStateChange: () => actualiser(), onSecurityChange: () => actualiser(),
      onProgressChange() {},
    });
    Services.prefs.addObserver(TRANSPARENCE, changerTransparence);
    const langue = { observe() { mots(); invite(); actualiser(); } };
    Services.obs.addObserver(langue, "intl:app-locales-changed");
    Services.prefs.addObserver("kumo.minuscules", langue);
    addEventListener("unload", () => { Services.prefs.removeObserver("kumo.minuscules", langue); Services.prefs.removeObserver(TRANSPARENCE, changerTransparence); Services.obs.removeObserver(langue, "intl:app-locales-changed"); }, { once: true });
    const sombre = matchMedia("(prefers-color-scheme: dark)");
    const teinte = () => Services.prefs.setBoolPref("kumo.sombre", sombre.matches);
    sombre.addEventListener("change", teinte);
    teinte();
    transparence();
    const surLeger = () => { for (const t of toiles) t.removeAttribute("vu"); requestAnimationFrame(() => { ranger(true); placerRecherche(); }); };
    Services.prefs.addObserver(LEGER, surLeger);
    addEventListener("unload", () => Services.prefs.removeObserver(LEGER, surLeger), { once: true });
    requestIdleCallback(() => preparer().catch(Cu.reportError), { timeout: 1500 });
    mots();
    ranger(true);
    accorder();
    // Plein écran retenu d'une fois sur l'autre. Une vidéo en grand ne compte pas.
    const PLEIN = "kumo.plein";
    if (Services.prefs.getBoolPref(PLEIN, false) && window.toolbar.visible && !window.fullScreen) setTimeout(() => { window.fullScreen = true; }, 150);
    let plein = 0;
    addEventListener("fullscreen", () => { clearTimeout(plein); plein = setTimeout(() => { if (!sortie && !document.fullscreenElement && !document.documentElement.hasAttribute("inDOMFullscreen") && leger()) Services.prefs.setBoolPref(PLEIN, window.fullScreen); }, 1500); });
    window.kumo = { zoomer, trier, ouvrirUblock, chercher, ouvrirMenu, ouvrirPartage, lueur, ranger, video, ouvrirAttraper, ouvrirBiblio, organiser: () => organiser(), ouvrirPage, changerMoteur, quitter: () => quitter() };
  }
  // Les réglages de Kumo d'abord ; ceux de Firefox restent accessibles depuis cette page.
  const reglages = window.openPreferences;
  window.openPreferences = (page, ...suite) => !page || page == "paneGeneral" ? ouvrirReglages() : /password|logins/i.test(page) ? ouvrirBiblio("motsdepasse") : reglages.call(window, page, ...suite);
  // Les fenêtres de Firefox laissent la place aux pages de Kumo, d'où qu'on les demande (menus du Mac, raccourcis clavier).
  const ranger_ = PlacesCommandHook.showPlacesOrganizer;
  PlacesCommandHook.showPlacesOrganizer = quoi => ouvrirBiblio(/history/i.test(quoi) ? "historique" : /download/i.test(quoi) ? "telechargements" : "favoris");
  const organiser = () => ranger_.call(PlacesCommandHook, "BookmarksMenu");
  window.openAboutDialog = () => ouvrirPage("apropos.html");
  LoginHelper.openPasswordManager = () => ouvrirBiblio("motsdepasse");
  if (gBrowserInit.delayedStartupFinished) brancher();
  else {
    const attente = s => { if (s == window) { Services.obs.removeObserver(attente, "browser-delayed-startup-finished"); brancher(); } };
    Services.obs.addObserver(attente, "browser-delayed-startup-finished");
  }
}
