"""Petit pilote Marionette : lance Kumo dans un profil d'essai, exécute du JS, prend des images."""
import atexit, base64, json, os, shutil, signal, socket, subprocess, sys, time
signal.signal(signal.SIGTERM, lambda *a: sys.exit('arrêté : trop long'))
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
class Kumo:
    def __init__(self, port=2838, neuf=True, prefs=None, rejoindre=False, garder=False, app="Kumo-essai"):
        """rejoindre : pilote une fenêtre déjà lancée ; garder : la laisse ouverte à la fin."""
        self.garder = garder or rejoindre; self.p = None
        if not rejoindre:
            self.profil = f"{R}/profil-essai/{port}"
            if neuf: shutil.rmtree(self.profil, ignore_errors=True)
            os.makedirs(self.profil, exist_ok=True)
            with open(self.profil + "/user.js", "w") as f:
                for k, v in {"marionette.port": port, **(prefs or {})}.items(): f.write(f"user_pref({json.dumps(k)}, {json.dumps(v)});\n")
            j = open(self.profil + ".log", "w")
            self.p = subprocess.Popen([f"{R}/app/{app}.app/Contents/MacOS/firefox", "--profile", self.profil, "--no-remote", "--marionette", "--remote-allow-system-access"], stdout=j, stderr=j, start_new_session=True, env={**os.environ, "MOZ_REMOTE_ALLOW_SYSTEM_ACCESS": "1"})
            if not garder: atexit.register(lambda: self.p.poll() is None and self.p.kill())
        for _ in range(150):
            try: self.s = socket.create_connection(("127.0.0.1", port), 40); break
            except OSError: time.sleep(.2)
        else: raise SystemExit("Kumo ne répond pas")
        self.n = 0; self._lire(); self.cmd("WebDriver:NewSession", {}); self.cmd("Marionette:SetContext", {"value": "chrome"})
        self.cmd("WebDriver:SetTimeouts", {"script": 30000})
    def _lire(self):
        b = b""
        while not b.endswith(b":"): b += self.s.recv(1)
        n = int(b[:-1]); d = b""
        while len(d) < n: d += self.s.recv(n - len(d))
        return json.loads(d)
    def cmd(self, nom, args):
        self.n += 1; m = json.dumps([0, self.n, nom, args]).encode(); self.s.sendall(str(len(m)).encode() + b":" + m)
        r = self._lire()
        if r[2]: raise RuntimeError(r[2].get("message", "") + "\n" + r[2].get("stacktrace", "")[:600])
        return r[3]
    def js(self, code, *a): return self.cmd("WebDriver:ExecuteAsyncScript", {"script": "const fini=arguments[arguments.length-1];const args=[...arguments];(async()=>{" + code + "})().then(fini,e=>fini('ERREUR '+e+' '+e.stack))", "args": list(a), "sandbox": "system", "newSandbox": False})["value"]
    def image(self, nom):
        d = self.cmd("WebDriver:TakeScreenshot", {"full": False, "hash": False}); open(nom, "wb").write(base64.b64decode(d["value"]))
    def __enter__(self): return self
    def __exit__(self, *a): self.fin()
    def fin(self):
        if self.garder:
            self.cmd("WebDriver:DeleteSession", {}); self.s.close(); return
        try: self.cmd("Marionette:Quit", {"flags": ["eForceQuit"]})
        except Exception: pass
        try: self.p.wait(8)
        except Exception: self.p.kill()
