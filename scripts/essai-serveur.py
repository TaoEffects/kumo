import http.server,urllib.parse
JS={"position":"navigator.geolocation.getCurrentPosition(()=>f('ok'),e=>f(e.message))",
"camera":"navigator.mediaDevices.getUserMedia({video:true}).then(()=>f('ok'),e=>f(e.name))",
"notifications":"document.onclick=()=>Notification.requestPermission().then(f)",
"cle":"navigator.credentials.create({publicKey:{challenge:new Uint8Array(16),rp:{name:'essai',id:'localhost'},user:{id:new Uint8Array(8),name:'a',displayName:'a'},pubKeyCredParams:[{type:'public-key',alg:-7}],timeout:25000}}).then(()=>f('ok'),e=>f(e.name+' '+e.message))",
"cle-usb":"navigator.credentials.create({publicKey:{challenge:new Uint8Array(16),rp:{name:'essai',id:'localhost'},user:{id:new Uint8Array(8),name:'a',displayName:'a'},pubKeyCredParams:[{type:'public-key',alg:-7}],authenticatorSelection:{authenticatorAttachment:'cross-platform'},timeout:25000}}).then(()=>f('ok'),e=>f(e.name+' '+e.message))",
"connexion":"const h=document.querySelector('h1');let n=0;const g=()=>{const k=++n;h.append(' | essai '+k+(document.hasFocus()?' devant':' derriere'));navigator.credentials.get({publicKey:{challenge:new Uint8Array(16),rpId:'localhost',allowCredentials:[{type:'public-key',id:new Uint8Array(64)}],timeout:25000}}).then(()=>h.append(' ok'),e=>h.append(' -> '+e.name+' '+e.message))};onfocus=()=>setTimeout(g,300);g()",
"alerte":"alert('Un petit message de la page');f('vu')","confirmer":"f(confirm('On continue ?'))","quitter":"document.onclick=()=>0;onbeforeunload=e=>e.preventDefault()",
"mdp":"document.body.innerHTML+='<form action=/ok><input name=u value=essai autocomplete=username><input type=password name=p value=essai-local><button>go</button></form>';setTimeout(()=>document.querySelector('button').click(),600)",
"champs":"document.body.innerHTML+='<select><option>un<option>deux<option>trois</select> <input type=date> <input type=color> <input type=file> <textarea></textarea> <a href=/x download=essai.txt>télécharger</a>'"}
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        t=urllib.parse.unquote(urllib.parse.urlparse(s.path).path[1:]) or "accueil"
        if t=="auth" and not s.headers.get("Authorization"):
            s.send_response(401); s.send_header("WWW-Authenticate",'Basic realm="essai"'); s.end_headers(); return
        j=f"<script>window.f=r=>document.title='{t}: '+r;setTimeout(()=>{{{JS[t]}}},500)</script>" if t in JS else ""
        b=f"<!doctype html><meta charset=utf-8><title>{t}</title><h1>{t}</h1><p style='height:3000px'>{j}".encode()
        s.send_response(200); s.send_header("Content-Type","text/html"); s.end_headers(); s.wfile.write(b)
    def log_message(s,*a): pass
http.server.ThreadingHTTPServer(("127.0.0.1",8941),H).serve_forever()
