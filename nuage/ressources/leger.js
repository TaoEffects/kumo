// iPad : ce qui coûte cher pour rien. Flous, animations d'attente oubliées, fondus sur de grands blocs.
(() => {
  const s = document.createElement("style"); s.textContent = "*, ::before, ::after { -webkit-backdrop-filter: none !important; backdrop-filter: none !important; }";
  (document.head ?? document.documentElement)?.append(s);
  const ATTENTE = /skeleton|shimmer|sweep|placeholder|ghost/i; let prevu = false;
  addEventListener("animationstart", e => { if (prevu || !ATTENTE.test(e.animationName)) return; prevu = true; setTimeout(() => { prevu = false; for (const a of document.getAnimations()) if (ATTENTE.test(a.animationName)) a.cancel(); }, 1500); }, true);
  if (window != top) return;
  const defondre = () => { if (document.hidden) return; let n = 0; for (const e of document.querySelectorAll("div, section, ul, main, header, article, nav, figure")) { if (++n > 4000) break; if (e.clientWidth < 320 || e.clientHeight < 100) continue; const c = getComputedStyle(e); if (/^(linear|radial)-gradient/.test(c.maskImage || c.webkitMaskImage)) { e.style.setProperty("mask", "none", "important"); e.style.setProperty("-webkit-mask", "none", "important"); } } };
  addEventListener("pageshow", () => { for (const t of [900, 3500, 9000]) setTimeout(defondre, t); });
})();
