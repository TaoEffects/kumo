#!/bin/sh
# Refait mots.json (app Safari) depuis les mots de la version Firefox. Demande node.
cd "$(dirname "$0")/.." && node --input-type=module -e 'import fs from "fs"; const t=fs.readFileSync("coquille/kumo/content/mots.sys.mjs","utf8"),i=t.search(/(const|export const) MOTS/),j=t.indexOf("\n};",i),o=eval("("+t.slice(t.indexOf("{",i),j+2)+")"),n=Object.keys(o.fr); for(const l in o) for(const k of n) if(!o[l][k]) throw new Error(l+" : il manque "+k); fs.writeFileSync("nuage/ressources/mots.json",JSON.stringify(o)); console.log(n.length+" mots")'
