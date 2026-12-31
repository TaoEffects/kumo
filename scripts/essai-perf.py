"""Processeur au repos et mémoire : essai-perf.py Kumo-essai|Nu [prefs json]"""
import sys,json,time,subprocess,re; sys.path.insert(0,sys.path[0]); from pilote import Kumo
app=sys.argv[1]; port=2890+(app=="Nu"); prefs=json.loads(sys.argv[2]) if len(sys.argv)>2 and sys.argv[2][0]=='{' else {}
def pids(): return subprocess.run(["pgrep","-f",f"profil-essai/{port}|-parentPid {k.p.pid}"],capture_output=True,text=True).stdout.split()
def arbre():
    o=subprocess.run(["ps","-axo","pid=,ppid=,time=,comm="],capture_output=True,text=True).stdout.splitlines(); r={}
    for l in o:
        a=l.split(None,3)
        if int(a[0])==k.p.pid or int(a[1])==k.p.pid: r[int(a[0])]=(a[2],a[3].split("/")[-1])
    return r
def sec(t): 
    m,s=t.rsplit(":",1); h=m.split(":"); return sum(int(x)*60**(i+1) for i,x in enumerate(reversed(h)))+float(s)
def cpu(nom,d=7):
    a=arbre(); t=time.time(); time.sleep(d); b=arbre(); dt=time.time()-t
    q=sorted(((sec(b[p][0])-sec(a[p][0]))/dt*100,b[p][1]) for p in b if p in a)[::-1][:4]; print("   ",", ".join(f"{n} {c:.0f}" for c,n in q))
    print(f"  {nom}: {sum(sec(b[p][0])-sec(a[p][0]) for p in b if p in a)/dt*100:.1f} % d'un cœur",flush=True)
def mem(nom):
    p=arbre(); o=subprocess.run(["footprint",*sum([["-p",str(x)] for x in p],[])],capture_output=True,text=True).stdout
    m=re.findall(r"Total footprint: ([\d.]+) (\w+)|phys_footprint: ([\d.]+) (\w+)",o); t=re.search(r"TOTAL.*|Summary Footprint: ([\d.]+ \w+)",o)
    print(f"  {nom}: {re.findall(r'(?:Total|Summary)[^\n]*?([0-9.]+ [KMG]B)',o)[-1:] or o[-200:]}, {len(p)} processus",flush=True)
t=time.time()
with Kumo(port,app=app,prefs=prefs,neuf='garder' not in sys.argv) as k:
    print(app,"piloté en %.1f s"%(time.time()-t)); W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
    k.js(W+"window.resizeTo(1280,800);Cc['@mozilla.org/widget/macdocksupport;1'].getService(Ci.nsIMacDockSupport).activateApplication(true);window.focus();await att(9000)")
    cpu("accueil, curseur qui clignote"); 
    k.js(W+"gBrowser.selectedTab=gBrowser.addTrustedTab('https://ja.wikipedia.org/wiki/月');await att(4500);gBrowser.selectedBrowser.focus()"); cpu("page tranquille"); mem("mémoire")
    print("  démarrage:",k.js("const s=Services.startup.getStartupInfo();return Math.round(s.firstPaint-s.process)+' ms avant la première image'"))
