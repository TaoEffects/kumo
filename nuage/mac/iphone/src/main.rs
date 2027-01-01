// Même dialogue que kumo-cle : une ligne JSON en entrée, des lignes JSON en sortie. Rien n'est gardé, rien n'est écrit sur le disque.
// L'iPhone demande Face ID et signe lui-même : la clé ne quitte jamais l'iPhone.
use base64::{engine::general_purpose::STANDARD as B, Engine};
use serde_cbor_2::Value as C;
use serde_json::{json, Value as J};
use std::{collections::BTreeMap, io::Write, time::Duration};
use webauthn_authenticator_rs::{
    cable::ouvrir_tunnel,
    error::{CtapError, WebauthnCError as E},
    transport::Token,
    types::{CableRequestType, CableState, EnrollSampleStatus},
    ui::UiCallback,
};

fn dire(j: J) {
    let mut s = std::io::stdout().lock();
    let _ = writeln!(s, "{j}");
    let _ = s.flush();
}
#[derive(Debug)]
struct Ecran;
impl UiCallback for Ecran {
    fn request_pin(&self) -> Option<String> { None }
    fn request_touch(&self) {}
    fn processing(&self) {}
    fn fingerprint_enrollment_feedback(&self, _: u32, _: Option<EnrollSampleStatus>) {}
    fn cable_qr_code(&self, _: CableRequestType, url: String) { dire(json!({"etat": "qr", "url": url})) }
    fn dismiss_qr_code(&self) { dire(json!({"etat": "iphone"})) }
    fn cable_status_update(&self, _: CableState) {}
}

fn txt(s: &str) -> C { C::Text(s.into()) }
fn de64(v: &J) -> Vec<u8> { v.as_str().and_then(|s| B.decode(s).ok()).unwrap_or_default() }
fn carte(l: Vec<(C, C)>) -> C { C::Map(l.into_iter().collect::<BTreeMap<_, _>>()) }
fn cles(v: &J) -> Vec<C> {
    v.as_array().into_iter().flatten().map(de64).filter(|i| !i.is_empty())
        .map(|i| carte(vec![(txt("id"), C::Bytes(i)), (txt("type"), txt("public-key"))])).collect()
}
/// La demande, au format CTAP 2 : l'octet de commande, puis une carte CBOR.
fn demande(q: &J) -> Option<(bool, Vec<u8>)> {
    let creer = q["type"] == "creer";
    let (h, rp) = (de64(&q["empreinte"]), q["rp"].as_str()?);
    if h.len() != 32 || rp.is_empty() { return None; }
    let uv = q["uv"] != "discouraged";
    let mut m = BTreeMap::new();
    if creer {
        let t = |k: &str| q[k].as_str().unwrap_or_default();
        m.insert(C::Integer(1), C::Bytes(h));
        m.insert(C::Integer(2), carte(vec![(txt("id"), txt(rp)), (txt("name"), txt(if t("rpNom").is_empty() { rp } else { t("rpNom") }))]));
        m.insert(C::Integer(3), carte(vec![(txt("id"), C::Bytes(de64(&q["utilisateur"]))), (txt("name"), txt(t("nom"))), (txt("displayName"), txt(t("affiche")))]));
        m.insert(C::Integer(4), C::Array(q["algos"].as_array()?.iter().filter_map(J::as_i64)
            .map(|a| carte(vec![(txt("alg"), C::Integer(a.into())), (txt("type"), txt("public-key"))])).collect()));
        let x = cles(&q["exclure"]);
        if !x.is_empty() { m.insert(C::Integer(5), C::Array(x)); }
        m.insert(C::Integer(7), carte(vec![(txt("rk"), C::Bool(true)), (txt("uv"), C::Bool(uv))]));
    } else {
        m.insert(C::Integer(1), txt(rp));
        m.insert(C::Integer(2), C::Bytes(h));
        let x = cles(&q["permis"]);
        if !x.is_empty() { m.insert(C::Integer(3), C::Array(x)); }
        m.insert(C::Integer(5), carte(vec![(txt("up"), C::Bool(true)), (txt("uv"), C::Bool(uv))]));
    }
    let mut o = vec![if creer { 1 } else { 2 }];
    o.extend(serde_cbor_2::to_vec(&C::Map(m)).ok()?);
    Some((creer, o))
}
fn octets(m: &BTreeMap<C, C>, k: C) -> Option<Vec<u8>> { match m.get(&k) { Some(C::Bytes(b)) => Some(b.clone()), _ => None } }
/// La réponse de l'iPhone, rangée comme celle de kumo-cle.
fn reponse(creer: bool, q: &J, r: &[u8]) -> Option<J> {
    let C::Map(m) = serde_cbor_2::from_slice::<C>(r).ok()? else { return None };
    let a = octets(&m, C::Integer(2))?;
    if creer {
        // en-tête 37, modèle 16, longueur 2, identifiant, clé publique
        if a.len() < 55 { return None; }
        let n = u16::from_be_bytes([a[53], a[54]]) as usize;
        let id = a.get(55..55 + n)?.to_vec();
        let C::Map(k) = serde_cbor_2::Deserializer::from_slice(a.get(55 + n..)?).into_iter::<C>().next()?.ok()? else { return None };
        let Some(C::Integer(alg)) = k.get(&C::Integer(3)) else { return None };
        let mut p = octets(&k, C::Integer(-2)).unwrap_or_default();
        p.extend(octets(&k, C::Integer(-3)).unwrap_or_default());
        return Some(json!({"id": B.encode(id), "donnees": B.encode(&a), "cle": B.encode(p), "algo": *alg as i64}));
    }
    // S'il n'y avait qu'une clé permise, l'iPhone peut ne pas redire laquelle.
    let id = match m.get(&C::Integer(1)) { Some(C::Map(d)) => octets(d, txt("id")), _ => None }
        .or_else(|| q["permis"].as_array().filter(|l| l.len() == 1).map(|l| de64(&l[0])))?;
    let (mut u, mut nom, mut aff) = (vec![], String::new(), String::new());
    if let Some(C::Map(d)) = m.get(&C::Integer(4)) {
        u = octets(d, txt("id")).unwrap_or_default();
        if let Some(C::Text(t)) = d.get(&txt("name")) { nom = t.clone() }
        if let Some(C::Text(t)) = d.get(&txt("displayName")) { aff = t.clone() }
    }
    Some(json!([{"id": B.encode(id), "donnees": B.encode(a), "signature": B.encode(octets(&m, C::Integer(3))?), "utilisateur": B.encode(u), "nom": nom, "affiche": aff}]))
}
fn raison(e: &E) -> &'static str {
    match e {
        E::Ctap(CtapError::Ctap2CredentialExcluded) => "deja",
        E::Ctap(CtapError::Ctap2NoCredentials) => "inconnueIphone",
        E::Ctap(CtapError::Ctap2UnsupportedAlgorithm) => "incapable",
        E::Ctap(CtapError::Ctap2OperationDenied) | E::Ctap(CtapError::Ctap2KeepAliveCancel) | E::Closed => "annule",
        E::PermissionDenied => "bluetooth",
        E::NoBluetoothAdapter | E::BluetoothError(_) => "bluetooth",
        _ => "rateIphone",
    }
}

