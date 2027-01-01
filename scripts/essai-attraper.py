"""Essaie le téléchargement dans la vraie app. Une partie à la fois, moins d'une minute chacune :
prepare (copie et signe l'app), local, annuler, youtube (deux téléchargements), maj (reprend yt-dlp chez GitHub, 56 Mo)."""
import http.server, json, os, re, shutil, subprocess, sys, threading, time, urllib.parse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from pilote import Kumo, R
APP = f"{R}/app/Kumo-attraper.app"; RES = APP + "/Contents/Resources"; PROFIL = f"{R}/profil-essai/2899"; RECU = PROFIL + "-recu"; FF = f"{R}/telechargements/essais/ffmpeg-complet"  # le ffmpeg complet, pour fabriquer et relire les vidéos d essai
ESSAI = PROFIL + "-source"; PORT = 8950; ICI = f"http://127.0.0.1:{PORT}"
BUNNY = "https://www.youtube.com/watch?v=aqz-KE-bpKQ"  # Big Buck Bunny, Blender Foundation, licence libre, 10 min 35
rates = 0
def dit(quoi, bon, detail=""):
    global rates; rates += not bon; print("ok  " if bon else "RATÉ", quoi, detail, flush=True)
def restes():
    """Programmes encore en vie, et morceaux restés dans le profil ou le dossier reçu."""
    p = subprocess.run(["pgrep", "-fl", "Kumo-attraper.app/Contents/Resources/outils|2899/kumo-attraper"], capture_output=True, text=True).stdout.split("\n")[:-1]
    t = PROFIL + "/kumo-attraper/travail"; return p, os.listdir(t) if os.path.isdir(t) else []
def sonde(f):
    """Codecs, durée, taille, et pochette d'un fichier, lus par ffmpeg."""
    s = subprocess.run([FF, "-hide_banner", "-i", f], capture_output=True, text=True).stderr
    h, m, x = re.search(r"Duration: (\d+):(\d+):([\d.]+)", s).groups()
    return {"video": re.findall(r"Video: (\w+)[^\n]*?(\d{3,4}x\d{3,4})[^\n]*", s), "son": re.findall(r"Audio: (\w+)", s), "duree": int(h)*3600 + int(m)*60 + float(x), "pochette": "attached pic" in s, "titre": (re.search(r"title\s*: (.*)", s) or [0, None])[1], "Mo": round(os.path.getsize(f)/1e6, 1)}
def lisible(f):
    """Parcourt tout le fichier, puis décode le début, le milieu et la fin : aucune erreur attendue."""
    d = sonde(f)["duree"]
    for a in [["-i", f, "-c", "copy"]] + [["-ss", str(x), "-t", "6", "-i", f] for x in (0, d / 2, max(d - 6, 0))]:
        r = subprocess.run([FF, "-v", "error", *a, "-f", "null", "-"], capture_output=True, text=True)
        if r.returncode or r.stderr.strip(): return False
    return True

class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        if s.path == "/muet":  # une page qui n'en finit pas : un octet par seconde
            s.send_response(200); s.send_header("Content-Type", "text/html"); s.end_headers()
            try:
                for _ in range(40): s.wfile.write(b" "); s.wfile.flush(); time.sleep(1)
            except OSError: pass
            return
        nom = urllib.parse.unquote(s.path[1:].split("?")[0]); f = f"{ESSAI}/{nom.replace('lent-', '')}"
        if nom in ("404", "403"): s.send_response(int(nom)); s.end_headers(); return
        page = {"rien": "<h1>juste du texte</h1>", "page": "<title>Une page</title><video src='/petit.mp4'></video>"}.get(nom)
        if nom == "direct.m3u8": page = "#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:2\n#EXT-X-MEDIA-SEQUENCE:1\n#EXTINF:2,\nmorceau.ts\n"
        d = page.encode() if page else open(f, "rb").read() if os.path.isfile(f) else None
        if d is None: s.send_response(404); s.end_headers(); return
        s.send_response(200); s.send_header("Content-Type", "application/vnd.apple.mpegurl" if nom.endswith("m3u8") else "text/html" if page else "video/mp4"); s.send_header("Content-Length", str(len(d))); s.end_headers()
        try:
            for i in range(0, len(d), 65536): s.wfile.write(d[i:i+65536]); "lent-" in nom and time.sleep(.15)
        except OSError: pass
    do_HEAD = do_GET
    def log_message(s, *a): pass

