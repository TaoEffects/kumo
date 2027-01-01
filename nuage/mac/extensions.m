// Les extensions dans le moteur de Safari (macOS 15.4 et plus) : uBlock Origin Lite et 10ten. Un seul contrôleur pour toutes les fenêtres.
static WKContentRuleList *muet; // 10ten envoie ses erreurs à Bugsnag : ses pages n'ont pas le droit d'y aller
static id ctl; static NSMutableDictionary<NSString *, id> *actives;
@implementation Kumo (Extensions)
- (NSString *)bloqueur { NSString *b = [NSUserDefaults.standardUserDefaults stringForKey:@"bloqueur"]; if ([b isEqual:@"ublock"] && ![self aExtension:@"ubol"]) b = nil; return [@[ @"aucun", @"integre", @"ublock" ] containsObject:b ?: @""] ? b : oui(@"avecPubs") ? @"aucun" : @"integre"; }
- (BOOL)aExtension:(NSString *)n { if (doigt) return NO; if (@available(macOS 15.4, *)) return [self lieu:n] != nil; return NO; }
// Telles que leurs auteurs les publient, en une archive : WebKit les lit sans les déballer. 10ten est la même que pour Firefox, en un seul exemplaire.
- (NSURL *)lieu:(NSString *)n { NSString *R = NSBundle.mainBundle.resourcePath; for (NSString *f in [n isEqual:@"10ten"] ? @[ @"safari/10ten.zip", @"distribution/extensions/{59812185-ea92-4cca-8ab7-cfcacee81281}.xpi" ] : @[ [NSString stringWithFormat:@"safari/%@.zip", n] ]) { NSString *c = [R stringByAppendingPathComponent:f]; if ([NSFileManager.defaultManager fileExistsAtPath:c]) return [NSURL fileURLWithPath:c]; } return nil; }
- (void)extensions:(void (^)(void))suite { // avant la première page : une extension n'entre que dans celles ouvertes après elle
    if (doigt) return suite(); if (@available(macOS 15.4, *)) {
        if (!ctl) { if (!muet) return [WKContentRuleListStore.defaultStore compileContentRuleListForIdentifier:@"kumo-muet" encodedContentRuleList:@"[{\"trigger\":{\"url-filter\":\"^https?://([a-z0-9-]+\\\\.)*bugsnag\\\\.com[:/]\"},\"action\":{\"type\":\"block\"}}]" completionHandler:^(WKContentRuleList *l, NSError *e) { muet = l ?: (id)NSNull.null; if (!l) NSLog(@"kumo : garde des extensions absent, 10ten reste éteint : %@", e); [self extensions:suite]; }];
            BOOL garde = self.conf.websiteDataStore.persistent || NSProcessInfo.processInfo.environment[@"KUMO_DURABLE"]; WKWebExtensionControllerConfiguration *q = garde ? WKWebExtensionControllerConfiguration.defaultConfiguration : WKWebExtensionControllerConfiguration.nonPersistentConfiguration; WKWebViewConfiguration *v = q.webViewConfiguration ?: [WKWebViewConfiguration new]; if (muet != (id)NSNull.null) [v.userContentController addContentRuleList:muet]; q.webViewConfiguration = v; WKWebExtensionController *c = ctl = [[WKWebExtensionController alloc] initWithConfiguration:q]; c.delegate = (id)NSApp.delegate; actives = [NSMutableDictionary new]; }
        self.conf.webExtensionController = ctl; [self charger:[[self bloqueur] isEqual:@"ublock"] ? @"ubol" : nil suite:^{ [self charger:oui(@"dixten") || [NSProcessInfo.processInfo.arguments containsObject:@"--dixten"] ? @"10ten" : nil suite:^{ self.dixten = actives[@"10ten"]; suite(); if (self.dixten && !mesure) [self accorderDixten]; }]; }];
    } else suite();
}
- (void)charger:(NSString *)n suite:(void (^)(void))suite {
    if (!n || actives[n] || ![self aExtension:n] || ([n isEqual:@"10ten"] && muet == (id)NSNull.null)) return suite();
    if (@available(macOS 15.4, *)) [WKWebExtension extensionWithResourceBaseURL:[self lieu:n] completionHandler:^(WKWebExtension *x, NSError *e) {
        if (!x) { NSLog(@"kumo : extension %@ %@", n, e.localizedDescription); return suite(); } WKWebExtensionContext *k = [[WKWebExtensionContext alloc] initForExtension:x]; k.uniqueIdentifier = [@"kumo-" stringByAppendingString:n]; k.hasAccessToPrivateData = YES; k.inspectable = YES;
        for (WKWebExtensionPermission p in x.requestedPermissions) [k setPermissionStatus:WKWebExtensionContextPermissionStatusGrantedExplicitly forPermission:p]; for (WKWebExtensionMatchPattern *p in x.allRequestedMatchPatterns) [k setPermissionStatus:WKWebExtensionContextPermissionStatusGrantedExplicitly forMatchPattern:p];
        NSError *f; if (![(WKWebExtensionController *)ctl loadExtensionContext:k error:&f]) { NSLog(@"kumo : extension %@ %@", n, f.localizedDescription); return suite(); } actives[n] = k; [ctl didOpenWindow:(id)self]; for (Onglet *o in self.onglets) [ctl didOpenTab:(id)o]; [ctl didFocusWindow:(id)self]; if (self.actuel) [ctl didActivateTab:(id)self.actuel previousActiveTab:nil];
        [k loadBackgroundContentWithCompletionHandler:^(NSError *e) { if (e) NSLog(@"kumo : extension %@ %@", n, e.localizedDescription); }]; suite();
    }];
}
- (void)bloquer:(NSString *)b {
    if (![@[ @"aucun", @"integre", @"ublock" ] containsObject:b] || ([b isEqual:@"ublock"] && ![self aExtension:@"ubol"])) return; [NSUserDefaults.standardUserDefaults setObject:b forKey:@"bloqueur"]; [NSUserDefaults.standardUserDefaults setBool:[b isEqual:@"aucun"] forKey:@"avecPubs"];
    for (Kumo *k in fenetres) { for (WKContentRuleList *l in k.regles) [k.conf.userContentController removeContentRuleList:l]; if ([b isEqual:@"integre"]) for (WKContentRuleList *l in k.regles) [k.conf.userContentController addContentRuleList:l]; [k scripts]; }
    void (^fini)(void) = ^{ for (Kumo *k in fenetres) { [k repandre]; if (k.actuel.hote) [k.actuel.web reload]; } };
    if ([b isEqual:@"ublock"]) return [self charger:@"ubol" suite:fini]; if (@available(macOS 15.4, *)) if (actives[@"ubol"]) { [ctl unloadExtensionContext:actives[@"ubol"] error:nil]; [actives removeObjectForKey:@"ubol"]; } fini();
}
// 10ten pèse sur chaque page : il n'est chargé que s'il est allumé.
- (void)basculerDixten {
    if (![self aExtension:@"10ten"]) return; BOOL b = !oui(@"dixten"); [NSUserDefaults.standardUserDefaults setBool:b forKey:@"dixten"]; void (^dire)(void) = ^{ for (Kumo *k in fenetres) { [k.barre habiller]; [k repandre]; } }; dire();
    if (b) return [self charger:@"10ten" suite:^{ self.dixten = actives[@"10ten"]; [self accorderDixten]; }];
    if (@available(macOS 15.4, *)) if (actives[@"10ten"]) { [ctl unloadExtensionContext:actives[@"10ten"] error:nil]; [actives removeObjectForKey:@"10ten"]; } self.dixten = nil; for (Kumo *k in fenetres) if (k.actuel.hote) [k.actuel.web reload];
}
// La petite fenêtre d'uBlock : ce qu'il attrape sur cette page, et ses réglages.
- (void)ouvrirUblock { if (@available(macOS 15.4, *)) { WKWebExtensionContext *k = actives[@"ubol"]; if (!k) return; Onglet *o = self.actuel; if (!o.hote) for (Onglet *x in self.onglets) if (x.hote && x.vu > (o.hote ? o.vu : 0)) o = x; [k performActionForTab:(id)o]; } }
- (void)webExtensionController:(id)c presentPopupForAction:(id)a forExtensionContext:(id)k completionHandler:(void (^)(NSError *))r { if (self != K) return [K webExtensionController:c presentPopupForAction:a forExtensionContext:k completionHandler:r]; if (@available(macOS 15.4, *)) { NSPopover *p = ((WKWebExtensionAction *)a).popupPopover; NSRect b = self.barre.bounds; [p showRelativeToRect:NSMakeRect(b.size.width - 57, b.size.height - 58, 42, 42) ofView:self.barre preferredEdge:NSRectEdgeMinY]; r(nil); } }
- (void)webExtensionController:(id)c openNewTabUsingConfiguration:(id)q forExtensionContext:(id)k completionHandler:(void (^)(id, NSError *))r { if (self != K) return [K webExtensionController:c openNewTabUsingConfiguration:q forExtensionContext:k completionHandler:r]; if (@available(macOS 15.4, *)) { NSURL *u = ((WKWebExtensionTabConfiguration *)q).url; if (!u) return r(nil, nil); if ([u.scheme hasPrefix:@"http"]) { [self ouvrir:u actif:YES]; return r(self.actuel, nil); }
    Onglet *o = [Onglet new]; o.url = u; WKWebViewConfiguration *x = ((WKWebExtensionContext *)k).webViewConfiguration; x.applicationNameForUserAgent = self.conf.applicationNameForUserAgent; o.conf = x; [self.onglets addObject:o]; [self montrer:o]; r(o, nil); } } // une page de l'extension a besoin de sa propre configuration
- (void)webExtensionController:(id)c openOptionsPageForExtensionContext:(id)k completionHandler:(void (^)(NSError *))r { if (self != K) return [K webExtensionController:c openOptionsPageForExtensionContext:k completionHandler:r]; if (@available(macOS 15.4, *)) { Onglet *o = [Onglet new]; o.url = ((WKWebExtensionContext *)k).optionsPageURL; o.conf = ((WKWebExtensionContext *)k).webViewConfiguration; if (o.url) { [self.onglets addObject:o]; [self montrer:o]; } } r(nil); }
@end
