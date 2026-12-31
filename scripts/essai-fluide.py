"""Suit chaque élément image par image et signale les sauts : un déplacement bien plus grand que ceux d'avant et d'après."""
import sys; sys.path.insert(0,sys.path[0]); from pilote import Kumo
J=r"""const att=ms=>new Promise(r=>setTimeout(r,ms)), id=x=>document.getElementById(x);
Cc['@mozilla.org/widget/macdocksupport;1'].getService(Ci.nsIMacDockSupport).activateApplication(true);window.focus();gBrowser.selectedBrowser.focus();await att(700);
const vis=(e)=>{const r=e.getBoundingClientRect(),c=parseFloat((e.style.clipPath.match(/0px ([\d.]+)px|0 ([\d.]+)px/)||[]).slice(1).find(x=>x)||0);return r.width?[r.left,r.right-c,r.bottom]:null};
const suivis=()=>{const o={lentille:vis(id('k-lentille'))};for(const t of gBrowser.tabs)if(!t.closing){o['onglet '+t.linkedPanel]=vis(t);const q=vis(t.querySelector('.tab-label'));o['titre '+t.linkedPanel]=[q[0],0,q[2]]}const u=id('urlbar');if(u.hasAttribute('k-ouvert'))o.verre=vis(u.querySelector('.urlbar-background'));return o};
const res=[];
const mes=async(nom,f,duree=1100)=>{const im=[],t=[];let go=true;const b=x=>{setTimeout(()=>{if(go){im.push(suivis());t.push(x)}},0);if(go)requestAnimationFrame(b)};im.push(suivis());t.push(performance.now());f();requestAnimationFrame(b);await att(duree);go=false;
 const sauts=[];for(const c of new Set(im.flatMap(Object.keys))){for(let k=0;k<3;k++){let pv=0;const p=im.map(i=>i[c]?.[k]);for(let i=1;i<p.length;i++){if(p[i]===undefined||p[i-1]===undefined)continue;const dt=Math.max(t[i]-t[i-1],2),v=(p[i]-p[i-1])/dt;const d=Math.abs(p[i]-p[i-1]);if(d>3&&Math.abs(v-pv)*dt>3&&Math.abs(v)>Math.abs(pv)*2.2+.35*dt/4)sauts.push(c+' '+'gdb'[k]+' '+d.toFixed(1)+'px à '+Math.round(t[i]-t[0])+'ms');pv=v}}}
 const dts=t.slice(2).map((x,i)=>x-t[i+1]).sort((a,b)=>a-b);let fin=0;for(let i=1;i<im.length;i++)if(JSON.stringify(im[i])!=JSON.stringify(im[i-1]))fin=t[i]-t[0];
 res.push([nom,'posé à '+Math.round(fin)+' ms','pire image '+Math.round(dts.at(-1))+' ms',sauts.slice(0,6)])};
const T=i=>gBrowser.tabs[i];
await mes('onglet 1→3',()=>gBrowser.selectedTab=T(3)); await mes('onglet 3→0',()=>gBrowser.selectedTab=T(0)); await mes('0→2 puis 1 en vol',async()=>{gBrowser.selectedTab=T(2);await att(90);gBrowser.selectedTab=T(1)});
await mes('ouvrir recherche',()=>kumo.chercher()); await mes('fermer recherche',()=>gBrowser.selectedBrowser.focus());
await mes('taper (liste)',async()=>{kumo.chercher();await att(500);gURLBar.inputField.setUserInput('wiki')},1700); await mes('fermer avec liste',()=>{gURLBar.handleRevert();gURLBar.view.close();gBrowser.selectedBrowser.focus()});
await mes('nouvel onglet',()=>BrowserCommands.openTab()); gBrowser.selectedBrowser.focus(); await att(400);
await mes('fermer onglet',()=>gBrowser.removeCurrentTab({animate:true}));
gBrowser.selectedTab=T(1);await att(700); await mes('0→2 puis 1 en vol, encore',async()=>{gBrowser.selectedTab=T(2);await att(90);gBrowser.selectedTab=T(1)});
return res"""
with Kumo(2860, rejoindre=True) as k:
    r=k.js(J); print(r) if isinstance(r,str) else [print(*x) for x in r]
