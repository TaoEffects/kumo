"""Téléchargement ordinaire : visible dans la barre, avance, finit, s'annule. Sert lui-même un fichier lent."""
import sys,json,threading,time,tempfile,http.server; sys.path.insert(0,sys.path[0]); from pilote import Kumo
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        s.send_response(200); s.send_header("Content-Type","application/octet-stream"); s.send_header("Content-Disposition","attachment; filename=nuage.bin"); s.send_header("Content-Length","2000000"); s.end_headers()
        try:
            for _ in range(20): s.wfile.write(b"x"*100000); time.sleep(.12)
        except OSError: pass
    def log_message(s,*a): pass
srv=http.server.ThreadingHTTPServer(("127.0.0.1",0),H); threading.Thread(target=srv.serve_forever,daemon=True).start(); U=f"http://127.0.0.1:{srv.server_port}/nuage"
W="const att=ms=>new Promise(r=>setTimeout(r,ms)),id=x=>document.getElementById(x),B=id('k-attraper'),L=()=>[...document.querySelectorAll('#k-menu-attraper .k-ligne')];"
D=tempfile.mkdtemp()
with Kumo(2885,app=sys.argv[1] if len(sys.argv)>1 else "Kumo-essai",prefs={"browser.download.folderList":2,"browser.download.dir":D}) as k:
    def d(n,c): print(n,json.dumps(k.js(W+c),ensure_ascii=False),flush=True)
    d("au repos, liste vide :","kumo.ouvrirAttraper();await att(400);const t=[...document.querySelectorAll('#k-menu-attraper .k-carte > *')].map(x=>x.textContent);id('k-menu-attraper').hidePopup();await att(300);return t")
    d("pendant :",f"gBrowser.selectedBrowser.focus();gBrowser.selectedTab=gBrowser.addTrustedTab('{U}');const v=[];for(let i=0;i<9;i++){{await att(250);v.push([B.hasAttribute('actif'),B.style.getPropertyValue('--part').slice(0,4)])}}return v")
    d("liste :","kumo.ouvrirAttraper();await att(400);return L().map(l=>l.textContent)")
    d("fini :","await att(2200);const t=L().map(l=>l.textContent);id('k-menu-attraper').hidePopup();await att(500);return [t,B.hasAttribute('actif'),B.hasAttribute('actif')]")
    d("annuler :",f"gBrowser.selectedTab=gBrowser.addTrustedTab('{U}');await att(900);kumo.ouvrirAttraper();await att(300);L().find(l=>l.matches('[actif]')).lastElementChild.click();await att(900);const t=L().map(l=>l.textContent);id('k-menu-attraper').hidePopup();await att(400);return [t,B.hasAttribute('actif'),(await IOUtils.getChildren('{D}')).map(x=>PathUtils.filename(x))]")
    d("autres panneaux ouverts, erreurs :","return [[...document.querySelectorAll('panel')].filter(p=>p.state=='open').map(p=>p.id),Services.console.getMessageArray().map(m=>m.message).filter(m=>/kumo/.test(m)&&/rror/.test(m)).slice(0,4)]")
