// Dans toutes les pages, cadres compris. Deux choses seulement : repérer une vidéo, et arrêter les animations d'attente oubliées.
const ATTENTE = /skeleton|shimmer|sweep|placeholder|ghost/i;
export class KumoVideoChild extends JSWindowActorChild {
  handleEvent({ type, target, animationName }) {
    // Une vraie vidéo (ou un son) se lance : la barre peut proposer de l'attraper. Les petites boucles muettes ne comptent pas.
    if (type == "playing") {
      if (target.duration > 5 && !(target.muted && target.loop)) this.sendAsyncMessage("video");
      return;
    }
    if (type == "pageshow") {
      if (this.browsingContext.parent || !Services.prefs.getBoolPref("kumo.leger", false)) return;
      for (const t of [900, 3500, 9000]) this.contentWindow.setTimeout(() => this.contentWindow?.requestIdleCallback(() => this.defondre(), { timeout: 1500 }), t);
      return;
    }
    // Des sites laissent tourner leurs animations d'attente derrière les images déjà arrivées, parfois cent à la fois.
    if (!ATTENTE.test(animationName) || this.prevu) return;
    this.prevu = true;
    this.contentWindow.setTimeout(() => {
      this.prevu = false;
      for (const a of this.document.getAnimations()) if (ATTENTE.test(a.animationName)) a.cancel();
    }, Services.prefs.getBoolPref("kumo.leger", false) ? 1500 : 3000);
  }
  // Un fondu sur un grand bloc fait redessiner tout le bloc à chaque image : sur un iPad, 10 images par seconde au lieu de 49.
  // Les petits masques (icônes) restent.
  defondre() {
    const d = this.document, w = this.contentWindow;
    if (!w || d.hidden) return;
    let n = 0;
    for (const e of d.querySelectorAll("div, section, ul, main, header, article, nav, figure")) {
      if (++n > 4000) break;
      if (e.clientWidth < 320 || e.clientHeight < 100) continue;
      if (/^(linear|radial)-gradient/.test(w.getComputedStyle(e).maskImage)) e.style.setProperty("mask", "none", "important");
    }
  }
}
