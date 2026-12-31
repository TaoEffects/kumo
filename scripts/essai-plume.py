"""Chaque lettre tapée ne doit que s'éclaircir : on suit son opacité image par image, sur l'accueil et dans la barre."""
import sys,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
J=r"""const [barre,rythme]=args;const att=ms=>new Promise(r=>setTimeout(r,ms));const w=barre?window:gBrowser.selectedBrowser.contentWindow,d=w.document;
if(barre){kumo.chercher();await att(500);gURLBar.value='';}
const c=barre?gURLBar.inputField:d.querySelector('input'),u=c.parentNode.querySelector('.k-curseur');c.focus();await att(300);
const x=d.createElementNS('http://www.w3.org/1999/xhtml','canvas').getContext('2d'),s=w.getComputedStyle(c);x.font=`${s.fontWeight} ${s.fontSize} ${s.fontFamily}`;const pg=parseFloat(s.paddingLeft);
const L=[];let go=true,recul=[],pas=0,avant=null,images=0,opCurseur=1;
const f=()=>{images++;const m=c.style.maskImage.match(/([\d.]+)px, .*?([\d.]+)px\)$/),v=c.value;for(let i=0;i<v.length;i++){const p=pg+x.measureText(v.slice(0,i+1)).width-2-c.scrollLeft,o=m?Math.max(0,Math.min(1,(m[2]-p)/(m[2]-m[1]))):1;if(L[i]!==undefined&&o<L[i]-.02)recul.push(v[i]+i+' '+L[i].toFixed(2)+'→'+o.toFixed(2));L[i]=o}
 const t=new w.DOMMatrix(u.style.transform).e;if(avant!==null)pas=Math.max(pas,Math.abs(t-avant));avant=t;opCurseur=Math.min(opCurseur,+w.getComputedStyle(u).opacity);if(go)w.requestAnimationFrame(f)};
const T=Cc['@mozilla.org/text-input-processor;1'].createInstance(Ci.nsITextInputProcessor);T.beginInputTransactionForTests(w);w.requestAnimationFrame(f);
for(const l of 'petit nuage du soir'){const e=new w.KeyboardEvent('',{key:l});T.keydown(e);T.keyup(e);await att(rythme)}const n=c.value;await att(500);go=false;
const r={texte:n,images,lettresQuiPalissent:recul.length,exemples:recul.slice(0,4),plusGrandPasDuCurseur:+pas.toFixed(1),curseurLePlusPale:+opCurseur.toFixed(2),voileFini:!c.style.maskImage};c.value='';if(barre){gURLBar.view.close();gBrowser.selectedBrowser.focus()}return r"""
with Kumo(2864) as k:
    k.js("window.resizeTo(1100,700);Cc['@mozilla.org/widget/macdocksupport;1'].getService(Ci.nsIMacDockSupport).activateApplication(true);window.focus();await new Promise(r=>setTimeout(r,1500))")
    for n,b,t in (("accueil, frappe normale",False,95),("accueil, frappe rapide",False,35),("barre, frappe normale",True,95)): print(n,json.dumps(k.js(J,b,t),ensure_ascii=False),flush=True)
