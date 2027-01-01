"""ecouter.py app dossier-neuf secondes [pref=val…] : ouvre le moteur Firefox avec un profil neuf et note chaque serveur contacté (par un relais local).
ecouter.py --relais port secondes : le relais seul, pour un iPad dont les connexions sont ramenées ici."""
import sys,os,socket,threading,time,subprocess,collections
seul=sys.argv[1]=="--relais"; dur=int(sys.argv[3]); vus=[]; t0=time.time()
if not seul: app,prof=sys.argv[1],os.path.abspath(sys.argv[2]); assert "Application Support" not in prof; os.makedirs(prof,exist_ok=True)
def tuyau(a,b):
    try:
        while (d:=a.recv(65536)): b.sendall(d)
    except OSError: pass
    for x in (a,b):
        try: x.shutdown(2)
        except OSError: pass
def client(c):
    try:
        d=b""
        while b"\r\n\r\n" not in d:
            x=c.recv(65536)
            if not x: return
            d+=x
        l=d.split(b"\r\n")[0].decode(); m,u,_=l.split(" ",2); h=u if m=="CONNECT" else u.split("/")[2]; vus.append((round(time.time()-t0),m,u if m!="CONNECT" else h)); n,_,p=h.partition(":")
        s=socket.create_connection((n,int(p or 80)),10)
        if m=="CONNECT": c.sendall(b"HTTP/1.1 200 OK\r\n\r\n")
        else: s.sendall(d)
        threading.Thread(target=tuyau,args=(s,c),daemon=True).start(); tuyau(c,s)
    except Exception: pass
L=socket.create_server(("127.0.0.1",int(sys.argv[2]) if seul else 0)); P=L.getsockname()[1]
def ecoute():
    while True: threading.Thread(target=client,args=(L.accept()[0],),daemon=True).start()
threading.Thread(target=ecoute,daemon=True).start()
if seul: time.sleep(dur)
else:
    pr={"network.proxy.type":1,"network.proxy.http":'"127.0.0.1"',"network.proxy.http_port":P,"network.proxy.ssl":'"127.0.0.1"',"network.proxy.ssl_port":P,"network.proxy.no_proxies_on":'""',"network.http.http3.enable":"false"}
    pr.update(x.split("=",1) for x in sys.argv[4:])
    open(prof+"/user.js","w").write("".join(f'user_pref("{k}", {v});\n' for k,v in pr.items()))
    p=subprocess.Popen([app+"/Contents/MacOS/firefox","--profile",prof,"--no-remote"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL); time.sleep(dur); p.terminate(); p.wait()
c=collections.OrderedDict()
for t,m,u in vus: c.setdefault(u[:110],[]).append(t)
for u,t in c.items(): print(f"{u:75} x{len(t)} à {t[:6]} s",flush=True)
print(len(vus),"connexions,",len({u.split('/')[2] if '/' in u else u for _,_,u in vus}),"serveurs")
