// Lettres qui se posent : le curseur glisse et le texte neuf apparaît derrière lui, comme dans Word.
// Le vrai champ reste un champ normal (saisie japonaise, sélection, copier-coller) : on ne dessine que le curseur et un voile.
"use strict";
globalThis.plume = function (champ, hote = champ.parentNode) {
  const HTML = "http://www.w3.org/1999/xhtml", doc = champ.ownerDocument, fen = doc.defaultView;
  const actif = () => Services.prefs.getBoolPref("kumo.plume", true) && !Services.prefs.getBoolPref("kumo.leger", false) && !fen.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const curseur = doc.createElementNS(HTML, "i");
  curseur.className = "k-curseur";
  hote.append(curseur);
  const regle = doc.createElementNS(HTML, "canvas").getContext("2d");
  let x = 0, v = 0, but = 0, voile = false, image = 0, avant = 0, avantTexte = champ.value, vu = false;

  const ou = n => {
    const s = fen.getComputedStyle(champ);
    regle.font = `${s.fontStyle} ${s.fontWeight} ${s.fontSize} ${s.fontFamily}`;
    return parseFloat(s.paddingLeft) + regle.measureText(champ.value.slice(0, n)).width - champ.scrollLeft;
  };
  // Le voile ne couvre que les lettres neuves : son bord part de la fin de l'ancien texte et ne recule jamais.
  // Une lettre déjà posée ne pâlit donc plus quand on tape la suivante.
  const FONDU = 11;
  let bord = 0, vb = 0, fin = 0;
  function dessiner() {
    const c = champ.getBoundingClientRect(), h = hote.getBoundingClientRect();
    curseur.style.transform = `translate(${c.left - h.left + x}px, ${c.top - h.top + c.height / 2}px)`;
    champ.style.maskImage = voile ? `linear-gradient(to right, #000 ${bord}px, transparent ${bord + FONDU}px)` : "";
  }
  function pas(t) {
    const dt = avant ? Math.min((t - avant) / 1000, 0.016) : 1 / 120;
    avant = t;
    for (let r = dt; r > 0; r -= 0.004) { const h = Math.min(r, 0.004); v += (900 * (but - x) - 58 * v) * h; x += v * h; if (voile) { vb += (620 * (fin - bord) - 46 * vb) * h; bord += Math.max(0, vb * h); } }
    if (voile && fin - bord < 0.5) voile = false; // tout est découvert : l'enlever ne change rien à l'image
    const fini = !voile && Math.abs(but - x) < 0.15 && Math.abs(v) < 4;
    if (fini) { x = but; v = 0; }
    dessiner();
    image = fini ? 0 : fen.requestAnimationFrame(pas);
  }
  // Une animation sans fin ferait redessiner l'écran 260 fois par seconde : ici, seulement pendant les fondus.
  let minuteur = 0;
  function cligner() {
    fen.clearInterval(minuteur);
    curseur.classList.remove("cligne", "creux"); // plein tout de suite quand on écrit
    let n = 0;
    minuteur = fen.setInterval(() => {
      curseur.classList.add("cligne");
      curseur.classList.toggle("creux", n % 2 == 0);
      if (++n >= 24) fen.clearInterval(minuteur); // après une douzaine de secondes, il reste allumé
    }, 540);
  }
  function maj(ecrit = false) {
    const la = actif() && doc.hasFocus() && champ.matches(":focus") && champ.selectionStart == champ.selectionEnd;
    champ.toggleAttribute("k-plume", actif());
    curseur.toggleAttribute("vu", !!la);
    const texte = champ.value;
    if (!la) { fen.clearInterval(minuteur); voile = false; vu = false; champ.style.maskImage = ""; avantTexte = texte; return; }
    but = Math.min(ou(champ.selectionEnd), champ.clientWidth - 1);
    // Texte ajouté à la fin : il se découvre derrière le curseur. Ailleurs, le curseur glisse seulement.
    const ajoute = ecrit && champ.selectionEnd == texte.length && texte.length > avantTexte.length && texte.startsWith(avantTexte);
    if (ajoute && but > 0) {
      const depart = ou(avantTexte.length);
      if (!voile) { bord = depart; vb = 0; }
      fin = ou(texte.length) + 1;
      voile = true;
      dessiner(); // la lettre neuve est voilée avant d'avoir été vue
    } else if (texte != avantTexte || champ.selectionEnd != texte.length) voile = false;
    avantTexte = texte;
    if (!vu) { cligner(); vu = true; x = but; v = 0; voile = false; dessiner(); return; }
    cligner();
    if (!image) { avant = 0; image = fen.requestAnimationFrame(pas); }
  }
  champ.addEventListener("input", () => maj(true));
  const bientot = () => fen.setTimeout(maj, 0);
  for (const e of ["keydown", "keyup", "mousedown", "mouseup", "focus", "blur", "select", "scroll", "compositionupdate", "compositionend"]) champ.addEventListener(e, bientot);
  for (const e of ["focus", "blur"]) fen.addEventListener(e, bientot);
  doc.addEventListener("selectionchange", () => { if (champ.matches(":focus")) maj(); });
  // La fenêtre change de taille : le curseur suit tout de suite.
  new fen.ResizeObserver(() => { if (vu) { but = x = ou(champ.selectionEnd); v = 0; dessiner(); } }).observe(champ);
  maj();
  return { maj };
};