M = "const {Attraper}=ChromeUtils.importESModule('resource://kumo/attraper.sys.mjs');"
def ouvrir(**plus):
    shutil.rmtree(RECU, ignore_errors=True); os.makedirs(RECU)
    return Kumo(2899, app="Kumo-attraper", prefs={"browser.download.folderList": 2, "browser.download.dir": RECU, "browser.startup.page": 0, **plus})
def regarder(k, url): t = time.time(); r = k.js(M + "return await Attraper.regarder(args[0])", url); return r, round(time.time() - t, 1)
def lancer(k, url, f): k.js(M + "window.E=[];window.T=Attraper.lancer(args[0],args[1],e=>E.push({...e,quand:Date.now()}));window.F=null;T.fini.then(r=>window.F=r,e=>window.F={erreur:e.message,code:e.code,detail:e.detail});return 1", url, f)
def attendre(k, max=55):
    t = time.time()
    while time.time() - t < max:
        r = k.js("return F")
        if r: break
        time.sleep(.2)
    e = k.js("return E"); return r, e, round(time.time() - t, 1)
def controler(quoi, r, e, t, video, son, duree):
    if not r or "chemin" not in r: return dit(quoi, False, f"{t} s {r}")
    s = sonde(r["chemin"]); parts = [x["part"] for x in e if x["etape"] == "telecharge" and x["part"] is not None]; etapes = list(dict.fromkeys(x["etape"] for x in e))
    debut = {x: round((next(y["quand"] for y in e if y["etape"] == x) - e[0]["quand"]) / 1000, 1) for x in etapes}
    dit(quoi, [v[0] for v in s["video"] if v[0] not in ("mjpeg", "png")] == video and s["son"] == son and abs(s["duree"] - duree) < 2, f"{t} s, {os.path.basename(r['chemin'])}, {s}")
    dit("  progression", parts == sorted(parts) and etapes[0] == "prepare" and etapes[-1] == "fini" and "convertit" in etapes, f"{len(parts)} points, étapes à {debut}")
    dit("  se lit bien", lisible(r["chemin"]))

def prepare():
    subprocess.run(["rm", "-rf", APP]); subprocess.run(["cp", "-Rc", "/Applications/Kumo.app", APP], check=True)
    avant = int(subprocess.check_output(["du", "-sk", APP]).split()[0])
    subprocess.run(["rsync", "-a", "--delete", f"{R}/coquille/kumo/", RES + "/kumo/"], check=True); subprocess.run(["rsync", "-a", "--delete", f"{R}/telechargements/outils/", RES + "/outils/"], check=True)
    t = time.time(); subprocess.run(["codesign", "--force", "--deep", "--sign", "-", APP], check=True, capture_output=True)
    dit("signature", subprocess.run(["codesign", "--verify", "--deep", "--strict", APP], capture_output=True).returncode == 0, f"{time.time()-t:.1f} s ; l'app prend {(int(subprocess.check_output(['du', '-sk', APP]).split()[0]) - avant)/1024:.0f} Mo de plus")
def serveur():
    """Petites vidéos fabriquées sur place, servies en local ; « lent- » devant un nom ralentit l'envoi."""
    os.makedirs(ESSAI, exist_ok=True)
    X = ["-c:v", "libx264", "-preset", "ultrafast", "-pix_fmt", "yuv420p", "-c:a", "aac"]; I = ["-f", "lavfi", "-i", "testsrc2=s=1280x720:r=30"]; S = ["-f", "lavfi", "-i", "sine"]
    for nom, a in {"petit.mp4": [*I, *S, "-t", "12", *X], "日本の猫 été.mp4": [*I, *S, "-t", "5", *X], "gros.mp4": [*I, *S, "-t", "60", "-b:v", "8M", *X], "libre.webm": [*I, *S, "-t", "4", "-c:v", "libvpx-vp9", "-cpu-used", "8", "-deadline", "realtime", "-c:a", "libopus"], "long.m4a": [*S, "-t", "7200", "-c:a", "aac", "-b:a", "64k"]}.items():
        if not os.path.exists(f"{ESSAI}/{nom}"): subprocess.run([FF, "-v", "error", "-y", *a, f"{ESSAI}/{nom}"], check=True)
    threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever, daemon=True).start()
