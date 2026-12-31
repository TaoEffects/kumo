"""Fluidité et réaction sur l'iPad, par le tunnel de ipad.sh. essai-ipad.py [image.png]"""
import sys,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="""const att=ms=>new Promise(r=>setTimeout(r,ms)),id=x=>document.getElementById(x);
const mes=async(f,vu,d=700)=>{const t=[];let go=true,rep=-1;const t0=performance.now();const b=x=>{t.push(x);if(rep<0&&vu())rep=performance.now()-t0;if(go)requestAnimationFrame(b)};f();requestAnimationFrame(b);await att(d);go=false;const e=t.slice(1).map((x,i)=>x-t[i]).sort((a,b)=>a-b);return [Math.round(rep),t.length,Math.round(e[e.length>>1]||0),Math.round(e.at(-1)||0)]};"""
def serie(k,nom):
    r=k.js(W+"""const o={};window.focus();gBrowser.selectedBrowser.focus();await att(600);const u=id('urlbar'),T=i=>gBrowser.tabs[i];
    for(let i=0;i<3;i++){const p=async(n,f,v,d)=>{(o[n]??=[]).push(await mes(f,v,d));await att(250)};
     await p('changer d’onglet',()=>gBrowser.selectedTab=T(1+i%2),()=>T(1+i%2).selected);await p('ouvrir recherche',()=>kumo.chercher(),()=>u.hasAttribute('k-ouvert'));await p('fermer recherche',()=>gBrowser.selectedBrowser.focus(),()=>!u.hasAttribute('k-ouvert')||u.hasAttribute('k-ferme'));
     await p('menu',()=>kumo.ouvrirMenu(),()=>['open','showing'].includes(id('k-menu-points')?.state));id('k-menu-points').hidePopup();await att(300);
     await p('nouvel onglet',()=>BrowserCommands.openTab(),()=>gBrowser.tabs.length==4,1200);await p('fermer onglet',()=>gBrowser.removeCurrentTab({animate:true}),()=>gBrowser.tabs.length==3||gBrowser.selectedTab!=T(3));await att(500)}
    return o""")
    print("==",nom,"[réaction ms, images, médiane ms, pire ms] x3")
    print(r) if isinstance(r,str) else [print("  ",a,b) for a,b in r.items()]
if __name__=="__main__":
  with Kumo(2928,rejoindre=True) as k:
    if "pages" in sys.argv: k.js(W+"window.moveTo(0,0);window.resizeTo(screen.availWidth,screen.availHeight);for(const x of ['https://www.mozilla.org/','https://ja.wikipedia.org/wiki/月'])gBrowser.addTrustedTab(x);await att(15000)")
    v=sys.argv[1]; k.js(W+f"Services.prefs.setBoolPref('kumo.leger',{'true' if v=='legere' else 'false'});await att(2500)")
    serie(k,v)
    print(k.js(W+"Services.prefs.clearUserPref('kumo.leger');const p=await ChromeUtils.requestProcInfo();return ['mémoire Mo',Math.round(p.memory/1048576),...p.children.map(c=>c.type+' '+Math.round(c.memory/1048576))].join(', ')"))
