"""Bouton « attraper » : paraît quand une vidéo joue, enregistre, annule, disparaît. essai-bouton.py adresse dossier_dl image"""
import sys,json; sys.path.insert(0,sys.path[0]); from pilote import Kumo
W="const att=ms=>new Promise(r=>setTimeout(r,ms)),id=x=>document.getElementById(x),B=id('k-attraper'),L=()=>[...document.querySelectorAll('#k-menu-attraper .k-ligne')];"
with Kumo(2878,app="Kumo-essai",prefs={"browser.download.folderList":2,"browser.download.dir":sys.argv[2],"media.autoplay.default":0}) as k:
    def d(n,c): print(n,json.dumps(k.js(W+c),ensure_ascii=False),flush=True)
    k.js(W+"window.resizeTo(1100,700);gBrowser.selectedTab=gBrowser.addTrustedTab('%s');await att(2500)"%sys.argv[1])
    d("avant lecture, caché :","return !B.hasAttribute('video')")
    d("en lecture, visible :","for(let i=0;i<60&&!B.hasAttribute('video');i++)await att(100);return B.hasAttribute('video')")
    d("menu :","kumo.ouvrirAttraper();await att(500);return L().map(l=>l.textContent)"); k.image(sys.argv[3])
    d("mp3 :","L()[1].click();let v=[];for(let i=0;i<120;i++){await att(100);const t=L().find(l=>l.matches('.k-prise-video'))?.textContent;if(t&&t!=v.at(-1))v.push(t);if(/Attrap[ée]|attrapé/.test(t??'')||/raté/i.test(t??''))break}return v"); k.js(W+"const p=id('k-menu-attraper');prises=0;const c=p.firstElementChild.cloneNode(true);c.style.cssText='position:fixed;right:24px;top:84px;z-index:99';const m=document.createXULElement('box');m.id='copie';m.className='k-menu';m.append(c);document.body.append(m);p.hidePopup();await att(500)"); k.image(sys.argv[3].replace(".png","2.png")); k.js(W+"id('copie').remove()")
    d("annuler :","id('k-menu-attraper').hidePopup();await att(300);kumo.ouvrirAttraper();await att(300);L()[0].click();await att(500);L().find(l=>l.matches('[actif]'))?.lastElementChild.click();await att(900);return L().map(l=>l.textContent)")
    d("autre onglet :","id('k-menu-attraper').hidePopup();await att(300);kumo.ouvrirAttraper();await att(300);const l=L().find(l=>l.matches('.k-prise-video'));l?.lastElementChild;gBrowser.selectedTab=gBrowser.tabs[0];await att(300);return [B.hasAttribute('video'),L().length]")
    d("erreurs :","return Services.console.getMessageArray().map(m=>m.message).filter(m=>/kumo/.test(m)&&/rror/.test(m)).slice(0,4)")