def local():
    serveur()
    k = ouvrir(); dit("prêt", k.js(M + "return Attraper.pret()"))
    r, t = regarder(k, ICI + "/petit.mp4"); dit("regarder un mp4", bool(r) and r["titre"] == "petit", f"{t} s {r}")
    r, t = regarder(k, ICI + "/page"); dit("regarder une page avec une vidéo", bool(r), f"{t} s {r}")
    r, t = regarder(k, ICI + "/rien"); dit("page sans vidéo", r is None, f"{t} s")
    for u in ["file:///etc/passwd", "javascript:alert(1)", "about:config", "n'importe quoi", "--version"]:
        lancer(k, u, "mp4"); a, e, _ = attendre(k); dit("refusée " + u, regarder(k, u)[0] is None and a.get("code") == "adresse" and e[-1]["etape"] == "rate", a.get("erreur"))
    for u in ["", "@BlenderOfficial", "playlist?list=PLa1F2ddGya_-UvuAqHAksYnB0qL9yWDO6", "watch"]:
        lancer(k, "https://www.youtube.com/" + u, "mp4"); a, e, _ = attendre(k); dit("pas une vidéo : youtube.com/" + u, regarder(k, "https://www.youtube.com/" + u)[0] is None and a.get("code") == "liste", a.get("erreur"))
    lancer(k, ICI + "/petit.mp4", "mp4"); controler("mp4 local", *attendre(k), ["h264"], ["aac"], 12)
    lancer(k, ICI + "/petit.mp4", "mp4"); r = attendre(k)[0]; dit("deux fois le même : rien d'écrasé", r and r.get("chemin", "").endswith("petit(1).mp4"), r)
    lancer(k, ICI + "/petit.mp4", "mp3"); controler("mp3 local", *attendre(k), [], ["mp3"], 12)
    lancer(k, ICI + "/%E6%97%A5%E6%9C%AC%E3%81%AE%E7%8C%AB%20%C3%A9t%C3%A9.mp4", "mp4"); r = attendre(k)[0]; dit("titre japonais gardé", bool(r) and "日本の猫" in r.get("chemin", ""), r)
    for u, code in {"/rien": "rien", "/404": "disparue", "/403": "refus", "/direct.m3u8": "direct"}.items():
        lancer(k, ICI + u, "mp4"); r, e, t = attendre(k); dit("échec " + u, r.get("code") == code, f"{t} s {r}")
    lancer(k, "http://127.0.0.1:9/x", "mp4"); r, e, t = attendre(k); dit("site injoignable", r.get("code") == "internet", f"{t} s {r}")
    lancer(k, "http://moi:secret@127.0.0.1:9/x", "mp4"); r = attendre(k)[0]; dit("nom et mot de passe retirés de l'adresse", "secret" not in json.dumps(r))
    lancer(k, ICI + "/libre.webm", "mp4"); controler("VP9 et Opus, rangés en mp4 faute de mieux", *attendre(k), ["vp9"], ["opus"], 4)
    lancer(k, "https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC", "mp4"); r = attendre(k)[0]; dit("site protégé", r.get("code") == "protegee", r)
    k.fin(); dit("dossier reçu", True, sorted(os.listdir(RECU)))
def couper(k, quoi, quand, combien=1):
    """Annule dès que `quand` est vrai, puis vérifie qu'il ne reste ni programme ni morceau."""
    t = time.time()
    while not quand(avant := restes()) and time.time() - t < 30: time.sleep(.02)
    etape = k.js("return E.at(-1)"); t = time.time(); k.js("await T.annuler();return 1"); t = time.time() - t; apres = restes(); r = attendre(k)[0]
    dit(quoi, len(avant[0]) >= combien and len(avant[1]) == 1 and apres == ([], []) and r.get("code") == "annule" and not os.listdir(RECU), f"{t*1000:.0f} ms ; avant : {sorted(x.split()[1].split('/')[-1] for x in avant[0])} à l'étape {etape['etape']} {etape['part']} ; après : {apres}")
