// Dans chaque page web, à part de ses propres scripts : une vidéo qui se lance, le lien survolé, et les animations d'attente oubliées (comme côté Firefox).
(() => {
  const dire = m => webkit.messageHandlers.page.postMessage(m), ATTENTE = /skeleton|shimmer|sweep|placeholder|ghost/i; let prevu = false, lien = "";
  addEventListener("playing", ({ target: t }) => { if (t.duration > 5 && !(t.muted && t.loop)) dire({ video: 1 }); }, true);
  addEventListener("animationstart", e => { if (!ATTENTE.test(e.animationName) || prevu) return; prevu = true; setTimeout(() => { prevu = false; for (const a of document.getAnimations()) if (ATTENTE.test(a.animationName)) a.cancel(); }, 3000); }, true);
  // La page a bougé : la barre reprend sa teinte, une fois le défilement fini.
  let bouge; if (top == self) for (const n of ["scroll", "pageshow"]) addEventListener(n, () => { clearTimeout(bouge); bouge = setTimeout(() => dire({ bouge: 1 }), 450); }, { capture: n == "pageshow", passive: true });
  // « Page sous la barre » : le même verre que côté Firefox, posé dans la page, hors de portée de ses styles.
  let verre; globalThis.kumoVerre = (oui, sombre) => { if (top != self) return; verre?.remove(); verre = null; if (!oui) return; verre = document.createElement("kumo-verre"); const r = verre.attachShadow({ mode: "closed" }); r.innerHTML = `<style>:host{all:initial;position:fixed!important;inset:8px 8px auto!important;height:58px!important;border-radius:29px!important;pointer-events:none!important;z-index:2147483647!important;backdrop-filter:blur(22px) saturate(1.6) brightness(${sombre ? .5 : 1.12})!important;-webkit-backdrop-filter:blur(22px) saturate(1.6) brightness(${sombre ? .5 : 1.12})!important}</style>`; document.documentElement.append(verre); };
  // Pavé tactile : la barre de défilement se pose sur la page, à la couleur du thème, et s'efface. Au survol elle s'élargit, et on peut la tirer.
  if (top == self && globalThis.kumoAscenseur) {
    const c = kumoAscenseur, h = document.createElement("kumo-ascenseur"), r = h.attachShadow({ mode: "closed" }), d = () => document.scrollingElement ?? document.documentElement; let fin, tire = null, pose = false;
    r.innerHTML = `<style>:host{all:initial;position:fixed!important;inset:0 0 0 auto!important;width:15px!important;z-index:2147483646!important;pointer-events:none!important;opacity:0;transition:opacity .25s}:host([la]){opacity:1;pointer-events:auto!important;transition-duration:.05s}:host([large]){background:rgb(${c} / .1)}i{position:absolute;right:2px;top:0;width:7px;border-radius:6px;background:rgb(${c} / .8);transition:width .15s}:host([large]) i{width:10px}@media print{:host{display:none}}</style><i></i>`;
    const i = r.querySelector("i"), placer = () => { const e = d(), H = innerHeight, T = e.scrollHeight; if (T <= H + 1) { h.removeAttribute("la"); return false; } const l = Math.max(32, (H - 4) * H / T); i.style.height = l + "px"; i.style.transform = `translateY(${2 + (H - 4 - l) * Math.min(1, Math.max(0, e.scrollTop / (T - H)))}px)`; return true; };
    const montrer = () => { if (!pose) { pose = true; document.documentElement.append(h); } if (!placer()) return; h.setAttribute("la", ""); clearTimeout(fin); fin = setTimeout(() => { if (!tire && !h.hasAttribute("large")) h.removeAttribute("la"); }, 700); };
    addEventListener("scroll", e => { if (e.target == document) montrer(); }, { capture: true, passive: true }); addEventListener("resize", placer);
    h.addEventListener("mouseenter", () => h.setAttribute("large", "")); h.addEventListener("mouseleave", () => { if (!tire) { h.removeAttribute("large"); montrer(); } });
    h.addEventListener("pointerdown", e => { e.preventDefault(); e.stopPropagation(); const b = i.getBoundingClientRect(), E = d(), k = (E.scrollHeight - innerHeight) / (innerHeight - 4 - b.height); if (e.clientY < b.top || e.clientY > b.bottom) E.scrollTo({ top: (e.clientY - b.height / 2) * k, behavior: "instant" }); tire = { y: e.clientY, t: E.scrollTop, k }; h.setPointerCapture(e.pointerId); });
    h.addEventListener("pointermove", e => { if (tire) d().scrollTo({ top: tire.t + (e.clientY - tire.y) * tire.k, behavior: "instant" }); }); h.addEventListener("pointerup", () => { tire = null; montrer(); });
  }
  const survol = u => { if (u != lien) dire({ survol: lien = u }); };
  addEventListener("mouseover", e => survol(e.composedPath().find(n => n.localName == "a" && n.href)?.href?.toString() ?? ""), { capture: true, passive: true });
  document.addEventListener("mouseleave", () => survol("")); addEventListener("pagehide", () => survol(""));
})();
