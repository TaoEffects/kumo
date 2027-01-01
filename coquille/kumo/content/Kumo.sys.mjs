// Point de départ : pose la feuille de style et la barre dans chaque fenêtre.
const FENETRE = "chrome://browser/content/browser.xhtml";
const ACCUEIL = "chrome://kumo/content/accueil.html";

const DIALOGUES = /^chrome:\/\/(global\/content\/(commonDialog|selectDialog|appPicker)|mozapps\/content\/downloads\/|browser\/content\/(preferences\/dialogs|sanitize|places\/bookmarkProperties))/;
const INTERNES = /^(about:(preferences|addons|downloads)|chrome:\/\/browser\/content\/places\/places\.xhtml)/;
const DIXTEN = "{59812185-ea92-4cca-8ab7-cfcacee81281}";

// Chaque ciel a son chat ; kumo.chat permet d'en choisir un autre.
export const CHATS = { ambre: "A4", sauge: "B3", violette: "B4", nuit: "B2" };

// Le garde : même si un réglage change, ni le moteur ni une extension ne parlent à un serveur de mesure ou de publicité. Les pages des sites, elles, sont l'affaire d'uBlock.
const MESURE = /(^|\.)(bugsnag\.com|telemetry\.mozilla\.(org|com)|ads\.mozilla\.org|(contile|merino|topsites|classify-client|dap)\.services\.mozilla\.com|spocs\.(getpocket|mozilla)\.(com|net)|normandy\.(cdn|services)\.mozilla\.(net|com)|crash-(reports|stats)\.mozilla\.(com|org)|api\.divviup\.org|mozilla\.fastly-edge\.com)$/;
export const GARDE = {
  arretes: [],
  observe(c) {
    try {
      c.QueryInterface(Ci.nsIHttpChannel);
      if (!MESURE.test(c.URI.host)) return;
      const p = c.loadInfo.triggeringPrincipal;
      if (p?.isContentPrincipal && !p.addonId) return;
      c.cancel(Cr.NS_ERROR_BLOCKED_BY_POLICY);
      this.arretes.push(c.URI.host);
    } catch {}
  },
};

