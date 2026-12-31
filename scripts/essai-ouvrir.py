import sys; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="const att=ms=>new Promise(r=>setTimeout(r,ms));"
with Kumo(2860, garder=True, prefs={"services.settings.server":"https://firefox.settings.services.mozilla.com/v1"}) as k:
    print(k.js(W+"window.resizeTo(1280,800); window.moveTo(200,120); for(const x of ['https://www.google.com/','https://www.mozilla.org/','https://ja.wikipedia.org/wiki/月']) gBrowser.addTrustedTab(x); await att(2500); gBrowser.selectedTab=gBrowser.tabs[1]; await att(1800); return [[...gBrowser.tabs].map(t=>t.label), Services.console.getMessageArray().map(m=>m.message).filter(m=>/kumo\\/content|kumo :/.test(m)&&/rror/.test(m)).slice(0,5)]"))
    k.image(sys.path[0]+"/../profil-essai/ouvert.png")
