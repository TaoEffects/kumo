"""Transforme des listes anti-pub (format EasyList) en règles que WebKit applique lui-même, sans extension.
filtres.py sortie/   -> pubs-N.json (30 000 règles au plus chacun : la compilation tient dans 2 Go de mémoire)"""
import sys,re,json,os,subprocess
S=sys.argv[1]; os.makedirs(S,exist_ok=True); D=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"telechargements/filtres"); os.makedirs(D,exist_ok=True)
LISTES={"easylist":"https://easylist.to/easylist/easylist.txt","easyprivacy":"https://easylist.to/easylist/easyprivacy.txt","fr":"https://easylist-downloads.adblockplus.org/liste_fr.txt"}
TYPES={"script":"script","image":"image","stylesheet":"style-sheet","font":"font","media":"media","xmlhttprequest":"raw","websocket":"raw","ping":"raw","other":"raw","object":"media","popup":"popup","subdocument":"document"}
bloque,laisse,cache,jamais=[],[],{},{}; generiques=[]; refus=0
def motif(f):
    if f.startswith("/") and f.endswith("/") and len(f)>2: return None # expressions complètes : WebKit en refuse trop
    deb=fin=""
    if f.startswith("||"): deb="^[^:]+:(//)?([^/]+\\.)?"; f=f[2:]
    elif f.startswith("|"): deb="^"; f=f[1:]
    if f.endswith("|"): fin="$"; f=f[:-1]
    o=""
    for c in f.strip("*") if not (deb or fin) else f:
        o+= ".*" if c=="*" else "[^a-zA-Z0-9_.%-]" if c=="^" else "\\"+c if c in ".+?$()[]{}|\\/" and c!="/" else c
    if len(re.sub(r"\.\*|\[.*?\]|\\","",o))<3: return None
    return deb+o+fin
def reseau(l):
    global refus
    ex=l.startswith("@@"); l=l[2:] if ex else l; f,_,op=l.rpartition("$") if re.search(r"\$[\w~,=|.\-*:/]+$",l) else (l,"","")
    t={}; types=[]; sauf=[]
    for o in filter(None,op.split(",")):
        n,_,v=o.partition("=")
        if n in ("third-party","3p"): t["load-type"]=["third-party"]
        elif n in ("~third-party","1p","first-party"): t["load-type"]=["first-party"]
        elif n=="domain":
            oui=["*"+d for d in v.split("|") if d and d[0]!="~" and "*" not in d and "/" not in d]; non=["*"+d[1:] for d in v.split("|") if d[:1]=="~"]
            if oui: t["if-domain"]=oui
            elif non: t["unless-domain"]=non
            else: return
        elif n in TYPES: types.append(n)
        elif n[:1]=="~" and n[1:] in TYPES: sauf.append(n[1:])
        elif n=="match-case": t["url-filter-is-case-sensitive"]=True
        elif n in ("important","all"): pass
        elif n in ("document","elemhide","generichide","ghide","ehide","genericblock","specifichide","shide"):
            if not ex: return
            m=re.match(r"\|\|([\w.-]+)\^?$",f)
            if m and n in ("document",): jamais[m[1]]=1
            return
        else: refus+=1; return
    m=motif(f)
    if not m or not m.isascii(): refus+=1; return
    if sauf: types=[x for x in TYPES if x not in sauf and x!="popup"]
    if types:
        t["resource-type"]=sorted({TYPES[x] for x in types})
        if types==["subdocument"]: t["load-context"]=["child-frame"]
        elif "subdocument" in types: t["resource-type"]=[x for x in t["resource-type"] if x!="document"] or ["raw"]
    else: t["resource-type"]=["script","image","style-sheet","font","media","raw","popup"] if ex else ["script","image","style-sheet","font","media","raw"]
    (laisse if ex else bloque).append({"trigger":{"url-filter":m,**t},"action":{"type":"ignore-previous-rules" if ex else "block"}})
INTERDIT=re.compile(r":(has-text|matches-|upward|xpath|remove|style|-abp|contains|watch|min-text|others|nth-ancestor|if|spath)|\{|^\^|script:|\+js|[^\x20-\x7e]")
def cosmetique(l):
    d,s,sel=re.match(r"(.*?)(#@?#)(.*)$",l).groups()
    if INTERDIT.search(sel) or not sel: return
    dom=[x for x in d.split(",") if x]
    if s=="#@#":
        for x in dom: jamais.setdefault(("s",sel),[]).append("*"+x)
        return
    if not dom or all(x[0]=="~" for x in dom): generiques.append((sel,["*"+x[1:] for x in dom]))
    else: cache.setdefault(tuple(sorted("*"+x for x in dom if x[0]!="~" and "*" not in x)),[]).append(sel)
for n,u in LISTES.items():
    p=f"{D}/{n}.txt"
    if not os.path.exists(p): subprocess.run(["curl","-fsSL","--proto","=https","--max-time","40","-o",p+".part",u],check=True); os.replace(p+".part",p)
    for l in open(p,encoding="utf8",errors="ignore"):
        l=l.strip()
        if not l or l[0] in "![": continue
        if re.search(r"#[@?$%]*#",l):
            if re.search(r"#@?#",l) and not re.search(r"#@?[?$%]#",l): cosmetique(l)
        else: reseau(l)
css=[]; seuls=[]
for sel,non in generiques:
    ex=jamais.get(("s",sel),[])+non
    (seuls.append({"trigger":{"url-filter":".*","unless-domain":sorted(set(ex))},"action":{"type":"css-display-none","selector":sel}}) if ex else css.append(sel))
masque=[{"trigger":{"url-filter":".*"},"action":{"type":"css-display-none","selector":", ".join(css[i:i+60])}} for i in range(0,len(css),60)]+seuls
masque+=[{"trigger":{"url-filter":".*","if-domain":list(d)},"action":{"type":"css-display-none","selector":", ".join(s[i:i+40])}} for d,s in cache.items() if d for i in range(0,len(s),40)]
vus=set(); net=[]
for r in bloque:
    k=json.dumps(r,sort_keys=True)
    if k not in vus: vus.add(k); net.append(r)
# Les exceptions n'agissent que dans leur propre liste : on les répète à la fin de chacune.
fin=laisse+[{"trigger":{"url-filter":".*","if-domain":["*"+d for d in jamais if isinstance(d,str)]},"action":{"type":"ignore-previous-rules"}}] if any(isinstance(d,str) for d in jamais) else laisse
N=30000-len(fin); n=0
for f in os.listdir(S):
    if f.startswith("pubs-"): os.remove(f"{S}/{f}")
for i in range(0,len(net),N): json.dump(net[i:i+N]+fin,open(f"{S}/pubs-{n}.json","w"),separators=(",",":")); n+=1
json.dump(masque,open(f"{S}/pubs-{n}.json","w"),separators=(",",":"))
print("réseau",len(net),"exceptions",len(laisse),"masqués",len(css)+len(seuls),"propres à un site",sum(map(len,cache.values())),"règles de masquage",len(masque),"laissées de côté",refus,"| fichiers",n+1,[os.path.getsize(f"{S}/pubs-{i}.json")//1024 for i in range(n+1)],"Ko")
