"""Actions au hasard sur les onglets, avec contrôle de la barre après chacune. essai-serveur.py doit tourner."""
import sys,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
graine=int(sys.argv[1]) if len(sys.argv)>1 else 1; large=int(sys.argv[2]) if len(sys.argv)>2 else 1280
J=r"""const [graine,large]=args; const att=ms=>new Promise(r=>setTimeout(r,ms)), id=x=>document.getElementById(x);
let s=graine; const h=n=>{s=(s*1103515245+12345)&0x7fffffff;return s%n};
window.resizeTo(large,800);window.moveTo(graine%2?20:1200,graine%2?60:620);Cc['@mozilla.org/widget/macdocksupport;1'].getService(Ci.nsIMacDockSupport).activateApplication(true);window.focus();await att(900);
const sites=['anime','boutique','forum','jeux'],T=()=>gBrowser.visibleTabs,rapport=[],vus={};
const act={ouvrir:()=>gBrowser.addTrustedTab(`http://${sites[h(4)]}.localhost:8941/${'Page '+h(60)}${h(3)?'':' avec un titre vraiment très long pour voir'}`,{inBackground:h(2)==0}),
 lien:()=>gBrowser.addTab(`http://${sites[h(4)]}.localhost:8941/Lien ${h(60)}`,{triggeringPrincipal:Services.scriptSecurityManager.getSystemPrincipal(),relatedToCurrent:true,inBackground:true}),
 plus:()=>BrowserCommands.openTab(),fermer:()=>T().length>2&&gBrowser.removeTab(T()[h(T().length)],{animate:true}),fermerIci:()=>T().length>2&&gBrowser.removeCurrentTab({animate:true}),
 aller:()=>gBrowser.selectedTab=T()[h(T().length)],suivant:()=>gBrowser.tabContainer.advanceSelectedTab(1,true),bouger:()=>gBrowser.moveTabTo(T()[h(T().length)],{tabIndex:h(T().length)}),
 epingler:()=>{const t=T()[h(T().length)];t.pinned?gBrowser.unpinTab(t):gBrowser.pinnedTabCount<3&&gBrowser.pinTab(t)},naviguer:()=>gBrowser.selectedBrowser.fixupAndLoadURIString(`http://${sites[h(4)]}.localhost:8941/Nav ${h(60)}`,{triggeringPrincipal:Services.scriptSecurityManager.getSystemPrincipal()}),
 rouvrir:()=>{try{SessionWindowUI.undoCloseTab(window)}catch{}},chercher:()=>kumo.chercher(),quitter:()=>gBrowser.selectedBrowser.focus(),ranger:()=>kumo.trier(),taille:()=>window.resizeTo(large-h(400),800)};
const noms=Object.keys(act);
const controle=(etape)=>{const b=id('tabbrowser-tabs').getBoundingClientRect(),v=T().filter(t=>!t.closing&&!t.hasAttribute('k-cache')),l=id('k-lentille').getBoundingClientRect(),o=gBrowser.selectedTab.getBoundingClientRect(),e=[];
 if(gBrowser.selectedTab.hasAttribute('k-cache')||!o.width)e.push('onglet ouvert caché');
 if(Math.abs(l.left-o.left)>1.5||Math.abs(l.width-Math.max(o.width,46))>1.5)e.push(`bulle décalée ${Math.round(l.left-o.left)}/${Math.round(l.width-o.width)}`);
 if(o.right>b.right+2||o.left<b.left-2)e.push('onglet ouvert hors de la barre');
 const r=v.map(t=>t.getBoundingClientRect()).sort((a,c)=>a.left-c.left);for(let i=1;i<r.length;i++)if(r[i].left<r[i-1].right-1){e.push('onglets qui se chevauchent');break}
 if(v.some(t=>t.style.translate||t.style.clipPath))e.push('mouvement pas fini');if(document.querySelector('[k-part]:not([closing])'))e.push('fantôme');
 const s1=v.filter(t=>!t.pinned&&t.getBoundingClientRect().width<60);if(s1.length)e.push('onglet écrasé');
 const u=id('urlbar'),d=u.contains(document.activeElement);if(u.hasAttribute('k-ouvert')&&!u.hasAttribute('k-ferme')!=d)e.push('recherche ouverte='+u.hasAttribute('k-ouvert')+' curseur='+d);
 for(const x of e){const c=x.replace(/[-\d]+/g,'#');(vus[c]??=[]).push(etape+' ['+x+'] '+v.length+'/'+T().length+' onglets')}};
const fin=performance.now()+34000;let n=0,avant=[];
while(performance.now()<fin){const k=noms[h(noms.length)];avant.push(k);if(avant.length>3)avant.shift();try{act[k]()}catch(x){(vus['exception']??=[]).push(k+' '+x)}n++;if(h(3)==0)continue;await att(820);controle(n+' après '+avant.join('>'))}
return {actions:n,vivant:document.hasFocus(),onglets:gBrowser.tabs.length,problemes:Object.fromEntries(Object.entries(vus).map(([k,v])=>[k+' ×'+v.length,v.slice(0,3)])),erreurs:Services.console.getMessageArray().map(m=>m.message).filter(m=>/kumo\//.test(m)&&/rror/.test(m)).slice(0,3)}"""
with Kumo(2870+graine) as k:
    k.cmd("WebDriver:SetTimeouts",{"script":50000}); print(json.dumps(k.js(J,graine,large),ensure_ascii=False,indent=1))
