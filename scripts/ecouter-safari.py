"""ecouter-safari.py App.app secondes [adresse] : ouvre le moteur Safari sur son accueil (ou une adresse, pour contrôler la mesure) et note chaque connexion, avec nettop.
lsof ne suffit pas : il ne voit pas les connexions que WebKit fait passer par Network.framework. Essai seulement : --page, aucune trace gardée."""
import subprocess,sys,time,os,re,tempfile
A,D=sys.argv[1],int(sys.argv[2]); U=sys.argv[3] if len(sys.argv)>3 else "kumo://pages/accueil.html"; M=A+"/Contents/MacOS/"; B=M+("Kumo-safari" if os.path.exists(M+"Kumo-safari") else "Kumo")
def svc(): return {int(x) for x in subprocess.run(["pgrep","-f","WebKit|SafeBrowsing|/Contents/MacOS/Kumo"],capture_output=True,text=True).stdout.split()}
avant=svc(); p=subprocess.Popen([B,"--page",U,"1",str(D),"-NSTreatUnknownArgumentsAsOpen","NO"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,env={**os.environ,"KUMO_PARTAGE":tempfile.mkdtemp()}); t0=time.time(); vus={}; n=0
while p.poll() is None and time.time()-t0<D+12:
    a=[]; [a.extend(["-p",str(i)]) for i in (svc()-avant)|{p.pid}]
    r=subprocess.run(["nettop","-L","1","-n","-x","-J","bytes_in,bytes_out",*a],capture_output=True,text=True).stdout; n+=1
    for l in r.split("\n"):
        m=re.search(r"(tcp|udp|quic)\S* \S+<->([^,\s]+)",l)
        if m and not re.match(r"\*|127\.|::1|localhost",m[2]): vus.setdefault((m[1],m[2]),round(time.time()-t0))
    time.sleep(.1)
print(f"{U} : {n} relevés, {len(vus)} connexion(s)"); [print("  ",*k,"à",v,"s") for k,v in vus.items()]
