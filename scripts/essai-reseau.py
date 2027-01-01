"""Qui Kumo contacte-t-il tout seul ? Passe par un petit relais local qui note les noms de sites, jamais le contenu. essai-reseau.py App port secondes"""
import sys,socket,threading,collections,time,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
vus=collections.Counter(); t0=time.time(); quand={}
def relais(c):
    try:
        t=c.recv(65536)
        l=t.split(b"\r\n")[0].decode("latin1").split(); h=l[1]
        if l[0]!="CONNECT": h=h.split("/")[2]
        h=h if ":" in h else h+":80"; vus[h]+=1; quand.setdefault(h,round(time.time()-t0))
        a,p=h.rsplit(":",1); s=socket.create_connection((a,int(p)),8)
        if l[0]=="CONNECT": c.sendall(b"HTTP/1.1 200 OK\r\n\r\n")
        else: s.sendall(t)
        def f(x,y):
            try:
                while (d:=x.recv(65536)): y.sendall(d)
            except OSError: pass
            for z in (x,y):
                try: z.shutdown(2)
                except OSError: pass
        threading.Thread(target=f,args=(c,s),daemon=True).start(); f(s,c)
    except Exception: pass
    finally: c.close()
srv=socket.create_server(("127.0.0.1",0)); P=srv.getsockname()[1]
def ecoute():
    while 1: c,_=srv.accept(); threading.Thread(target=relais,args=(c,),daemon=True).start()
threading.Thread(target=ecoute,daemon=True).start()
# Sans pilote : le pilotage coupe lui-même des connexions et fausserait le relevé.
import subprocess,os,shutil
R=os.path.dirname(sys.path[0]); D=f"{R}/profil-essai/reseau-{sys.argv[2]}"; shutil.rmtree(D,ignore_errors=True); os.makedirs(D)
with open(D+"/user.js","w") as f:
    for k,v in {"network.proxy.type":1,"network.proxy.http":"127.0.0.1","network.proxy.http_port":P,"network.proxy.ssl":"127.0.0.1","network.proxy.ssl_port":P,"network.proxy.no_proxies_on":""}.items(): f.write(f"user_pref({json.dumps(k)}, {json.dumps(v)});\n")
q=subprocess.Popen([f"{R}/app/{sys.argv[1]}.app/Contents/MacOS/firefox","--profile",D,"--no-remote"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
time.sleep(float(sys.argv[3])); q.terminate(); q.wait(); print(sys.argv[1])
for h,n in vus.most_common(): print(f"{n:4} {quand[h]:4}s  {h}")
