// Essai de transparence. Firefox ne sait pas flouter une page depuis sa propre barre :
// le verre est donc posé dans la page, en contenu anonyme, que le site ne peut ni lire ni modifier.
const MARGE = "data:text/css," + encodeURIComponent("@media screen { :root { padding-top: 74px !important; scroll-padding-top: 74px !important; } }");
const VERRE = `div { position: fixed; inset: 8px 8px auto; height: 58px; border-radius: 29px; pointer-events: none;
  backdrop-filter: blur(22px) saturate(1.6) brightness(1.12); }
  .sombre { backdrop-filter: blur(22px) saturate(1.6) brightness(.5); }`;

export class KumoChild extends JSWindowActorChild {
  handleEvent({ type, target }) {
    // Une vraie vidéo (ou un son) se lance : la barre peut proposer de l'attraper. Les petites boucles muettes ne comptent pas.
    if (type == "playing") {
      if (target.duration > 5 && !(target.muted && target.loop)) this.sendAsyncMessage("video");
      return;
    }
    if (type == "scroll" || type == "pageshow") return this.bouge();
    if (this.browsingContext.parent || !Services.prefs.getBoolPref("kumo.transparence", false)) return;
    type == "DOMDocElementInserted" ? this.marge(true) : this.verre(true);
  }
  // Prévient au plus deux fois par seconde, et seulement pour la page principale.
  bouge() {
    if (this.browsingContext.parent || this.prevu || !Services.prefs.getBoolPref("kumo.lueur", false)) return;
    this.prevu = true;
    this.contentWindow.setTimeout(() => {
      this.prevu = false;
      try { this.sendAsyncMessage("bouge", this.ou()); } catch {} // page déjà quittée
    }, 450);
  }
  ou() {
    const w = this.contentWindow;
    return { x: w.scrollX, y: w.scrollY, l: w.innerWidth };
  }
  receiveMessage({ name, data }) {
    if (name == "ou") return this.ou();
    this.marge(data);
    this.verre(data);
  }
  marge(oui) {
    if (oui == !!this.posee) return;
    this.posee = oui;
    const u = this.contentWindow.windowUtils;
    oui ? u.loadSheetUsingURIString(MARGE, u.USER_SHEET) : u.removeSheetUsingURIString(MARGE, u.USER_SHEET);
  }
  verre(oui) {
    if (oui == !!this.calque) return;
    if (!oui) {
      this.document.removeAnonymousContent(this.calque);
      this.calque = null;
      return;
    }
    this.calque = this.document.insertAnonymousContent();
    const style = this.document.createElement("style"), div = this.document.createElement("div");
    style.textContent = VERRE;
    div.classList.toggle("sombre", Services.prefs.getBoolPref("kumo.sombre", true));
    this.calque.root.append(style, div);
  }
}
