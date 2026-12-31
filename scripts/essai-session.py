"""Ferme la fenêtre, vérifie que tout s'arrête, puis que les onglets reviennent. essai-serveur.py doit tourner."""
import sys,time,subprocess; sys.path.insert(0,sys.path[0]); from pilote import Kumo
P={"remote.prefs.recommended":False,"browser.preonboarding.enabled":False}
W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
def fini(k,quoi):
    t=time.time()
    while k.p.poll() is None and time.time()-t<12: time.sleep(.1)
    r=subprocess.run(["pgrep","-f","profil-essai/2880"],capture_output=True,text=True).stdout.split()
    print(quoi,"-> arrêté en %.1f s"%(time.time()-t) if k.p.poll() is not None else "-> TOURNE ENCORE",", processus restants:",len(r),flush=True)
k=Kumo(2880,garder=True,prefs=P)
print(k.js(W+"for(const x of ['A','B','C'])gBrowser.addTrustedTab('http://anime.localhost:8941/'+x);await att(1800);gBrowser.selectedTab=gBrowser.tabs[2];await att(600);return [...gBrowser.tabs].map(t=>t.label)"))
subprocess.run(["osascript","-e",f'tell application "System Events" to tell (first process whose unix id is {k.p.pid}) to click button 1 of window 1'],capture_output=True)
fini(k,"bouton rouge")
k=Kumo(2880,neuf=False,garder=True,prefs=P)
print("retour",k.js(W+"await att(1500);return [[...gBrowser.tabs].map(t=>t.label+(t.selected?' (ouvert)':'')),document.querySelectorAll('notification-message').length+' bandeau']"))
try: k.js("setTimeout(()=>BrowserCommands.tryToCloseWindow(),200);return 1"); k.s.close()
except Exception as e: print(e)
fini(k,"cmd maj W")
