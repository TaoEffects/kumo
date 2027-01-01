#include <libproc.h>
#include <signal.h>
#include "securite.m"
// Kumo sur Mac, moteur Safari : la barre est la vraie (coquille/kumo/content/barre.js et kumo.css), posée dans une vue transparente au-dessus de la page.
// Sur iPad, rien de tout ça : la barre y reste dessinée par Core Animation, plus légère.
@interface Vitre : WKWebView @end
@implementation Vitre
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
@end

@interface Kumo (Mac)
- (void)preparer:(WKWebViewConfiguration *)c; - (void)cadre:(NSArray *)l trait:(NSArray *)t; - (void)contexte:(Onglet *)o; - (NSDictionary *)proposer:(NSString *)q; - (void)page:(NSString *)u; - (void)survol:(NSString *)u; - (void)encadrer; - (NSString *)fichierIcone:(NSString *)h; - (NSString *)icones_; - (void)garderIcone:(NSImage *)i pour:(NSString *)h; - (BOOL)image:(id<WKURLSchemeTask>)t; - (void)telechargement:(NSDictionary *)x id:(NSString *)i part:(id)p; - (void)demandes:(NSDictionary *)d; - (void)raconter:(NSDictionary *)x etat:(NSDictionary *)e; - (void)menusMac:(NSMenu *)b; - (void)soigner:(Onglet *)o;
@end
// Ne laisse dépasser la barre sur la page que lorsqu'un menu ou la recherche est ouvert.
@interface BarreWeb : NSView <WKScriptMessageHandler, WKScriptMessageHandlerWithReply, WKNavigationDelegate>
@property (weak) Kumo *k; @property Vitre *vue; @property NSString *etendue; @property NSArray<NSValue *> *zones; @property BOOL pret, prevu; @property NSEvent *appui; @property NSMutableArray<NSString *> *attente; @property (copy) void (^quandPret)(void);
@end
#define K self.k // chaque barre parle à sa fenêtre
@implementation BarreWeb
- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f]; self.wantsLayer = YES; self.layer.masksToBounds = YES; self.etendue = @"barre"; self.attente = [NSMutableArray new];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^NSEvent *(NSEvent *e) { if (e.window == self.window) { self.appui = e; if ([self.etendue isEqual:@"champ"] && ![self dedans:[self convertPoint:e.locationInWindow fromView:nil]]) [self js:@"pontFlou()"]; } return e; }];
    return self;
}
- (void)demarrer {
    WKWebViewConfiguration *c = [WKWebViewConfiguration new]; c.suppressesIncrementalRendering = YES; [K preparer:c]; [c.userContentController addScriptMessageHandler:self name:@"kumo"]; [c.userContentController addScriptMessageHandlerWithReply:self contentWorld:WKContentWorld.pageWorld name:@"questions"];
    self.vue = [[Vitre alloc] initWithFrame:self.bounds configuration:c]; self.vue.navigationDelegate = self; @try { [self.vue setValue:@NO forKey:@"drawsBackground"]; } @catch (NSException *e) {} self.vue.underPageBackgroundColor = NSColor.clearColor;
    [self addSubview:self.vue]; [self placer]; [self.vue loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"kumo://pages/barre.html"]]];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { self.pret = NO; self.etendue = @"barre"; [self placer]; [w reload]; }
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))d { d([a.request.URL.absoluteString hasPrefix:@"kumo://pages/barre.html"] ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel); }
- (CGFloat)haut { return HB + 2 * M; }
- (void)placer {
    NSRect r = self.superview.bounds; CGFloat h = [self.etendue isEqual:@"barre"] ? [self haut] : r.size.height; [CATransaction begin]; [CATransaction setDisableActions:YES];
    self.frame = NSMakeRect(0, r.size.height - h, r.size.width, h); self.vue.frame = NSMakeRect(0, h - r.size.height, r.size.width, r.size.height); [CATransaction commit];
}
- (BOOL)dedans:(NSPoint)p { CGFloat y = self.bounds.size.height - p.y; if (y <= [self haut] - M) return YES; for (NSValue *z in self.zones) if (NSPointInRect(NSMakePoint(p.x, y), z.rectValue)) return YES; return NO; }
- (NSView *)hitTest:(NSPoint)p { if ([self.etendue isEqual:@"champ"] && ![self dedans:[self convertPoint:p fromView:self.superview]]) return nil; return [super hitTest:p]; }
- (void)js:(NSString *)s { if (!self.pret) { [self.attente addObject:s]; return; } [self.vue evaluateJavaScript:s completionHandler:nil]; }
static NSString *json(id o) { return [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:o options:NSJSONWritingFragmentsAllowed error:nil] encoding:NSUTF8StringEncoding]; }

