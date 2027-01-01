"""Mémoire et processeur : profil déjà rodé, trois pages ouvertes puis repos. essai-poids.py App|ipad port [repos]"""
import sys,json,time; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
ip=sys.argv[1]=="ipad"; repos=int(sys.argv[3]) if len(sys.argv)>3 else 8
with (Kumo(2928,rejoindre=True) if ip else Kumo(int(sys.argv[2]),app=sys.argv[1],neuf=False)) as k:
    r=k.js(W+"""const o={};const st=Services.startup.getStartupInfo();o.fenetre=st.firstPaint-st.process;for(const u of ['https://fr.wikipedia.org/wiki/Chat','https://miaou.garden/']){const t0=performance.now();const t=gBrowser.addTrustedTab(u);gBrowser.selectedTab=t;await att(300);for(let i=0;i<200&&t.hasAttribute('busy');i++)await att(50);o[u.slice(8,20)]=Math.round(performance.now()-t0)}
    await att(args[0]*1000);const a=await ChromeUtils.requestProcInfo();await att(5000);const b=await ChromeUtils.requestProcInfo();const c=(x,y)=>Math.round((y.cpuTime-x.cpuTime)/5e7)/1;
    const l=[['parent',b.memory,c(a,b)],...b.children.map(y=>{const x=a.children.find(z=>z.pid==y.pid);return [y.type,y.memory,x?c(x,y):0]})];o.total=Math.round(l.reduce((s,x)=>s+x[1],0)/1048576);o.cpu=l.reduce((s,x)=>s+x[2],0);o.detail=l.sort((x,y)=>y[1]-x[1]).map(x=>x[0]+' '+Math.round(x[1]/1048576)).join(', ');return o""",repos)
    print(json.dumps(r,ensure_ascii=False))
