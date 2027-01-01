// Les pubs de YouTube arrivent dans la même réponse que la vidéo : aucune règle d'adresse ne peut les bloquer. On les retire de la réponse.
(() => {
  if (!/(^|\.)youtube(-nocookie)?\.com$/.test(location.hostname)) return;
  const CLES = ["adPlacements", "adSlots", "playerAds", "adBreakHeartbeatParams"];
  const nettoyer = o => { if (o && typeof o == "object") for (const x of [o, o.playerResponse, ...(Array.isArray(o) ? o.map(e => e?.playerResponse) : [])]) if (x && typeof x == "object") for (const c of CLES) if (c in x) delete x[c]; return o; };
  const lire = JSON.parse; JSON.parse = function () { return nettoyer(lire.apply(this, arguments)); };
  const rep = Response.prototype.json; Response.prototype.json = function () { return rep.apply(this, arguments).then(nettoyer); };
  let init; Object.defineProperty(window, "ytInitialPlayerResponse", { configurable: true, get: () => init, set: v => { init = nettoyer(v); } });
  const css = document.createElement("style"); css.textContent = "ytd-ad-slot-renderer, ytd-in-feed-ad-layout-renderer, #masthead-ad, ytd-promoted-sparkles-web-renderer, ytd-statement-banner-renderer, .ytp-ad-overlay-container, ytd-engagement-panel-section-list-renderer[target-id=engagement-panel-ads], ytd-rich-item-renderer:has(ytd-ad-slot-renderer) { display: none !important; }";
  (document.head ?? document.documentElement)?.append(css);
  addEventListener("DOMContentLoaded", () => document.head.append(css));
  // S'il en passe une quand même, on la saute dès que le site le permet.
  setInterval(() => document.querySelector(".ytp-skip-ad-button, .ytp-ad-skip-button-modern, .ytp-ad-skip-button")?.click(), 700);
})();
