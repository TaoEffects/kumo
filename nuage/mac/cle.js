// Dans la page : les demandes de clé de sécurité passent par Kumo. Apple réserve la fenêtre du système aux navigateurs qu'il a agréés.
// L'origine n'est jamais prise ici : l'app la lit elle-même, et refuse une clé demandée au nom d'un autre site.
(() => {
  const M = webkit.messageHandlers.cle, C = navigator.credentials; if (!M || !C || !globalThis.PublicKeyCredential) return;
  const b64 = b => { const u = b instanceof ArrayBuffer ? new Uint8Array(b) : new Uint8Array(b.buffer, b.byteOffset, b.byteLength); let s = ""; for (const x of u) s += String.fromCharCode(x); return btoa(s); };
  const de = s => Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer, url = b => b64(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""), poste = M.postMessage.bind(M);
  const P = PublicKeyCredential, get = C.get.bind(C), create = C.create.bind(C), poser = (o, v) => { for (const k in v) Object.defineProperty(o, k, { value: v[k], enumerable: true }); return o; };
  const erreur = e => new DOMException({ deja: "Cette clé est déjà enregistrée.", incapable: "Cette clé ne sait pas faire ça.", origine: "Ce site n'a pas le droit de demander cette clé." }[e] ?? "L'opération a été annulée ou a expiré.", { deja: "InvalidStateError", incapable: "NotSupportedError", origine: "SecurityError" }[e] ?? "NotAllowedError");
  async function demander(d, signal) {
    signal?.throwIfAborted(); const n = crypto.randomUUID(), fin = () => poste({ annuler: n }).catch(() => {}); signal?.addEventListener("abort", fin, { once: true });
    try { const r = await poste({ ...d, n }); signal?.throwIfAborted(); if (r.erreur) throw erreur(r.erreur); return r; } finally { signal?.removeEventListener("abort", fin); }
  }
  const resume = (id, r, type) => { const o = poser(Object.create(P.prototype), { id: url(id), rawId: id, type: "public-key", authenticatorAttachment: "cross-platform", response: r.objet, getClientExtensionResults: () => ({}), toJSON: () => ({ id: url(id), rawId: url(id), type: "public-key", authenticatorAttachment: "cross-platform", clientExtensionResults: {}, response: r.json }) }); return o; };
  const liste = l => (l ?? []).filter(x => x.type == "public-key").map(x => b64(x.id));
  C.get = async function (o) {
    const k = o?.publicKey; if (!k) return get(o); if (o.mediation == "conditional") return new Promise((_, non) => o.signal?.addEventListener("abort", () => non(o.signal.reason), { once: true }));
    const r = await demander({ type: "lire", defi: b64(k.challenge), rp: k.rpId ?? "", permis: liste(k.allowCredentials), uv: k.userVerification ?? "preferred", delai: k.timeout ?? 0 }, o.signal);
    const c = de(r.client), a = de(r.donnees), s = de(r.signature), u = r.utilisateur ? de(r.utilisateur) : null;
    return resume(de(r.id), { objet: poser(Object.create(AuthenticatorAssertionResponse.prototype), { clientDataJSON: c, authenticatorData: a, signature: s, userHandle: u }), json: { clientDataJSON: url(c), authenticatorData: url(a), signature: url(s), ...(u ? { userHandle: url(u) } : {}) } });
  };
  C.create = async function (o) {
    const k = o?.publicKey; if (!k) return create(o); const s = k.authenticatorSelection ?? {}; if (s.authenticatorAttachment == "platform") throw erreur("annule");
    const r = await demander({ type: "creer", defi: b64(k.challenge), rp: k.rp?.id ?? "", rpNom: String(k.rp?.name ?? ""), utilisateur: b64(k.user.id), nom: String(k.user.name ?? ""), affiche: String(k.user.displayName ?? ""), algos: (k.pubKeyCredParams?.length ? k.pubKeyCredParams : [{ alg: -7 }]).map(p => p.alg), exclure: liste(k.excludeCredentials), resident: s.residentKey == "required" || (s.residentKey == null && !!s.requireResidentKey), uv: s.userVerification ?? "preferred", delai: k.timeout ?? 0 }, o.signal);
    const c = de(r.client), a = de(r.donnees), t = de(r.attestation), p = r.cle ? de(r.cle) : null, T = r.voie == "iphone" ? ["hybrid", "internal"] : ["usb"];
    return resume(de(r.id), { objet: poser(Object.create(AuthenticatorAttestationResponse.prototype), { clientDataJSON: c, attestationObject: t, getAuthenticatorData: () => a, getPublicKey: () => p, getPublicKeyAlgorithm: () => r.algo, getTransports: () => [...T] }), json: { clientDataJSON: url(c), attestationObject: url(t), authenticatorData: url(a), transports: T, publicKeyAlgorithm: r.algo, ...(p ? { publicKey: url(p) } : {}) } });
  };
  // Pas de Touch ID ici : les sites proposent alors l'iPhone ou la clé USB.
  P.isUserVerifyingPlatformAuthenticatorAvailable = async () => false; P.isConditionalMediationAvailable = async () => false; if (P.getClientCapabilities) P.getClientCapabilities = async () => ({ conditionalCreate: false, conditionalGet: false, hybridTransport: true, passkeyPlatformAuthenticator: false, userVerifyingPlatformAuthenticator: false });
})();
