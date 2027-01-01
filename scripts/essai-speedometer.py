"""Speedometer 3.1, comme sur browserbench.org. essai-speedometer.py App port [réglages json] [sans,ext]"""
import sys,json,time; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
app,port=sys.argv[1],int(sys.argv[2]); prefs=json.loads(sys.argv[3]) if len(sys.argv)>3 else {}
import os
with Kumo(port,app=app,prefs=prefs,neuf=not os.environ.get('RODE')) as k:
    if len(sys.argv)>4: k.js(W+"await att(2500);const {AddonManager:A}=ChromeUtils.importESModule('resource://gre/modules/AddonManager.sys.mjs');for(const i of args[0].split(','))await (await A.getAddonByID(i))?.disable()",sys.argv[4])
    k.js(W+"window.moveTo(0,40);window.resizeTo(1400,950);window.focus();const t=gBrowser.addTrustedTab('https://browserbench.org/Speedometer3.1/?startAutomatically=true&iterationCount=5');gBrowser.selectedTab=t;await att(2000);globalThis.__t=t;globalThis.__r='';const m=t.linkedBrowser.messageManager;m.addMessageListener('sc',e=>globalThis.__r=e.data);m.loadFrameScript('data:,'+encodeURIComponent(\"addMessageListener('q',()=>sendAsyncMessage('sc',content.document.querySelector('#result-number')?.textContent??''))\"),true)")
    t0=time.time()
    while time.time()-t0<80:
        time.sleep(2); r=k.js("__t.linkedBrowser.messageManager.sendAsyncMessage('q');await new Promise(r=>setTimeout(r,300));return __r??''")
        if r and r.strip(): print(app,json.dumps(prefs),sys.argv[4:] ,"score",r.strip(),f"({time.time()-t0:.0f} s)"); break
    else: print(app,"pas fini")
