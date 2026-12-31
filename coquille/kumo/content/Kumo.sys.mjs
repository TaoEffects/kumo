// Point de départ : pose la feuille de style et la barre dans chaque fenêtre.
const FENETRE = "chrome://browser/content/browser.xhtml";
const ACCUEIL = "chrome://kumo/content/accueil.html";

const DIALOGUES = /^chrome:\/\/(global\/content\/(commonDialog|selectDialog|appPicker)|mozapps\/content\/downloads\/|browser\/content\/(preferences\/dialogs|sanitize|places\/bookmarkProperties))/;
const INTERNES = /^(about:(preferences|addons|downloads)|chrome:\/\/browser\/content\/places\/places\.xhtml)/;
const DIXTEN = "{59812185-ea92-4cca-8ab7-cfcacee81281}";

// Chaque ciel a son chat ; kumo.chat permet d'en choisir un autre.
export const CHATS = { ambre: "A4", sauge: "B3", violette: "B4", nuit: "B2" };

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
    L10nRegistry.getInstance().registerSources([new L10nFileSource("kumo", "app", ["fr", "en-US", "ja-JP-mac"], "resource://kumo/l10n/{locale}/")]);
    Services.obs.addObserver(this, "chrome-document-global-created");
    Services.obs.addObserver(this, "browser-delayed-startup-finished");
    ChromeUtils.registerWindowActor("Kumo", {
      child: { esModuleURI: "resource://kumo/KumoChild.sys.mjs", events: { DOMDocElementInserted: {}, DOMContentLoaded: {}, pageshow: {}, playing: { capture: true, mozSystemGroup: true }, scroll: { capture: true, mozSystemGroup: true, passive: true } } },
      parent: { esModuleURI: "resource://kumo/KumoParent.sys.mjs" },
      matches: ["http://*/*", "https://*/*"],
      allFrames: true,
      messageManagerGroups: ["browsers"],
    });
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
