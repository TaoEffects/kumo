// Dans la page : les textes à traduire, puis leur remplacement. Rien n'est retiré : revenir en arrière remet chaque texte d'origine.
(() => {
  const SANS = "script,style,noscript,code,pre,kbd,samp,textarea,input,select,svg,math,[translate=no],.notranslate,[contenteditable]:not([contenteditable=false])"; let l = [], avant = [];
  globalThis.kumoTextes = () => {
    l = []; const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, n => n.data.trim().length > 1 && /\p{L}/u.test(n.data) && !n.parentElement?.closest(SANS) ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT);
    while (w.nextNode() && l.length < 6000) l.push(w.currentNode); const h = innerHeight, r = document.createRange(), haut = n => { r.selectNodeContents(n); const b = r.getBoundingClientRect(); return b.height ? (b.bottom < 0 ? 1e6 - b.top : b.top) : 2e6; };
    l = l.map(n => [haut(n), n]).sort((a, b) => a[0] - b[0]).map(x => x[1]); avant = l.map(n => n.data); void h; // d'abord ce qu'on a sous les yeux
    return { langue: document.documentElement.lang, textes: avant.map(t => t.trim().replace(/\s+/g, " ")) };
  };
  globalThis.kumoPoser = p => { for (const [i, t] of p) { const n = l[i], a = avant[i]; if (n?.isConnected && n.data == a) n.data = a.match(/^\s*/)[0] + t + a.match(/\s*$/)[0]; } };
  globalThis.kumoRendre = () => { l.forEach((n, i) => { if (n.isConnected) n.data = avant[i]; }); l = []; avant = []; };
})();