// ---- Ce que la barre dessinée sait faire, demandé ici à la vraie : elle compare et anime elle-même
- (NSDictionary *)etat {
    NSMutableArray *l = [NSMutableArray new]; NSMutableDictionary *(^un)(Onglet *) = ^(Onglet *o) { NSMutableDictionary *d = @{ @"id": @(o.numero), @"titre": o.nomAffiche ?: @"", @"url": o.url.absoluteString ?: @"", @"occupe": @(o.occupe), @"epingle": @(o.epingle) }.mutableCopy; if ([o.url.scheme isEqual:@"kumo"]) d[@"icone"] = [NSString stringWithFormat:@"kumo://pages/%@.svg", chat()]; else if (o.icone) d[@"icone"] = [@"page-icon:" stringByAppendingString:[NSString stringWithFormat:@"%@://%@/?%lx", o.url.scheme, o.url.host, (unsigned long)o.icone.hash]]; return d; };
    for (Onglet *o in K.onglets) { NSMutableDictionary *d = un(o); d[@"son"] = o.muet ? @2 : o.son ? @1 : @0; [l addObject:d]; } WKWebView *w = K.actuel.web;
    return @{ @"onglets": l, @"actuel": @(K.actuel.numero), @"recule": @(w.canGoBack), @"avance": @(w.canGoForward), @"zoom": @(loupe()), @"fenetres": @(fenetres.count), @"plein": @((K.fenetre.styleMask & NSWindowStyleMaskFullScreen) != 0) };
}
- (void)envoyer { if (self.prevu || !self.vue) return; self.prevu = YES; dispatch_async(dispatch_get_main_queue(), ^{ self.prevu = NO; [self js:[NSString stringWithFormat:@"pontEtat(%@)", json([self etat])]]; }); }
- (void)ranger:(BOOL)a { [self envoyer]; } - (void)habillerOnglet:(Onglet *)o { [self envoyer]; } - (void)grouper {} - (void)activite {}
- (void)habiller { if (!self.vue) return; [self js:[NSString stringWithFormat:@"pontReglages(%@)", json([K etat])]]; [self envoyer]; }
- (void)appeler:(NSString *)f { [self js:[NSString stringWithFormat:@"kumo.%@()", f]]; }