export const Kumo = {
  chat() {
    const choix = Services.prefs.getCharPref("kumo.chat", "auto");
    return choix == "auto" ? CHATS[Services.prefs.getCharPref("kumo.theme")] ?? "B4" : choix;
  },
  // Gardés dans un réglage, pour pouvoir les rendre modifiables un jour.
  raccourcis() {
    try { return JSON.parse(Services.prefs.getStringPref("kumo.raccourcis")); } catch { return []; }
  },
  // Barre de défilement à la couleur du thème, partout. Un site qui a la sienne la garde.
  defilement() {
    const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
    const c = { ambre: "226 150 88", sauge: "104 170 134", violette: "150 118 232", nuit: "100 124 228" }[Services.prefs.getCharPref("kumo.theme")] ?? "150 140 130";
    const uri = Services.io.newURI("data:text/css," + encodeURIComponent(`:root { scrollbar-color: rgb(${c} / .8) rgb(${c} / .1); }`));
    if (this.barreActuelle) sss.unregisterSheet(this.barreActuelle, sss.USER_SHEET);
    sss.loadAndRegisterSheet(uri, sss.USER_SHEET);
    this.barreActuelle = uri;
  },
  // L'icône du Dock suit le chat choisi tant que Kumo est ouvert.
  dock() {
    if (Services.appinfo.OS != "Darwin") return;
    const f = Services.dirsvc.get("GreD", Ci.nsIFile);
    for (const n of ["kumo", "content", "chats", this.chat() + "-dock.png"]) f.append(n);
    if (!f.exists()) return;
    const { ctypes } = ChromeUtils.importESModule("resource://gre/modules/ctypes.sys.mjs");
    const objc = ctypes.open("/usr/lib/libobjc.A.dylib");
    try {
      const id = ctypes.voidptr_t, texte = ctypes.char.ptr;
      const classe = objc.declare("objc_getClass", ctypes.default_abi, id, texte), sel = objc.declare("sel_registerName", ctypes.default_abi, id, texte);
      const envoi = (...types) => objc.declare("objc_msgSend", ctypes.default_abi, id, id, id, ...types);
      const chemin = envoi(texte)(classe("NSString"), sel("stringWithUTF8String:"), f.path);
      const image = envoi(id)(envoi()(classe("NSImage"), sel("alloc")), sel("initWithContentsOfFile:"), chemin);
      if (!image.isNull()) envoi(id)(envoi()(classe("NSApplication"), sel("sharedApplication")), sel("setApplicationIconImage:"), image);
    } finally { objc.close(); }
  },
  // 10ten s'allume et s'éteint par son bouton ; son icône dit dans quel état il est.
  dixten(fenetre) {
    // Sur iPad, 10ten n'est posé que si on le demande : son dictionnaire occupe l'appareil un long moment.
    const boite = Services.dirsvc.get("GreD", Ci.nsIFile);
    boite.append("en-plus"); boite.append("10ten.xpi");
    if (!WebExtensionPolicy.getByID(DIXTEN) && boite.exists()) return { allume: false, changer: () => this.poserDixten(boite) };
    const ext = WebExtensionPolicy.getByID(DIXTEN)?.extension;
    if (!ext) return null;
    const { ExtensionParent } = ChromeUtils.importESModule("resource://gre/modules/ExtensionParent.sys.mjs");
    const bouton = ExtensionParent.apiManager.global.browserActionFor?.(ext);
    if (!bouton) return null;
    const icone = JSON.stringify(bouton.action.getProperty(fenetre.gBrowser.selectedTab, "icon") ?? "");
    return { allume: !icone.includes("disabled"), changer: () => bouton.triggerAction(fenetre) };
  },
  async poserDixten(boite) {
    const { AddonManager } = ChromeUtils.importESModule("resource://gre/modules/AddonManager.sys.mjs");
    const deja = await AddonManager.getAddonByID(DIXTEN);
    deja ? await deja.enable() : await (await AddonManager.getInstallForFile(boite)).install();
    Services.prefs.clearUserPref("kumo.10ten.allume");
    this.attente = false;
    this.allumerDixten(Services.wm.getMostRecentWindow("navigator:browser"));
  },
  // Au tout premier lancement, 10ten est éteint : on l'allume une fois, puis c'est toi qui décides.
  async allumerDixten(fenetre) {
    if (Services.prefs.getBoolPref("kumo.10ten.allume", false) || this.attente) return;
    this.attente = true;
    const { setTimeout } = ChromeUtils.importESModule("resource://gre/modules/Timer.sys.mjs");
    for (let i = 0; i < 60 && !fenetre.closed; i++) {
      await new Promise(r => setTimeout(r, 500));
      const pret = WebExtensionPolicy.getByID(DIXTEN)?.extension?.backgroundState == "running" && this.dixten(fenetre);
      if (!pret) continue;
      await new Promise(r => setTimeout(r, 1000));
      if (!this.dixten(fenetre).allume) this.dixten(fenetre).changer();
      Services.prefs.setBoolPref("kumo.10ten.allume", true);
      return;
    }
    this.attente = false;
  },

  demarrer() {
    if (this.pret) return;
    this.pret = true;
    const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
    this.feuilles = ["themes", "kumo", "pages", "dialogues", "leger"].map(n => sss.preloadSheet(Services.io.newURI(`chrome://kumo/content/${n}.css`), sss.AUTHOR_SHEET));
    this.mode();
    Services.prefs.addObserver("kumo.mode", () => this.mode());
    for (const n of ["kumo.theme", "kumo.chat"]) Services.prefs.addObserver(n, () => this.dock());
    this.defilement();
    // Firefox attache ses panneaux à ses boutons d'origine, invisibles ici : on les attache aux nôtres.
    const { PanelMultiView } = ChromeUtils.importESModule("moz-src:///browser/components/customizableui/PanelMultiView.sys.mjs");
    const ouvrir = PanelMultiView.openPopup;
    PanelMultiView.openPopup = function (panneau, ancre, ...suite) {
      const d = ancre?.ownerDocument, cache = d?.documentURI == FENETRE && ancre.closest("#nav-bar");
      if (!cache) return ouvrir.call(this, panneau, ancre, ...suite);
      return ouvrir.call(this, panneau, d.getElementById("k-points"), { position: "bottomright topright", triggerEvent: suite[0]?.triggerEvent });
    };
    Services.prefs.addObserver("kumo.theme", () => this.defilement());
    // Le nom Kumo à la place de Firefox dans tous les textes.
    this.nommer();
    Services.obs.addObserver(this, "chrome-document-global-created");
    Services.obs.addObserver(this, "browser-delayed-startup-finished");
    ChromeUtils.registerWindowActor("Kumo", {
      child: { esModuleURI: "resource://kumo/KumoChild.sys.mjs", events: { DOMDocElementInserted: {}, DOMContentLoaded: {}, pageshow: {}, scroll: { capture: true, mozSystemGroup: true, passive: true } } },
      parent: { esModuleURI: "resource://kumo/KumoParent.sys.mjs" },
      matches: ["http://*/*", "https://*/*"],
      messageManagerGroups: ["browsers"],
      safeForUntrustedWebProcess: true, // demandé par les Firefox récents, sinon ignoré sans rien dire
    });
    ChromeUtils.registerWindowActor("KumoVideo", {
      child: { esModuleURI: "resource://kumo/KumoVideoChild.sys.mjs", events: { pageshow: {}, playing: { capture: true, mozSystemGroup: true }, animationstart: { capture: true, mozSystemGroup: true, passive: true } } },
      parent: { esModuleURI: "resource://kumo/KumoVideoParent.sys.mjs" },
      matches: ["http://*/*", "https://*/*"],
      allFrames: true,
      messageManagerGroups: ["browsers"],
      safeForUntrustedWebProcess: true, // demandé par les Firefox récents, sinon ignoré sans rien dire
    });
    // Le lecteur de vidéos protégées ne vient que si on l'a demandé.
    const protegees = () => { const v = Services.prefs.getBoolPref("media.eme.enabled"); for (const n of ["media.gmp-widevinecdm.enabled", "media.gmp-provider.enabled", "media.gmp-manager.updateEnabled"]) if (Services.prefs.getBoolPref(n, false) != v) Services.prefs.setBoolPref(n, v); };
    Services.prefs.addObserver("media.eme.enabled", protegees); protegees();
    Services.obs.addObserver(GARDE, "http-on-modify-request");
    this.sitesLegers();
    Services.prefs.addObserver("kumo.leger", () => this.sitesLegers());
  },
  // Pages d'erreur et accueil privé : elles vivent dans le processus des sites, on leur donne donc les couleurs déjà calculées.
  pagesDuWeb(fenetre) {
    const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService), c = fenetre.getComputedStyle(fenetre.document.documentElement);
    const v = n => c.getPropertyValue("--k-" + n).trim(), sombre = fenetre.matchMedia("(prefers-color-scheme: dark)").matches;
    const chat = `url("chrome://kumo/content/chats/${this.chat()}-${sombre ? "dark" : "light"}.png")`;
    const css = `@-moz-document url-prefix("about:neterror"), url-prefix("about:certerror"), url-prefix("about:httpsonlyerror"), url-prefix("about:blocked"), url-prefix("about:tabcrashed"), url-prefix("about:restartrequired"), url-prefix("about:privatebrowsing") {
      :root, body, html.private { background: linear-gradient(to bottom, color-mix(in srgb, rgb(${v("teinte")}) 20%, ${v("fond")}), ${v("fond")} 60%) fixed !important; color: ${v("encre")} !important; font-family: system-ui, "Hiragino Sans", sans-serif !important;
        --color-accent-primary: ${v("accent")} !important; --link-color: ${v("accent")} !important; --in-content-page-background: transparent !important; --in-content-page-color: ${v("encre")} !important; --text-color: ${v("encre")} !important; --button-border-radius: 20px !important; }
      body { background: none !important; }
      h1, h2, h3, .title-text { font-family: "Newsreader", "Hiragino Mincho ProN", Georgia, serif !important; font-weight: 450 !important; color: ${v("encre")} !important; }
      a { color: ${v("accent")} !important; }
      button, .primary { border-radius: 20px !important; }
      button.primary, moz-button[type="primary"]::part(button) { background: ${v("accent")} !important; color: ${v("fond")} !important; }
      img[src*="illustration"], img[src*="neterror"], .illustration, #errorIllustration, .wordmark, .info-icon { display: none !important; }
      .container, .title, #errorPageContainer, .felt-privacy-container { background-image: none !important; }
      .logo { width: 190px !important; height: 190px !important; background: ${chat} center / contain no-repeat !important; }
      .logo-and-wordmark { justify-content: center !important; margin-bottom: 26px !important; }
      .search-handoff-button, .fake-textbox { border: 0 !important; border-radius: 28px !important; background-color: color-mix(in srgb, ${v("masse")} 62%, ${v("fond")}) !important; color: ${v("encre")} !important; box-shadow: none !important; }
      .info, .promo { background: color-mix(in srgb, ${v("masse")} 45%, ${v("fond")}) !important; color: ${v("encre")} !important; border-radius: 26px !important; outline: 0 !important; border: 0 !important; }
      .info-border, .info > * { background: none !important; border: 0 !important; } .promo { display: none !important; }
    }
    @-moz-document url-prefix("about:neterror"), url-prefix("about:certerror"), url-prefix("about:httpsonlyerror"), url-prefix("about:blocked"), url-prefix("about:tabcrashed") {
      body::before { content: "" !important; display: block !important; width: 170px; height: 170px; margin: 0 auto 14px !important; background: ${chat} center / contain no-repeat; }
      body { display: flex !important; flex-direction: column !important; align-items: center !important; justify-content: center !important; min-height: 100vh !important; box-sizing: border-box !important; text-align: center !important; }
      .container, #errorPageContainer, main { margin-block: 0 !important; padding-block: 0 !important; min-height: 0 !important; height: auto !important; }
      body > * { max-width: 620px !important; margin-inline: auto !important; padding-inline: 20px !important; }
    }`;
    const uri = Services.io.newURI("data:text/css;charset=utf-8," + encodeURIComponent(css));
    if (this.feuilleWeb?.spec == uri.spec) return;
    if (this.feuilleWeb) sss.unregisterSheet(this.feuilleWeb, sss.USER_SHEET);
    sss.loadAndRegisterSheet(uri, sss.USER_SHEET);
    this.feuilleWeb = uri;
  },
  // Firefox range ses textes par paquet : le sien, et un par langue installée en extension. On glisse le nom Kumo en tête de chacun.
  nommer() {
    const r = L10nRegistry.getInstance(), { Langpack } = ChromeUtils.importESModule("resource://gre/modules/Extension.sys.mjs");
    for (const paquet of ["app", ...(this.nomme ? Langpack.activeLangpackIds ?? [] : [])]) {
      const nom = paquet == "app" ? "kumo" : "kumo-" + paquet;
      if (r.hasSource(nom)) r.removeSources([nom]);
      r.registerSources([new L10nFileSource(nom, paquet, ["fr", "en-US", "ja-JP-mac"], "resource://kumo/l10n/{locale}/")]);
    }
  },
  // Sur iPad, le flou des sites coûte plus que tout le reste de la page.
  sitesLegers() {
    const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService), uri = Services.io.newURI("data:text/css," + encodeURIComponent('@-moz-document url-prefix("http") { *, ::before, ::after { backdrop-filter: none !important; } }'));
    const oui = Services.prefs.getBoolPref("kumo.leger", false), la = sss.sheetRegistered(uri, sss.USER_SHEET);
    if (oui && !la) sss.loadAndRegisterSheet(uri, sss.USER_SHEET); else if (!oui && la) sss.unregisterSheet(uri, sss.USER_SHEET);
  },
  // Clair, sombre ou comme le Mac : pour la barre et pour les sites.
  mode() {
    const m = Services.prefs.getCharPref("kumo.mode", "auto");
    if (m == "auto") Services.prefs.clearUserPref("ui.systemUsesDarkTheme");
    else Services.prefs.setIntPref("ui.systemUsesDarkTheme", m == "sombre" ? 1 : 0);
  },
  observe(sujet, theme) {
    if (theme == "browser-delayed-startup-finished") {
      const { AboutNewTab } = ChromeUtils.importESModule("resource:///modules/AboutNewTab.sys.mjs");
      if (AboutNewTab.newTabURL != ACCUEIL) AboutNewTab.newTabURL = ACCUEIL;
      this.allumerDixten(sujet).catch(Cu.reportError);
      if (!this.nomme) { this.nomme = true; this.nommer(); if (L10nRegistry.getInstance().getSourceNames().some(n => n.startsWith("kumo-"))) Services.obs.notifyObservers(null, "intl:app-locales-changed"); }
      if (!this.webPret) {
        this.webPret = true;
        const refaire = () => { const w = Services.wm.getMostRecentWindow("navigator:browser"); if (w) w.setTimeout(() => this.pagesDuWeb(w), 250); };
        for (const n of ["kumo.theme", "kumo.chat", "kumo.mode", "kumo.sombre"]) Services.prefs.addObserver(n, refaire);
        sujet.requestIdleCallback(refaire, { timeout: 4000 });
      }
      if (!this.repris) { this.repris = true; ChromeUtils.importESModule("resource://kumo/moteur.sys.mjs").Moteur.arriver(sujet).catch(Cu.reportError); }
      if (!this.docke) { this.docke = true; try { this.dock(); } catch (e) { Cu.reportError(e); } }
      return;
    }
    sujet.addEventListener("DOMContentLoaded", () => {
      if (INTERNES.test(sujet.location.href)) {
        for (const i of [0, 2]) sujet.windowUtils.addSheet(this.feuilles[i], sujet.windowUtils.AUTHOR_SHEET);
      }
      if (DIALOGUES.test(sujet.location.href)) {
        for (const i of [0, 3]) sujet.windowUtils.addSheet(this.feuilles[i], sujet.windowUtils.AUTHOR_SHEET);
      }
      if (sujet.location.href != FENETRE) return;
      try {
        for (const i of [0, 1, 4]) sujet.windowUtils.addSheet(this.feuilles[i], sujet.windowUtils.AUTHOR_SHEET);
        Services.scriptloader.loadSubScript("chrome://kumo/content/barre.js", sujet);
      } catch (e) {
        Cu.reportError("kumo : " + e + "\n" + e.stack);
      }
    }, { once: true });
  },
};
