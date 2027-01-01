#!/bin/sh
# Temps avant la première fenêtre. essai-lancement.sh App.app profil [nb]  (profil d'essai seulement)
A="$1"; P="$2"
for i in $(seq 1 ${3:-4}); do
  /usr/bin/python3 - "$A" "$P" <<'E2'
import subprocess,sys,time,re,os
a,p=sys.argv[1:3]; os.makedirs(p,exist_ok=True); t=time.time()
q=subprocess.Popen([a+"/Contents/MacOS/firefox","--profile",p,"--no-remote","--marionette"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,env={**os.environ,"MOZ_CRASHREPORTER_DISABLE":"1","MOZ_REMOTE_ALLOW_SYSTEM_ACCESS":"1"})
sys.path.insert(0,"scripts"); import socket,json
def lire(s):
    n=b""
    while (c:=s.recv(1))!=b":": n+=c
    d=b""
    while len(d)<int(n): d+=s.recv(int(n)-len(d))
    return json.loads(d)
while 1:
    try: s=socket.create_connection(("127.0.0.1",2828)); break
    except OSError: time.sleep(.02)
    if time.time()-t>40: print("trop long"); q.kill(); sys.exit()
lire(s); n=[0]
def c(nom,ar):
    n[0]+=1; m=json.dumps([0,n[0],nom,ar]); s.sendall(f"{len(m.encode())}:{m}".encode()); return lire(s)[3]
c("WebDriver:NewSession",{}); c("Marionette:SetContext",{"value":"chrome"})
r=c("WebDriver:ExecuteScript",{"script":"const s=Services.startup.getStartupInfo(),o={};for(const k in s)if(s[k]?.getTime&&s.process)o[k]=s[k]-s.process;return JSON.stringify(o)","args":[],"sandbox":"system"})["value"]
o=json.loads(r); print({k:round(o[k]) for k in ("main","selectProfile","afterProfileLocked","createTopLevelWindow","firstPaint","delayedStartupFinished","sessionRestored") if k in o},flush=True)
c("Marionette:Quit",{"flags":["eForceQuit"]}); q.wait()
E2
done
