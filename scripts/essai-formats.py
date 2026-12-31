import sys,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
S=sys.path[0]+"/../profil-essai/"
with Kumo(2863) as k:
    k.js(W+"Services.prefs.setCharPref('kumo.theme','nuit');openPreferences();await att(1200)")
    for n,l,h in (("ipad",1024,744),("16-10",1440,875),("16-9",1920,1055),("grand",2540,1390),("petit",900,600)):
        print(n,k.js(W+f"window.resizeTo({l},{h});await att(900);const w=gBrowser.selectedBrowser.contentWindow,d=w.document.scrollingElement,m=w.document.querySelector('main').getBoundingClientRect();return [innerWidth,innerHeight,'page',w.innerWidth+'x'+w.innerHeight,'defile',d.scrollHeight>d.clientHeight||d.scrollWidth>d.clientWidth,'contenu',Math.round(m.width)+'x'+Math.round(m.height),'texte',w.getComputedStyle(w.document.body).fontSize]"),flush=True)
        if n in("ipad","grand","16-10"): k.image(S+n+".png")
    print(k.js("Services.locale.requestedLocales=['ja-JP-macos'];window.resizeTo(1024,744);await new Promise(r=>setTimeout(r,1200));const w=gBrowser.selectedBrowser.contentWindow,d=w.document.scrollingElement;return ['japonais',d.scrollHeight>d.clientHeight,Services.console.getMessageArray().map(m=>m.message).filter(m=>/kumo/.test(m)&&/rror/.test(m)).slice(0,4)]"))
