// kumo-cle : parle à une clé de sécurité USB (FIDO2), avec libfido2 de Yubico. Un programme à part, lancé par Kumo le temps d'une connexion.
// Entrée : une ligne JSON (la demande), puis le code PIN si la clé le réclame. Sortie : des lignes JSON. Rien n'est gardé.
#import <Foundation/Foundation.h>
#include <fido.h>
#include <fido/es256.h>
#include <fido/eddsa.h>
#include <fido/rs256.h>

static void dire(NSDictionary *d) { NSData *j = [NSJSONSerialization dataWithJSONObject:d options:0 error:nil]; fwrite(j.bytes, 1, j.length, stdout); fputc('\n', stdout); fflush(stdout); }
static NSString *b64(const void *p, size_t n) { return p ? [[NSData dataWithBytes:p length:n] base64EncodedStringWithOptions:0] : @""; }
static NSData *de64(id s) { return [s isKindOfClass:NSString.class] ? [[NSData alloc] initWithBase64EncodedString:s options:0] ?: NSData.data : NSData.data; }
static int finir(int r) {
    NSString *c = r == FIDO_ERR_NO_CREDENTIALS ? @"inconnue" : r == FIDO_ERR_CREDENTIAL_EXCLUDED ? @"deja" : r == FIDO_ERR_PIN_AUTH_BLOCKED ? @"debrancher" : r == FIDO_ERR_PIN_BLOCKED ? @"bloquee" : r == FIDO_ERR_ACTION_TIMEOUT || r == FIDO_ERR_USER_ACTION_TIMEOUT || r == FIDO_ERR_OPERATION_DENIED || r == FIDO_ERR_KEEPALIVE_CANCEL ? @"annule" : r == FIDO_ERR_UNSUPPORTED_ALGORITHM || r == FIDO_ERR_UNSUPPORTED_OPTION ? @"incapable" : r == FIDO_ERR_PIN_NOT_SET ? @"sansCode" : r == FIDO_ERR_KEY_STORE_FULL ? @"pleine" : @"rate";
    dire(@{ @"erreur": c, @"detail": @(fido_strerr(r)) }); return 1;
}
static char *lireCode(void) { static char b[256]; if (!fgets(b, sizeof b, stdin)) return NULL; b[strcspn(b, "\r\n")] = 0; return b[0] ? b : NULL; }
// La première clé branchée ; on attend qu'il y en ait une.
static fido_dev_t *ouvrir(void) {
    BOOL dit = NO; for (;;) {
        fido_dev_info_t *l = fido_dev_info_new(8); size_t n = 0; fido_dev_info_manifest(l, 8, &n);
        for (size_t i = 0; i < n; i++) { fido_dev_t *d = fido_dev_new(); if (fido_dev_open(d, fido_dev_info_path(fido_dev_info_ptr(l, i))) == FIDO_OK) { fido_dev_info_free(&l, 8); return d; } fido_dev_free(&d); }
        fido_dev_info_free(&l, 8); if (!dit) { dit = YES; dire(@{ @"etat": @"brancher" }); } usleep(300000);
    }
}
int main(void) {
    @autoreleasepool {
        char *ligne = NULL; size_t cap = 0; ssize_t lu = getline(&ligne, &cap, stdin); if (lu <= 0) return 2;
        NSDictionary *q = [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:ligne length:lu] options:0 error:nil]; free(ligne); if (![q isKindOfClass:NSDictionary.class]) return 2;
        if (q[@"essai"]) { fido_dev_info_t *l = fido_dev_info_new(8); size_t n = 0; int r = fido_dev_info_manifest(l, 8, &n); dire(@{ @"cles": @(n), @"retour": @(r) }); return 0; }
        fido_init(0); BOOL creer = [q[@"type"] isEqual:@"creer"]; NSData *h = de64(q[@"empreinte"]); const char *rp = [q[@"rp"] UTF8String]; NSString *uv = q[@"uv"]; if (h.length != 32 || !rp) return 2;
        signal(SIGTERM, SIG_IGN); __block fido_dev_t *ouverte = NULL; dispatch_source_t arret = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGTERM, 0, dispatch_get_global_queue(0, 0)); dispatch_source_set_event_handler(arret, ^{ (void)arret; if (ouverte) { fido_dev_cancel(ouverte); usleep(150000); } _exit(3); }); dispatch_resume(arret); // annuler éteint aussi la clé
        dispatch_source_t seul = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(0, 0)); dispatch_source_set_timer(seul, DISPATCH_TIME_NOW, NSEC_PER_SEC, NSEC_PER_SEC / 2); dispatch_source_set_event_handler(seul, ^{ (void)seul; if (getppid() == 1) { if (ouverte) { fido_dev_cancel(ouverte); usleep(150000); } _exit(3); } }); dispatch_resume(seul); // Kumo fermé, même de force : on s'arrête avec lui
        fido_dev_t *d = ouvrir(); ouverte = d; BOOL fido2 = fido_dev_is_fido2(d), code = fido2 && fido_dev_has_pin(d), bio = fido2 && fido_dev_has_uv(d), exige = [uv isEqual:@"required"], veut = exige || (![uv isEqual:@"discouraged"] && (code || bio));
        if (exige && !code && !bio) { dire(@{ @"erreur": fido2 ? @"sansCode" : @"incapable" }); return 1; }
        char *pin = NULL; BOOL parDoigt = veut && bio; int r;
        for (int tour = 0;; tour++) {
            if (veut && !parDoigt && !pin) { int reste = -1; fido_dev_get_retry_count(d, &reste); dire(@{ @"etat": @"code", @"reste": @(reste), @"faux": @(tour > 0) }); if (!(pin = lireCode())) { dire(@{ @"erreur": @"annule" }); return 1; } }
            dire(@{ @"etat": parDoigt ? @"doigt" : @"toucher" });
            if (creer) {
                fido_cred_t *c = fido_cred_new(); int alg = 0; for (NSNumber *a in q[@"algos"]) if ([@[ @(COSE_ES256), @(COSE_EDDSA), @(COSE_RS256) ] containsObject:a]) { alg = a.intValue; break; } if (!alg) return finir(FIDO_ERR_UNSUPPORTED_ALGORITHM);
                NSData *u = de64(q[@"utilisateur"]); fido_cred_set_type(c, alg); fido_cred_set_clientdata_hash(c, h.bytes, 32); fido_cred_set_rp(c, rp, [q[@"rpNom"] UTF8String]); fido_cred_set_user(c, u.bytes, u.length, [q[@"nom"] UTF8String], [q[@"affiche"] UTF8String], NULL);
                for (NSString *x in q[@"exclure"]) { NSData *i = de64(x); if (i.length) fido_cred_exclude(c, i.bytes, i.length); }
                if ([q[@"resident"] boolValue] && fido2) fido_cred_set_rk(c, FIDO_OPT_TRUE); if (parDoigt) fido_cred_set_uv(c, FIDO_OPT_TRUE);
                r = fido_dev_make_cred(d, c, pin);
                if (r == FIDO_OK) { dire(@{ @"ok": @{ @"id": b64(fido_cred_id_ptr(c), fido_cred_id_len(c)), @"donnees": b64(fido_cred_authdata_raw_ptr(c), fido_cred_authdata_raw_len(c)), @"cle": b64(fido_cred_pubkey_ptr(c), fido_cred_pubkey_len(c)), @"algo": @(alg) } }); fido_dev_close(d); return 0; } fido_cred_free(&c);
            } else {
                fido_assert_t *a = fido_assert_new(); fido_assert_set_clientdata_hash(a, h.bytes, 32); fido_assert_set_rp(a, rp); for (NSString *x in q[@"permis"]) { NSData *i = de64(x); if (i.length) fido_assert_allow_cred(a, i.bytes, i.length); }
                if (parDoigt) fido_assert_set_uv(a, FIDO_OPT_TRUE); r = fido_dev_get_assert(d, a, pin);
                if (r == FIDO_OK && !fido_assert_count(a)) r = FIDO_ERR_NO_CREDENTIALS;
                if (r == FIDO_OK) { NSMutableArray *l = [NSMutableArray new]; for (size_t i = 0; i < fido_assert_count(a); i++) [l addObject:@{ @"id": b64(fido_assert_id_ptr(a, i), fido_assert_id_len(a, i)), @"donnees": b64(fido_assert_authdata_raw_ptr(a, i), fido_assert_authdata_raw_len(a, i)), @"signature": b64(fido_assert_sig_ptr(a, i), fido_assert_sig_len(a, i)), @"utilisateur": b64(fido_assert_user_id_ptr(a, i), fido_assert_user_id_len(a, i)), @"nom": @(fido_assert_user_name(a, i) ?: ""), @"affiche": @(fido_assert_user_display_name(a, i) ?: "") }]; dire(@{ @"ok": l }); fido_dev_close(d); return 0; } fido_assert_free(&a);
            }
            if (pin) { memset_s(pin, 256, 0, 256); pin = NULL; }
            if (r == FIDO_ERR_PIN_INVALID) continue; if (r == FIDO_ERR_PIN_REQUIRED && code) { veut = YES; parDoigt = NO; continue; } if ((r == FIDO_ERR_UV_INVALID || r == FIDO_ERR_UV_BLOCKED) && code) { parDoigt = NO; veut = YES; continue; }
            fido_dev_close(d); return finir(r);
        }
    }
}