#[tokio::main(flavor = "multi_thread", worker_threads = 2)]
async fn main() {
    let mut l = String::new();
    let _ = std::io::stdin().read_line(&mut l);
    let Ok(q) = serde_json::from_str::<J>(&l) else { std::process::exit(2) };
    let Some((creer, d)) = demande(&q) else { std::process::exit(2) };
    let t = if creer { CableRequestType::DiscoverableMakeCredential } else { CableRequestType::GetAssertion };
    // Kumo fermé, même de force : on s'arrête avec lui.
    std::thread::spawn(|| loop {
        std::thread::sleep(Duration::from_secs(1));
        if std::os::unix::process::parent_id() == 1 { std::process::exit(3) }
    });
    let f = async {
        let mut tunnel = ouvrir_tunnel(t, &Ecran).await?;
        tunnel.transmit_raw(&d, &Ecran).await
    };
    let code = match tokio::time::timeout(Duration::from_secs(300), f).await {
        Ok(Ok(r)) => match reponse(creer, &q, &r) { Some(j) => { dire(json!({"ok": j})); 0 } None => { dire(json!({"erreur": "rateIphone", "detail": "réponse illisible"})); 1 } },
        Ok(Err(e)) => { dire(json!({"erreur": raison(&e), "detail": format!("{e:?}").chars().take(160).collect::<String>()})); 1 }
        Err(_) => { dire(json!({"erreur": "annule"})); 1 }
    };
    std::process::exit(code);
}

#[cfg(test)]
mod essais {
    use super::*;
    #[test]
    fn lire() {
        let q = json!({"type": "lire", "rp": "exemple.fr", "empreinte": B.encode([7u8; 32]), "permis": [B.encode(b"abc")], "uv": "preferred"});
        let (c, d) = demande(&q).unwrap();
        assert!(!c && d[0] == 2);
        let C::Map(m) = serde_cbor_2::from_slice::<C>(&d[1..]).unwrap() else { panic!() };
        assert_eq!(m[&C::Integer(1)], txt("exemple.fr"));
        // ordre canonique de CTAP : clés de texte de même longueur, « up » avant « uv »
        assert!(d.windows(6).any(|w| w == [0x62, b'u', b'p', 0xf5, 0x62, b'u']));
        let r = carte(vec![(C::Integer(2), C::Bytes(vec![1; 37])), (C::Integer(3), C::Bytes(vec![2; 70])), (C::Integer(4), carte(vec![(txt("id"), C::Bytes(b"moi".to_vec())), (txt("name"), txt("tao"))]))]);
        let j = reponse(false, &q, &serde_cbor_2::to_vec(&r).unwrap()).unwrap();
        assert_eq!(j[0]["id"], B.encode(b"abc"));
        assert_eq!(j[0]["utilisateur"], B.encode(b"moi"));
    }
    #[test]
    fn creer() {
        let q = json!({"type": "creer", "rp": "exemple.fr", "empreinte": B.encode([7u8; 32]), "algos": [-7, -257], "utilisateur": B.encode(b"u"), "nom": "n", "affiche": "a"});
        let (c, d) = demande(&q).unwrap();
        assert!(c && d[0] == 1);
        let mut a = vec![0u8; 53];
        a.extend([0, 3]);
        a.extend(b"xyz");
        a.extend(serde_cbor_2::to_vec(&carte(vec![(C::Integer(1), C::Integer(2)), (C::Integer(3), C::Integer(-7)), (C::Integer(-1), C::Integer(1)), (C::Integer(-2), C::Bytes(vec![3; 32])), (C::Integer(-3), C::Bytes(vec![4; 32]))])).unwrap());
        let r = serde_cbor_2::to_vec(&carte(vec![(C::Integer(1), txt("none")), (C::Integer(2), C::Bytes(a)), (C::Integer(3), carte(vec![]))])).unwrap();
        let j = reponse(true, &q, &r).unwrap();
        assert_eq!(j["id"], B.encode(b"xyz"));
        assert_eq!(j["algo"], -7);
        assert_eq!(B.decode(j["cle"].as_str().unwrap()).unwrap().len(), 64);
    }
    #[test]
    fn mauvaise() { assert!(demande(&json!({"type": "lire", "rp": "", "empreinte": ""})).is_none()); }
}
