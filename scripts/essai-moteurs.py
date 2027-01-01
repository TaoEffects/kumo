"""Aller-retour entre les deux moteurs, avec de fausses affaires. essai-moteurs.py dossier-de-partage (jamais le vrai)"""
import sys,os,json,subprocess; sys.path.insert(0,sys.path[0]); from pilote import Kumo
D=os.path.abspath(sys.argv[1]); assert "Application Support" not in D
SAF="app/Kumo-leger-mac.app/Contents/MacOS/Kumo"; env={**os.environ,"KUMO_PARTAGE":D}; W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
def safari(*a): return subprocess.run([SAF,*a,"-plein","NO"],env=env,capture_output=True,text=True,timeout=40).stdout.strip()
def voir(t):
    print("==",t)
    for f in sorted(os.listdir(D)): p=os.path.join(D,f); print("  ",f,oct(os.stat(p).st_mode&0o777),os.path.getsize(p))
print(safari("--laisser","https://example.com/","https://example.org/a")); voir("laissé par Safari")
LIRE=W+"""await att(3500); const {PlacesUtils:P}=ChromeUtils.importESModule("resource://gre/modules/PlacesUtils.sys.mjs");
const c=Services.cookies.cookies.filter(c=>c.name=="essai").map(c=>[c.host,c.value,c.isSecure,c.isHttpOnly,c.sameSite,new Date(c.expiry).getFullYear()]);
const r=Object.fromEntries(['mode','chat'].map(k=>[k,Services.prefs.getCharPref('kumo.'+k,'')]).concat(['minuscules','plusSuit','rangement'].map(k=>[k,Services.prefs.getBoolPref('kumo.'+k)]))); return {reglages:r,onglets:gBrowser.tabs.map(t=>[t.linkedBrowser.currentURI.spec,t.label]),cookies:c,favori:!!await P.bookmarks.fetch({url:"https://favori.test/"}),visite:!!await P.history.fetch("https://visite.test/")}"""
with Kumo(2971,prefs={"kumo.partage":D}) as k:
    print("Firefox a repris :",json.dumps(k.js(LIRE),ensure_ascii=False)); voir("après reprise")
    k.js(W+"""Services.cookies.add(".autre.test","/","retour","v2",true,true,false,Date.now()+864e7,{},Ci.nsICookie.SAMESITE_STRICT,Ci.nsICookie.SCHEME_HTTPS);
    Services.prefs.setCharPref("kumo.theme","sauge"); Services.prefs.setCharPref("kumo.chat","B3"); Services.prefs.setCharPref("kumo.mode","sombre"); Services.prefs.setBoolPref("kumo.minuscules",true); Services.prefs.setBoolPref("kumo.rangement",false); await ChromeUtils.importESModule("resource://kumo/moteur.sys.mjs").Moteur.partir(window,false); return 1""")
voir("laissé par Firefox"); print("Safari a repris :\n"+safari("--reprendre")); voir("à la fin")
