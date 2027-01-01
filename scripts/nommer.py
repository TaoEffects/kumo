"""Remplace le nom Firefox par Kumo dans tous les textes affichés d'une app. nommer.py Chemin.app
Recopie, dans les langues de Kumo, chaque fichier de textes qui parle de Firefox, avec le nom changé. Les vrais services de Mozilla
(Relay, Monitor…), les licences et l'identité envoyée aux sites ne changent pas."""
import sys,re,os,subprocess,tempfile,glob,plistlib
A=sys.argv[1]; R=A+"/Contents/Resources"; L=("fr","en-US","ja-JP-mac"); n=0
SERVICES=r"(?! ?(?:Relay|Monitor|Sync|Focus|VPN|Suggest))"
def changer(t):
    t=re.sub(r"Mozilla Firefox"+SERVICES,"Kumo",t); return re.sub(r"(?<![\w/.-])(?:Firefox|Nightly)(?![\w/-])"+SERVICES,"Kumo",t)
for z in [R+"/omni.ja",R+"/browser/omni.ja",*glob.glob(R+"/distribution/extensions/langpack-*.xpi")]:
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(["unzip","-qo",z,*[f"*localization/{l}/*" for l in L],"-d",d],capture_output=True)
        for f in glob.glob(d+"/**/*.ftl",recursive=True):
            m=re.search(r"localization/([^/]+)/(.+)$",f)
            if not m or m[2].startswith("branding/"): continue
            t=open(f,encoding="utf8").read(); u="\n".join(l if l.startswith("#") else changer(l) for l in t.split("\n"))
            if u!=t:
                c=f"{R}/kumo/content/l10n/{m[1]}/{m[2]}"; os.makedirs(os.path.dirname(c),exist_ok=True); open(c,"w",encoding="utf8").write(u); n+=1
# Demandes de macOS (caméra, dossiers…) et fiche de l'app
U={"NSBluetoothAlwaysUsageDescription":"Pour se connecter à un site avec les clés d'un iPhone.","NSCameraUsageDescription":"Seuls les sites autorisés pourront utiliser la caméra.","NSMicrophoneUsageDescription":"Seuls les sites autorisés pourront utiliser le micro.","NSAppleEventsUsageDescription":"Kumo communique avec d'autres apps seulement sur demande."}
for p in glob.glob(A+"/Contents/**/Info.plist",recursive=True):
    with open(p,"rb") as f: d=plistlib.load(f)
    o=dict(d)
    if p==A+"/Contents/Info.plist": d["NSBluetoothAlwaysUsageDescription"]=U["NSBluetoothAlwaysUsageDescription"]
    for k,v in d.items():
        if k.endswith("UsageDescription"): d[k]=U.get(k) or ("Seuls les sites autorisés pourront connaître la position." if "Location" in k else "Kumo ouvre et enregistre des fichiers seulement sur demande.")
        elif k in ("CFBundleName","CFBundleDisplayName","CFBundleGetInfoString","CFBundleSpokenName","NSHumanReadableCopyright") and isinstance(v,str): d[k]=re.sub(r"Firefox A8X|Firefox ?ESR|Firefox|Nightly","Kumo",v)
    if d!=o:
        with open(p,"wb") as f: plistlib.dump(d,f)
print(n,"fichiers de textes renommés")
