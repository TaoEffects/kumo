
// Ajout de Kumo : rend le tunnel lui-même. L'interface d'origine fabrique la demande à notre place et perd le nom du compte, dont les sites ont besoin.
/// Shows the QR code, waits for the phone, and returns the encrypted tunnel, ready for one raw CTAP command.
pub async fn ouvrir_tunnel<U: UiCallback>(
    request_type: CableRequestType,
    ui_callback: &U,
) -> Result<impl crate::transport::Token, WebauthnCError> {
    let disco = Discovery::new(request_type)?;
    ui_callback.cable_qr_code(request_type, disco.make_handshake()?.to_qr_url()?);
    let scanner = Scanner::new().await?;
    let eid = disco
        .wait_for_matching_response(&scanner)
        .await?
        .ok_or(WebauthnCError::NoSelectedToken)?;
    ui_callback.dismiss_qr_code();
    drop(scanner);
    let psk = disco.derive_psk(&eid)?;
    let uri = eid
        .get_connect_uri(disco.derive_tunnel_id()?)
        .ok_or(WebauthnCError::NotSupported)?;
    Tunnel::connect_initiator(&uri, psk, disco.local_identity, ui_callback).await
}
