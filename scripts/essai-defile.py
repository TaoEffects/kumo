"""Défilement continu d'une page : images par seconde vues par la page. essai-defile.py App|ipad port adresse…"""
import sys,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
ip=sys.argv[1]=="ipad"
with (Kumo(2928,rejoindre=True) if ip else Kumo(int(sys.argv[2]),app=sys.argv[1])) as k:
    for u in sys.argv[3:]:
        r=k.js(W+"""const t0=performance.now();const t=gBrowser.addTrustedTab(args[0]);gBrowser.selectedTab=t;await att(600);for(let i=0;i<120&&t.hasAttribute('busy');i++)await att(100);const charge=Math.round(performance.now()-t0);await att(3500);
        const m=t.linkedBrowser.messageManager;const p=new Promise(r=>m.addMessageListener('mes',e=>r(e.data)));
        m.loadFrameScript('data:,'+encodeURIComponent(`{const w=content,t=[];const t0=w.performance.now();const g=x=>{t.push(x);w.scrollBy({top:14,behavior:'instant'});w.performance.now()-t0<4000?w.requestAnimationFrame(g):(()=>{const e=t.slice(1).map((v,i)=>v-t[i]).sort((a,b)=>a-b);sendAsyncMessage('mes',{parSeconde:Math.round(t.length/4),mediane:Math.round(e[e.length>>1]*10)/10,lentes:e.filter(v=>v>34).length,pire:Math.round(e.at(-1)||0),animations:w.document.getAnimations().filter(a=>a.playState=='running').length,y:Math.round(w.scrollY)})})()};w.requestAnimationFrame(g)}`),false);
        const x=await Promise.race([p,att(9000)]);gBrowser.removeTab(t);return {charge,...(x??{rien:1})}""",u)
        print(u[8:40],json.dumps(r),flush=True)
