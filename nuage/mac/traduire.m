// Traduire la page avec macOS, sur l'appareil ; une deuxième fois rend le texte d'origine.
@interface NSObject (Traducteur) + (BOOL)possible; + (NSString *)langue:(NSString *)t; + (void)traduire:(NSArray<NSString *> *)l de:(NSString *)a vers:(NSString *)b dans:(NSView *)v morceau:(void (^)(NSInteger, NSString *))m fini:(void (^)(NSString *))f; @end
@implementation Kumo (Traduire)
- (void)murmurer:(NSString *)t { [self survol:t]; [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(taire) object:nil]; [self performSelector:@selector(taire) withObject:nil afterDelay:2.6]; }
- (void)taire { [self survol:@""]; }
- (void)traduire {
    Class T = NSClassFromString(@"Traducteur"); Onglet *o = self.actuel; WKWebView *w = o.web; WKContentWorld *m = WKContentWorld.defaultClientWorld; if (!T || ![T possible] || !o.hote) return;
    if (o.traduite) { o.traduite = NO; [w evaluateJavaScript:@"kumoRendre()" inFrame:nil inContentWorld:m completionHandler:nil]; return; }
    [w callAsyncJavaScript:@"return kumoTextes()" arguments:@{} inFrame:nil inContentWorld:m completionHandler:^(NSDictionary *r, NSError *e) {
        NSArray<NSString *> *l = [r isKindOfClass:NSDictionary.class] ? r[@"textes"] : nil; if (!l.count) return [self murmurer:mot(@"rienATraduire")]; NSString *t = [[l subarrayWithRange:NSMakeRange(0, MIN(200, l.count))] componentsJoinedByString:@". "], *de = [T langue:t] ?: r[@"langue"], *vers = langue(); if (!de.length) return [self murmurer:mot(@"rienATraduire")];
        if ([[de componentsSeparatedByString:@"-"][0] isEqual:vers]) return [self murmurer:mot(@"dejaTraduit")]; o.traduite = YES; [self murmurer:mot(@"jeTraduis")]; NSURL *u = w.URL; NSMutableArray *p = [NSMutableArray new]; __block BOOL prevu = NO;
        void (^poser)(void) = ^{ prevu = NO; if (!p.count) return; NSArray *q = p.copy; [p removeAllObjects]; if (o.traduite && [w.URL isEqual:u]) [w callAsyncJavaScript:@"kumoPoser(p)" arguments:@{ @"p": q } inFrame:nil inContentWorld:m completionHandler:nil]; };
        if (essai() && NSProcessInfo.processInfo.environment[@"KUMO_FAUX_TRADUCTEUR"]) { for (NSUInteger i = 0; i < l.count; i++) [p addObject:@[ @(i), [NSString stringWithFormat:@"«%@»", l[i]] ]]; return poser(); }
        [T traduire:l de:de vers:vers dans:self.fenetre.contentView morceau:^(NSInteger i, NSString *s) { [p addObject:@[ @(i), s ]]; if (!prevu) { prevu = YES; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_MSEC), dispatch_get_main_queue(), poser); } } fini:^(NSString *x) { dispatch_async(dispatch_get_main_queue(), ^{ poser(); if (x) { NSLog(@"kumo : traduction %@", x); o.traduite = NO; [self murmurer:mot(@"pasTraduit")]; } if (mesure) { printf("traduction %s\n", x.UTF8String ?: "finie"); fflush(stdout); } }); }];
    }];
}
// Emménager lit les autres navigateurs avec les outils de Firefox : on y passe, sa page s'ouvre toute seule, et tout suivra au retour.
- (void)emmenager { NSAlert *a = [NSAlert new]; a.messageText = mot(@"emmenager"); a.informativeText = mot(@"emmenagerAilleurs"); [a addButtonWithTitle:mot(@"redemarrer")]; [a addButtonWithTitle:mot(@"annuler")]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { if (r != NSAlertFirstButtonReturn) return; self.emporter = @"kumo://pages/emmenager.html"; [self basculer]; }]; }
@end