// ---- Ce que la barre demande
- (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m {
    if (![m.frameInfo.securityOrigin.protocol isEqual:@"kumo"] || ![m.body isKindOfClass:NSDictionary.class]) return; NSDictionary *d = m.body;
    if (d[@"erreur"]) { NSLog(@"kumo : barre %@", d[@"erreur"]); return; }
    if (d[@"pret"]) { self.pret = YES; NSArray *a = self.attente.copy; [self.attente removeAllObjects]; for (NSString *s in a) [self js:s]; if (self.quandPret) { self.quandPret(); self.quandPret = nil; } return; }
    if ([d[@"etendue"] isKindOfClass:NSString.class]) { self.etendue = d[@"etendue"]; NSMutableArray *z = [NSMutableArray new]; for (NSArray *r in [d[@"zones"] isKindOfClass:NSArray.class] ? d[@"zones"] : @[]) if ([r isKindOfClass:NSArray.class] && r.count == 4) [z addObject:[NSValue valueWithRect:NSMakeRect([r[0] doubleValue], [r[1] doubleValue], [r[2] doubleValue], [r[3] doubleValue])]]; self.zones = z; return [self placer]; }
    if (d[@"cadre"]) return [K cadre:d[@"cadre"] trait:d[@"trait"]];
    if (d[@"etat"]) return [self envoyer];
    if (d[@"focus"]) { [K.fenetre makeFirstResponder:[d[@"focus"] intValue] == 2 ? self.vue : K.actuel.web]; return; }
    Onglet *(^par)(id) = ^Onglet *(id n) { if ([n isKindOfClass:NSNumber.class]) for (Onglet *o in K.onglets) if (o.numero == [n integerValue]) return o; return nil; };
    Onglet *o; if ((o = par(d[@"choisir"]))) return [K montrer:o]; if ((o = par(d[@"fermer"]))) return [K fermer:o]; if ((o = par(d[@"contexte"]))) return [K contexte:o];
    if ((o = par(d[@"detacher"]))) return [K detacher:o x:[d[@"x"] doubleValue] y:[d[@"y"] doubleValue]]; if ((o = par(d[@"epingler"]))) return [K epingler:o];
    if ([d[@"ordre"] isKindOfClass:NSArray.class]) { NSMutableArray *l = [NSMutableArray new]; for (id n in d[@"ordre"]) { Onglet *x = par(n); if (x && ![l containsObject:x]) [l addObject:x]; } if (l.count == K.onglets.count) [K.onglets setArray:l]; else [self envoyer]; return [K garder]; }
    if ([d[@"zoom"] isKindOfClass:NSNumber.class]) return [K zoomerTout:[d[@"zoom"] doubleValue]];
    if ((o = par(d[@"muet"]))) { o.muet = !o.muet; SEL s = NSSelectorFromString(@"_setPageMuted:"); if ([o.web respondsToSelector:s]) ((void (*)(id, SEL, NSUInteger))[o.web methodForSelector:s])(o.web, s, o.muet ? 1 : 0); return [self envoyer]; }
    if ([d[@"bas"] isKindOfClass:NSNumber.class]) { K.bas = MAX(0, MIN(120, [d[@"bas"] doubleValue])); return [K arrondir:YES]; }
    if ([d[@"faire"] isEqual:@"glisser"]) { if (self.appui && NSEvent.pressedMouseButtons & 1) [K.fenetre performWindowDragWithEvent:self.appui]; return; }
    [K recevoir:d de:K.actuel.web];
}
- (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m replyHandler:(void (^)(id, NSString *))r {
    NSDictionary *d = [m.body isKindOfClass:NSDictionary.class] ? m.body : @{}; if (![m.frameInfo.securityOrigin.protocol isEqual:@"kumo"]) return r(nil, @"non");
    if ([d[@"trouver"] isKindOfClass:NSString.class]) { WKFindConfiguration *f = [WKFindConfiguration new]; f.backwards = [d[@"arriere"] boolValue]; return [K.actuel.web findString:d[@"trouver"] withConfiguration:f completionHandler:^(WKFindResult *x) { r(@(x.matchFound), nil); }]; }
    if (d[@"photo"]) { WKWebView *w = K.actuel.web; if (!w || w.hidden || w.bounds.size.width < 50) return r(nil, nil); WKSnapshotConfiguration *s = [WKSnapshotConfiguration new]; s.rect = NSMakeRect(0, 0, w.bounds.size.width, 74); s.snapshotWidth = @(MAX(20, round(w.bounds.size.width * .06 / MAX(1, self.window.backingScaleFactor)))); s.afterScreenUpdates = NO;
        return [w takeSnapshotWithConfiguration:s completionHandler:^(NSImage *i, NSError *e) { NSBitmapImageRep *b = i ? [NSBitmapImageRep imageRepWithData:i.TIFFRepresentation] : nil; r(b ? [@"data:image/png;base64," stringByAppendingString:[[b representationUsingType:NSBitmapImageFileTypePNG properties:@{}] base64EncodedStringWithOptions:0]] : nil, nil); }]; }
    r([d[@"q"] isKindOfClass:NSString.class] ? [K proposer:d[@"q"]] : @{}, nil);
}
@end

#undef K
#define BW ((BarreWeb *)(doigt ? nil : (id)self.barre)) // la barre de cette fenêtre-ci
@implementation Kumo (Mac)
// 120 images par seconde si l'écran le peut, comme côté Firefox : WebKit se limite à 60 hors de Safari. Réglage interne, sans garantie.
- (void)vite:(WKWebViewConfiguration *)c {
    if (essai() && NSProcessInfo.processInfo.environment[@"KUMO_60"]) return; // pour comparer
    @try { SEL l = NSSelectorFromString(@"_features"), p = NSSelectorFromString(@"_setEnabled:forFeature:"); if (![WKPreferences respondsToSelector:l] || ![c.preferences respondsToSelector:p]) return;
        for (id f in ((NSArray *(*)(id, SEL))[WKPreferences methodForSelector:l])(WKPreferences.class, l)) if ([[f valueForKey:@"key"] isEqual:@"PreferPageRenderingUpdatesNear60FPSEnabled"]) ((void (*)(id, SEL, BOOL, id))[c.preferences methodForSelector:p])(c.preferences, p, NO, f);
    } @catch (NSException *e) { NSLog(@"kumo : cadence %@", e.reason); }
}
- (void)preparer:(WKWebViewConfiguration *)c { for (NSString *s in @[ @"kumo", @"page-icon", @"moz-icon" ]) if (![c urlSchemeHandlerForURLScheme:s]) [c setURLSchemeHandler:self forURLScheme:s]; [self vite:c]; }
// Le cadre, exactement la couleur calculée par la feuille de style : un dégradé à 100°, et le filet autour de la page.
- (void)cadre:(NSArray *)l trait:(NSArray *)t {
    if (![l isKindOfClass:NSArray.class] || l.count != 3 || ![t isKindOfClass:NSArray.class] || t.count != 4) return; id (^k)(NSArray *, double) = ^id(NSArray *c, double a) { return (id)[NSColor colorWithSRGBRed:[c[0] doubleValue] / 255 green:[c[1] doubleValue] / 255 blue:[c[2] doubleValue] / 255 alpha:a].CGColor; };
    CALayer *v = self.fenetre.contentView.layer; if (!self.fond) { self.fond = [CAGradientLayer layer]; self.filet = [CALayer layer]; self.filet.borderWidth = 1; self.filet.cornerRadius = 19; self.filet.cornerCurve = kCACornerCurveContinuous; self.fond.zPosition = -2; self.filet.zPosition = -1; [v insertSublayer:self.fond atIndex:0]; [v insertSublayer:self.filet above:self.fond]; }
    [CATransaction begin]; [CATransaction setDisableActions:YES]; self.fond.colors = @[ k(l[0], 1), k(l[1], 1), k(l[2], 1) ]; self.filet.borderColor = (__bridge CGColorRef)k(t, [t[3] doubleValue] / 255); self.fenetre.backgroundColor = [NSColor colorWithCGColor:(__bridge CGColorRef)k(l[1], 1)]; [CATransaction commit]; [self encadrer];
}
- (void)encadrer {
    if (!self.fond) return; NSRect r = self.fenetre.contentView.bounds; CGFloat a = 100 * M_PI / 180, W = r.size.width, H = r.size.height, L = fabs(W * sin(a)) + fabs(H * cos(a)), x = sin(a) * L / 2 / W, y = cos(a) * L / 2 / H; [CATransaction begin]; [CATransaction setDisableActions:YES];
    self.fond.frame = r; self.fond.startPoint = CGPointMake(.5 - x, .5 - y); self.fond.endPoint = CGPointMake(.5 + x, .5 + y); self.filet.frame = NSInsetRect(self.page.frame, -1, -1); self.filet.hidden = (self.fenetre.styleMask & NSWindowStyleMaskFullScreen) != 0; [CATransaction commit];
}
// Recherche : une adresse ou une recherche d'abord, puis les onglets ouverts, les coups de cœur et l'historique.
- (NSDictionary *)proposer:(NSString *)q {
    NSString *t = [q stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet], *b = t.lowercaseString; NSMutableArray *l = [NSMutableArray new]; NSMutableSet *vus = [NSMutableSet new]; if (!b.length) return @{ @"liste": l };
    NSString *(^site)(NSString *) = ^(NSString *u) { NSString *h = [NSURL URLWithString:u].host ?: @""; return [h hasPrefix:@"www."] ? [h substringFromIndex:4] : h; }; NSArray *m = [b componentsSeparatedByString:@" "];
    BOOL (^va)(NSString *, NSString *) = ^BOOL(NSString *u, NSString *n) { NSString *x = [NSString stringWithFormat:@"%@ %@", u.stringByRemovingPercentEncoding ?: u, n].lowercaseString; for (NSString *w in m) if (w.length && ![x containsString:w]) return NO; return YES; };
    NSURL *a = adresse(t); BOOL recherche = [a.host isEqual:@"www.google.com"] && [a.path isEqual:@"/search"] && ![t hasPrefix:@"http"]; [l addObject:recherche ? @{ @"type": @"search", @"titre": t, @"texte": t } : @{ @"type": @"url", @"titre": t, @"url": a.absoluteString ?: t }];
    for (Onglet *o in self.onglets) if (o != self.actuel && o.hote && va(o.url.absoluteString, o.titre ?: @"") && ![vus containsObject:o.url.absoluteString]) { [vus addObject:o.url.absoluteString]; [l addObject:@{ @"type": @"switchtab", @"titre": o.nomAffiche, @"url": o.url.absoluteString, @"onglet": @(o.numero) }]; if (l.count > 3) break; }
    NSCountedSet *hotes = [NSCountedSet new]; BOOL simple = ![t containsString:@" "] && ![t containsString:@"/"];
    for (Carnet *c in @[ favoris, historique ]) for (NSArray *x in c.l) { NSString *u = x[0], *h = site(u); if (simple && [h hasPrefix:b]) [hotes addObject:h]; if (l.count < 8 && ![vus containsObject:u] && va(u, x[1])) { [vus addObject:u]; [l addObject:@{ @"type": @"history", @"titre": [x[1] length] ? x[1] : h, @"url": u, @"sous": h }]; } }
    NSString *mieux = nil; for (NSString *h in hotes) if (!mieux || [hotes countForObject:h] > [hotes countForObject:mieux] || ([hotes countForObject:h] == [hotes countForObject:mieux] && h.length < mieux.length)) mieux = h;
    return mieux ? @{ @"liste": l, @"complete": [mieux stringByAppendingString:@"/"] } : @{ @"liste": l };
}
// Un onglet qui joue du son le montre.
- (void)soigner:(Onglet *)o { if (@available(macOS 13.3, *)) o.web.inspectable = YES; if ([o.web respondsToSelector:NSSelectorFromString(@"_isPlayingAudio")]) @try { [o.web addObserver:self forKeyPath:@"_isPlayingAudio" options:0 context:(__bridge void *)o]; o.ecoute = YES; } @catch (NSException *e) {} }
- (void)menusMac:(NSMenu *)b {
    NSMenuItem *(^plus)(NSString *, NSString *, NSString *, NSString *, NSEventModifierFlags) = ^(NSString *m, NSString *t, NSString *s, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [[b itemWithTitle:m].submenu addItemWithTitle:t action:NSSelectorFromString(s) keyEquivalent:k]; i.keyEquivalentModifierMask = f; return i; }; NSEventModifierFlags C = NSEventModifierFlagCommand, S = NSEventModifierFlagShift, A = NSEventModifierFlagOption, T = NSEventModifierFlagControl;
    plus(@"Fichier", @"Nouvelle fenêtre", @"nouvelleFenetre", @"n", C); plus(@"Fichier", @"Fenêtre privée", @"fenetrePrivee", @"p", C | S); plus(@"Fichier", @"Fermer la fenêtre", @"fermerFenetre", @"w", C | S);
    plus(@"Kumo", @"Réduire", @"reduire", @"m", C); plus(@"Kumo", @"Masquer les autres", @"hideOtherApplications:", @"h", C | A); plus(@"Fichier", @"Imprimer…", @"imprimer", @"p", C); plus(@"Fichier", @"Partager…", @"partagerPage", @"", 0);
    plus(@"Édition", @"Occurrence suivante", @"trouverSuivant", @"g", C); plus(@"Édition", @"Occurrence précédente", @"trouverPrecedent", @"g", C | S); plus(@"Édition", @"Coller sans mise en forme", @"pasteAsPlainText:", @"v", C | S);
    plus(@"Page", @"Tout recharger", @"rechargerTout", @"r", C | S); plus(@"Page", @"Arrêter", @"arreter", @".", C); plus(@"Page", @"Revenir", @"reculer", @"\uF702", C); plus(@"Page", @"Avancer", @"avancer", @"\uF703", C); plus(@"Page", @"Inspecteur", @"inspecter", @"i", C | A); plus(@"Page", @"Agrandir", @"grand", @"=", C);
    plus(@"Page", @"Onglet suivant", @"suivant", @"\t", T); plus(@"Page", @"Onglet précédent", @"precedent", @"\t", T | S); for (int n = 1; n < 10; n++) { NSMenuItem *i = plus(@"Page", n == 9 ? @"Dernier onglet" : [NSString stringWithFormat:@"Onglet %d", n], @"numero:", [NSString stringWithFormat:@"%d", n], C); i.tag = n; i.hidden = YES; i.allowsKeyEquivalentWhenHidden = YES; }
}
- (void)numero:(NSMenuItem *)i { NSUInteger n = self.onglets.count; if (i.tag == 9) [self montrer:self.onglets.lastObject]; else if ((NSUInteger)i.tag <= n) [self montrer:self.onglets[i.tag - 1]]; }
- (void)imprimer { NSPrintOperation *p = [self.actuel.web printOperationWithPrintInfo:NSPrintInfo.sharedPrintInfo]; p.view.frame = self.actuel.web.bounds; [p runOperationModalForWindow:self.fenetre delegate:nil didRunSelector:NULL contextInfo:NULL]; }
- (void)trouverSuivant { [BW js:@"pontSuivant(false)"]; } - (void)trouverPrecedent { [BW js:@"pontSuivant(true)"]; }
- (void)inspecter { @try { id i = [self.actuel.web valueForKey:@"_inspector"]; SEL s = NSSelectorFromString(@"show"); if ([i respondsToSelector:s]) ((void (*)(id, SEL))[i methodForSelector:s])(i, s); } @catch (NSException *e) {} }
- (void)contexte:(Onglet *)o {
    NSMenu *m = [NSMenu new]; NSArray *L = @[ @[ mot(@"recharger"), ^{ [o.web reload]; } ], @[ mot(o.epingle ? @"desepingler" : @"epingler"), ^{ [self epingler:o]; } ], @[ mot(@"sortir"), ^{ NSPoint p = self.fenetre.frame.origin; [self detacher:o x:p.x + 60 y:NSScreen.screens[0].frame.size.height - p.y - self.fenetre.frame.size.height + 60]; } ], @[ mot(@"dupliquer"), ^{ [self montrer:o]; [self ouvrir:o.url actif:YES]; } ], @[], @[ mot(@"fermer"), ^{ [self fermer:o]; } ], @[ mot(@"fermerAutres"), ^{ [self montrer:o]; for (Onglet *x in self.onglets.copy) if (x != o && !x.epingle) [self fermer:x]; } ], @[ mot(@"rouvrir"), ^{ [self rouvrir]; } ] ];
    for (NSArray *x in L) { if (!x.count) { [m addItem:NSMenuItem.separatorItem]; continue; } NSMenuItem *i = [m addItemWithTitle:x[0] action:@selector(executer:) keyEquivalent:@""]; i.target = self; i.representedObject = x[1]; } [NSMenu popUpContextMenu:m withEvent:self.fenetre.currentEvent ?: NSApp.currentEvent forView:self.fenetre.contentView];
}
- (void)executer:(NSMenuItem *)i { ((void (^)(void))i.representedObject)(); }
// Une page de Kumo déjà ouverte revient devant, au lieu de s'ouvrir deux fois.
- (void)page:(NSString *)u { NSString *b = [u componentsSeparatedByString:@"#"][0]; NSURL *v = [NSURL URLWithString:u]; for (Onglet *o in self.onglets) if ([[o.url.absoluteString componentsSeparatedByString:@"#"][0] isEqual:b]) { [self montrer:o]; if (![o.url isEqual:v]) [o.web loadRequest:[NSURLRequest requestWithURL:v]]; return; } [self ouvrir:v actif:YES]; }
// Le lien survolé, en bas à gauche.
- (void)survol:(NSString *)u {
    if (!self.bulle) { NSTextField *t = [NSTextField labelWithString:@""]; t.font = [NSFont systemFontOfSize:13]; t.lineBreakMode = NSLineBreakByTruncatingMiddle; NSView *v = self.bulle = [NSView new]; v.wantsLayer = YES; v.layer.cornerRadius = 15; v.alphaValue = 0; [v addSubview:t]; [self.fenetre.contentView addSubview:v positioned:NSWindowAbove relativeTo:self.page]; }
    if (u.length) { NSTextField *t = self.bulle.subviews[0]; t.stringValue = [u.stringByRemovingPercentEncoding ?: u stringByReplacingOccurrencesOfString:@"https://" withString:@""]; t.textColor = couleur(ENCRE2); self.bulle.layer.backgroundColor = couleur(CARTE).CGColor; self.bulle.layer.borderWidth = 1; self.bulle.layer.borderColor = [couleur(ENCRE) colorWithAlphaComponent:.1].CGColor; [t sizeToFit]; CGFloat w = MIN(t.frame.size.width, MIN(620, self.page.frame.size.width * .56) - 28); t.frame = NSMakeRect(14, 7, w, 16); self.bulle.frame = NSMakeRect(self.page.frame.origin.x + 12, self.page.frame.origin.y + 12, w + 28, 30); }
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(voirBulle:) object:@1]; [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(voirBulle:) object:@0]; [self performSelector:@selector(voirBulle:) withObject:u.length ? @1 : @0 afterDelay:.12];
}
- (void)voirBulle:(NSNumber *)n { [NSAnimationContext runAnimationGroup:^(NSAnimationContext *x) { x.duration = .18; self.bulle.animator.alphaValue = n.doubleValue; } completionHandler:nil]; }
// Les icônes des sites, gardées d'une fois sur l'autre.
- (NSString *)icones_ { NSString *d = [[Carnet dossier] stringByAppendingPathComponent:@"icones"]; [NSFileManager.defaultManager createDirectoryAtPath:d withIntermediateDirectories:YES attributes:@{ NSFilePosixPermissions: @0700 } error:nil]; return d; }
- (NSString *)fichierIcone:(NSString *)h { NSMutableString *s = [NSMutableString new]; for (NSUInteger i = 0; i < h.length; i++) { unichar c = [h characterAtIndex:i]; [s appendFormat:isalnum(c) && c < 128 ? @"%C" : c == '.' || c == '-' ? @"%C" : @"_", c]; } return [[self icones_] stringByAppendingPathComponent:[s stringByAppendingString:@".png"]]; }
static NSData *png(NSImage *i, CGFloat c) { NSBitmapImageRep *b = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:c pixelsHigh:c bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0]; [NSGraphicsContext saveGraphicsState]; NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:b]; NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationHigh; [i drawInRect:NSMakeRect(0, 0, c, c)]; [NSGraphicsContext restoreGraphicsState]; return [b representationUsingType:NSBitmapImageFileTypePNG properties:@{}]; }
- (void)garderIcone:(NSImage *)i pour:(NSString *)h { if (i && h.length && !self.prive && self.conf.websiteDataStore.persistent) [png(i, 64) writeToFile:[self fichierIcone:h] atomically:YES]; }
// page-icon:adresse et moz-icon://fichier, pour les pages de Kumo seulement : un site ne doit pas pouvoir deviner où tu es allé.
- (BOOL)image:(id<WKURLSchemeTask>)t {
    NSURL *u = t.request.URL; BOOL site = [u.scheme isEqual:@"page-icon"]; if (!site && ![u.scheme isEqual:@"moz-icon"]) return NO;
    if (![t.request.mainDocumentURL.scheme isEqual:@"kumo"]) { [t didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNoPermissionsToReadFile userInfo:nil]]; return YES; }
    NSData *d = nil; if (site) { NSURL *v = [NSURL URLWithString:[u.absoluteString substringFromIndex:10]]; NSImage *i = [self.dessins objectForKey:v.host ?: @""]; d = i ? png(i, 64) : [NSData dataWithContentsOfFile:[self fichierIcone:v.host ?: @"_"]]; } else { NSString *n = [[u.absoluteString substringFromIndex:11] componentsSeparatedByString:@"?"][0].stringByRemovingPercentEncoding; d = png([NSWorkspace.sharedWorkspace iconForFileType:n.pathExtension.length ? n.pathExtension : @"public.data"], 64); }
    BOOL vide = !d; if (vide) { NSImage *g = [[NSImage imageWithSystemSymbolName:@"globe" accessibilityDescription:nil] imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithHierarchicalColor:couleur(ENCRE2)]]; d = png(g, 64); }
    [t didReceiveResponse:[[NSHTTPURLResponse alloc] initWithURL:u statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{ @"Content-Type": @"image/png", @"Access-Control-Allow-Origin": @"kumo://pages", @"Access-Control-Expose-Headers": @"x-vide", @"x-vide": vide ? @"1" : @"0" }]]; [t didReceiveData:d ?: NSData.data]; [t didFinish]; return YES;
}
- (void)telechargement:(NSDictionary *)x id:(NSString *)i part:(id)p { NSMutableDictionary *d = @{ @"id": i, @"chemin": x[@"fichier"] ?: @"" }.mutableCopy; if (p) d[@"part"] = p; if (x[@"fini"]) d[@"fini"] = @YES; if (x[@"erreur"]) d[@"erreur"] = x[@"erreur"]; for (Kumo *k in fenetres) [(BarreWeb *)k.barre js:[NSString stringWithFormat:@"pontTelechargement(%@)", json(d)]]; }
// Ouvrir, montrer, annuler : seulement des fichiers que Kumo a lui-même rangés, ou le dossier des téléchargements.
- (void)demandes:(NSDictionary *)d {
    if (d[@"erreur"]) NSLog(@"kumo : page %@", d[@"erreur"]);
    for (NSString *k in @[ @"lancer", @"montrer" ]) if ([d[k] isKindOfClass:NSString.class]) { if ([d[k] isEqual:@"TELECHARGEMENTS"]) return [self dossier]; for (NSDictionary *x in self.prises) if ([x[@"fichier"] isEqual:d[k]]) { NSURL *u = [NSURL fileURLWithPath:d[k]]; if ([k isEqual:@"lancer"]) [NSWorkspace.sharedWorkspace openURL:u]; else [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ u ]]; return; } }
    if ([d[@"copier"] isKindOfClass:NSString.class]) { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString:d[@"copier"] forType:NSPasteboardTypeString]; }
    if ([d[@"barre"] isKindOfClass:NSString.class] && [@[ @"ouvrirMenu", @"ouvrirAttraper", @"chercher" ] containsObject:d[@"barre"]]) [BW appeler:d[@"barre"]];
    for (NSMutableDictionary *x in self.prises.copy) { WKDownload *w = x[@"dl"]; NSString *i = w ? [NSString stringWithFormat:@"%p", w] : x[@"id"]; if ([d[@"annulerDl"] isEqual:i] && w) { [x removeObjectForKey:@"dl"]; [w cancel:^(NSData *r) { x[@"fini"] = @YES; x[@"erreur"] = @"annule"; [self telechargement:x id:i part:nil]; [self.prises removeObject:x]; }]; } if ([d[@"oublierDl"] isEqual:i]) [self.prises removeObject:x]; }
    if ([d[@"attraper"] isKindOfClass:NSString.class]) [self prendreVideo:[d[@"attraper"] isEqual:@"mp3"] ? @"mp3" : @"mp4" numero:d[@"numero"]];
    if (d[@"annuler"]) for (NSDictionary *x in self.prises) if ([x[@"numero"] isEqual:d[@"annuler"]] && x[@"tache"]) { ((NSMutableDictionary *)x)[@"annule"] = @YES; tuer(((NSTask *)x[@"tache"]).processIdentifier); }
}
- (void)raconter:(NSDictionary *)x etat:(NSDictionary *)e { if (x[@"numero"]) [BW js:[NSString stringWithFormat:@"pontTravail(%@, %@)", x[@"numero"], json(e)]]; }
// Un programme et tous ses enfants, figés d'abord pour qu'ils n'en lancent pas d'autres.
static void tuer(pid_t p) { if (p <= 1) return; kill(p, SIGSTOP); pid_t l[64]; int n = proc_listchildpids(p, l, sizeof l); for (int i = 0; i < MIN(n, 64); i++) tuer(l[i]); kill(p, SIGKILL); }
// Ce que dit yt-dlp, traduit en phrase de Kumo (les mêmes que côté Firefox).
static NSString *raison(NSString *t) {
    NSArray *S = @[ @[ @"\\bDRM\\b", @"protegee" ], @[ @"not a bot|captcha|unusual traffic", @"robot" ], @[ @"live event will begin|premieres in|is (currently )?(live|offline)|livestream", @"direct" ], @[ @"confirm your age|age.restricted|inappropriate for some", @"age" ], @[ @"private", @"privee" ], @[ @"(your|this) (country|location|region)|geo.?restrict", @"pays" ], @[ @"log.?in|sign.?in|cookies|members.only|registered users|subscribers|HTTP Error 401", @"compte" ], @[ @"No space left", @"place" ], @[ @"HTTP Error (404|410)|unavailable|removed|terminated|does not exist", @"disparue" ], @[ @"Unsupported URL|no (video|media|formats)|format is not available", @"rien" ], @[ @"HTTP Error (403|429)|forbidden", @"refus" ], @[ @"resolve|nodename|unreachable|refused|timed? ?out|reset by peer|Unable to (connect|download)|HTTP Error 5", @"internet" ] ];
    for (NSArray *x in S) if ([t rangeOfString:x[0] options:NSRegularExpressionSearch | NSCaseInsensitiveSearch].length) return x[1]; return @"rate";
}
@end
