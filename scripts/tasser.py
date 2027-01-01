"""Comprime les archives de Firefox (omni.ja), rangées à plat par Mozilla. tasser.py Chemin.app
Les fichiers restent identiques ; seul leur rangement change. Chaque contenu est relu et comparé avant de remplacer l'archive."""
import sys,struct,zlib,os
def lire(d):
    i=d.rfind(b"PK\5\6"); n,=struct.unpack_from("<H",d,i+10); q,=struct.unpack_from("<I",d,i+16); l=[]
    for _ in range(n):
        m,t,j,crc,cs,us,a,b,c=struct.unpack_from("<HHHIIIHHH",d,q+10); ext,=struct.unpack_from("<I",d,q+38); lo,=struct.unpack_from("<I",d,q+42); nom=bytes(d[q+46:q+46+a]); la,lb=struct.unpack_from("<HH",d,lo+26); o=lo+30+la+lb; x=bytes(d[o:o+cs])
        x=zlib.decompress(x,-15) if m==8 else x; assert len(x)==us and zlib.crc32(x)==crc,nom; l.append((nom,t,j,ext,x)); q+=46+a+b+c
    return l
def ecrire(l):
    s=bytearray(); c=bytearray()
    for nom,t,j,ext,x in l:
        z=zlib.compressobj(9,8,-15); y=z.compress(x)+z.flush(); m=8
        if len(y)>=len(x)*.95: y,m=x,0
        crc=zlib.crc32(x); o=len(s); s+=struct.pack("<IHHHHHIIIHH",0x04034b50,20,0,m,t,j,crc,len(y),len(x),len(nom),0)+nom+y
        c+=struct.pack("<IHHHHHHIIIHHHHHII",0x02014b50,20,20,0,m,t,j,crc,len(y),len(x),len(nom),0,0,0,0,ext,o)+nom
    o=len(s); return bytes(s+c+struct.pack("<IHHHHIIH",0x06054b50,0,0,len(l),len(l),len(c),o,0))
for f in ("omni.ja","browser/omni.ja"):
    p=os.path.join(sys.argv[1],"Contents/Resources",f); d=open(p,"rb").read(); l=lire(d)
    if sum(len(x[4]) for x in l)>len(d)*1.5: continue # déjà tassée
    n=ecrire(l); assert lire(n)==l; open(p+".neuf","wb").write(n); os.chmod(p+".neuf",os.stat(p).st_mode); os.replace(p+".neuf",p); print(f"{f} : {len(d)/1048576:.0f} -> {len(n)/1048576:.0f} Mo, {len(l)} fichiers identiques")