def annuler():
    serveur(); k = ouvrir(); etape = lambda: k.js("return E.at(-1)")
    lancer(k, ICI + "/petit.mp4", "mp4"); k.js("await T.annuler();return 1"); dit("annuler tout de suite", attendre(k)[0].get("code") == "annule" and restes() == ([], []))
    lancer(k, ICI + "/lent-gros.mp4", "mp4"); couper(k, "annuler pendant le téléchargement", lambda a: (etape()["part"] or 0) > .02)
    lancer(k, ICI + "/long.m4a", "mp3"); couper(k, "annuler pendant la conversion", lambda a: any("ffmpeg -" in x and "libmp3lame" in x for x in a[0]), 2)
    lancer(k, "https://www.youtube.com/watch?v=aqz-KE-bpKQ", "mp4"); couper(k, "annuler pendant que kumo-js travaille", lambda a: any("kumo-js --script" in x for x in a[0]), 2)
    r, t = regarder(k, ICI + "/muet"); dit("un site qui n'en finit pas : pas plus de 20 s", r is None and t < 20 and restes() == ([], []), f"{t} s")
    lancer(k, ICI + "/long.m4a", "mp3")
    while len(restes()[0]) < 2: time.sleep(.05)
    v = len(restes()[0]); k.fin(); time.sleep(.3); dit("quitter Kumo arrête tout", not restes()[0], f"{v} programmes avant ; dossiers laissés pour le prochain lancement : {len(restes()[1])}")
def youtube():
    k = ouvrir()
    r, t = regarder(k, BUNNY); dit("regarder YouTube", bool(r) and abs(r["duree"] - 635) < 2, f"{t} s {r}")
    if not r: lancer(k, BUNNY, "mp4"); print(attendre(k)[0]); k.fin(); return
    lancer(k, BUNNY, "mp3"); controler("mp3 YouTube", *attendre(k), [], ["mp3"], 635)
    lancer(k, BUNNY, "mp4"); controler("mp4 YouTube", *attendre(k), ["h264"], ["aac"], 635)
    lancer(k, "https://www.youtube.com/watch?v=aaaaaaaaaaa", "mp4"); r, e, t = attendre(k); dit("vidéo qui n'existe pas", r.get("code") == "disparue", f"{t} s {r}")
    dit("rien ne reste", restes() == ([], [])); k.fin()
def maj():
    v = RES + "/outils/VERSIONS.txt"; vrai = open(v).read(); k = ouvrir()
    t = time.time(); r = k.js(M + "return await Attraper.mettreAJour()"); dit("déjà à jour", r["change"] is False, f"{time.time()-t:.1f} s {r}")
    try:  # on fait croire que l'app a un vieux yt-dlp
        open(v, "w").write(re.sub(r"yt-dlp \S+", "yt-dlp 2020.01.01", vrai)); t = time.time()
        k.js(M + "window.F=null;Attraper.mettreAJour().then(r=>window.F=r,e=>window.F={erreur:e.message,detail:e.detail});return 1")
        while not (r := k.js("return F")) and time.time() - t < 50: time.sleep(.5)
        dit("mise à jour", bool(r) and r.get("change") is True, f"{time.time()-t:.1f} s {r}")
        d = [x for x in os.listdir(PROFIL + "/kumo-attraper") if x.startswith("yt-dlp-")]; dit("rangée dans le profil", len(d) == 1, d)
        if d: print("   quarantaine :", subprocess.run(["xattr", "-r", f"{PROFIL}/kumo-attraper/{d[0]}"], capture_output=True, text=True).stdout.count("quarantine"), "fichiers")
        serveur(); lancer(k, ICI + "/petit.mp4", "mp4"); time.sleep(.6); p = restes()[0]; r = attendre(k)[0]; dit("le nouveau sert", bool(r) and "chemin" in r, p[0].split()[1] if p else "")
        r = k.js(M + "return await Attraper.mettreAJour()"); dit("puis plus rien à faire", r["change"] is False, r)
    finally: open(v, "w").write(vrai)
    k.fin()
{"prepare": prepare, "local": local, "annuler": annuler, "youtube": youtube, "maj": maj}[sys.argv[1] if len(sys.argv) > 1 else "local"]()
print("tout va bien" if not rates else f"{rates} raté(s)")
