// Kumo léger, pour iPad : l'interface de Kumo dessinée par Core Animation, sur un WebKit compilé pour A8.
// API publique de WKWebView seulement ; les protections de WebKit (bac à sable, TLS) restent par défaut.
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <CoreText/CoreText.h>
#import <QuartzCore/QuartzCore.h>
#import <sys/stat.h>

static const CGFloat M = 8, HB = 64, HO = 52, CREUX = 6; // marge, barre, onglet
static NSString *const ACCUEIL = @"kumo://pages/accueil.html";
static BOOL mesure;

#pragma mark - Couleurs et dessins
// fond, carte, encre, encre2, accent, masse, lentille, teinte
static NSDictionary<NSString *, NSArray<NSString *> *> *THEMES;
static NSString *theme(void) { NSString *t = [NSUserDefaults.standardUserDefaults stringForKey:@"theme"]; return THEMES[t] ? t : @"nuit"; }
static BOOL sombre(void) { return [[NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]] isEqual:NSAppearanceNameDarkAqua]; }
static NSString *hex(int i) { return [THEMES[theme()][sombre() ? 1 : 0] componentsSeparatedByString:@" "][i]; }
static NSColor *couleur(int i) { unsigned v = 0; [[NSScanner scannerWithString:[hex(i) substringFromIndex:1]] scanHexInt:&v]; return [NSColor colorWithSRGBRed:(v >> 16) / 255. green:(v >> 8 & 255) / 255. blue:(v & 255) / 255. alpha:1]; }
enum { FOND, CARTE, ENCRE, ENCRE2, ACCENT, MASSE, LENTILLE, TEINTE };
static NSColor *melange(NSColor *a, NSColor *b, CGFloat t) { return [a blendedColorWithFraction:t ofColor:b]; }
// macOS 12 ne sait pas ouvrir nos dessins SVG : on trace nous-mêmes leurs chemins (M L H V C A Q T Z, absolus ou relatifs).
static CGPathRef chemin(NSString *d) CF_RETURNS_RETAINED {
    CGMutablePathRef p = CGPathCreateMutable(); const char *c = d.UTF8String; char cmd = 0; CGFloat x = 0, y = 0, X = 0, Y = 0;
    #define SUIVANT() ({ while (*c == ' ' || *c == ',') c++; char *f; double v = strtod(c, &f); c = f; v; })
    while (*c) {
        while (*c == ' ' || *c == ',') c++; if (!*c) break; if (isalpha(*c)) cmd = *c++; else if (cmd == 'M') cmd = 'L'; else if (cmd == 'm') cmd = 'l';
        BOOL rel = islower(cmd); CGFloat bx = rel ? x : 0, by = rel ? y : 0;
        switch (toupper(cmd)) {
            case 'M': x = bx + SUIVANT(); y = by + SUIVANT(); X = x; Y = y; CGPathMoveToPoint(p, 0, x, y); break;
            case 'L': x = bx + SUIVANT(); y = by + SUIVANT(); CGPathAddLineToPoint(p, 0, x, y); break;
            case 'H': x = bx + SUIVANT(); CGPathAddLineToPoint(p, 0, x, y); break;
            case 'V': y = by + SUIVANT(); CGPathAddLineToPoint(p, 0, x, y); break;
            case 'C': { CGFloat a = bx + SUIVANT(), b = by + SUIVANT(), e = bx + SUIVANT(), f = by + SUIVANT(); x = bx + SUIVANT(); y = by + SUIVANT(); CGPathAddCurveToPoint(p, 0, a, b, e, f, x, y); break; }
            case 'A': { // arcs de cercle seulement
                CGFloat R = SUIVANT(); SUIVANT(); SUIVANT(); BOOL grand = SUIVANT(), sens = SUIVANT(); CGFloat x2 = bx + SUIVANT(), y2 = by + SUIVANT(), dx = x2 - x, dy = y2 - y, L = hypot(dx, dy); if (L < 1e-6) break; R = MAX(R, L / 2);
                CGFloat h = sqrt(MAX(0, R * R - L * L / 4)) * (grand == sens ? -1 : 1), cx = (x + x2) / 2 - h * dy / L, cy = (y + y2) / 2 + h * dx / L;
                CGPathAddArc(p, 0, cx, cy, R, atan2(y - cy, x - cx), atan2(y2 - cy, x2 - cx), !sens); x = x2; y = y2; break; }
            case 'Z': CGPathCloseSubpath(p); x = X; y = Y; break;
            default: return p;
        }
    }
    return p;
}
static id toile(CGFloat w, CGFloat h, void (^f)(CGContextRef)) { // repère du haut vers le bas, comme les SVG
    CGColorSpaceRef e = CGColorSpaceCreateWithName(kCGColorSpaceSRGB); CGContextRef c = CGBitmapContextCreate(0, ceil(w * 2), ceil(h * 2), 8, 0, e, (CGBitmapInfo)kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Host); CGColorSpaceRelease(e);
    CGContextTranslateCTM(c, 0, h * 2); CGContextScaleCTM(c, 2, -2); f(c); CGImageRef i = CGBitmapContextCreateImage(c); CGContextRelease(c); return CFBridgingRelease(i);
}
static void tracer(CGContextRef c, NSString *d, NSColor *k, CGFloat e) { CGPathRef p = chemin(d); CGContextAddPath(c, p); CGContextSetStrokeColorWithColor(c, k.CGColor); CGContextSetLineWidth(c, e); CGContextSetLineCap(c, kCGLineCapRound); CGContextSetLineJoin(c, kCGLineJoinRound); CGContextStrokePath(c); CGPathRelease(p); }
static id trace(NSString *d, NSColor *k, CGFloat e) { return toile(26, 26, ^(CGContextRef c) { CGContextScaleCTM(c, 26. / 24, 26. / 24); tracer(c, d, k, e); }); }
static NSColor *teinteHex(NSString *h) { unsigned v = 0; [[NSScanner scannerWithString:[h substringFromIndex:1]] scanHexInt:&v]; return [NSColor colorWithSRGBRed:(v >> 16) / 255. green:(v >> 8 & 255) / 255. blue:(v & 255) / 255. alpha:1]; }
static id ecrire(NSAttributedString *t, CGFloat h, CGFloat base) { // une ligne, sur une ligne de base fixe
    CGFloat w = MIN(ceil(t.size.width) + 2, 420); if (w < 3) return nil;
    return toile(w, h, ^(CGContextRef c) { CGContextTranslateCTM(c, 0, base); CGContextScaleCTM(c, 1, -1); CTLineRef l = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)t); CGContextSetTextPosition(c, 0, 0); CTLineDraw(l, c); CFRelease(l); });
}
static NSData *ressource(NSString *n) { return [NSData dataWithContentsOfFile:[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:n]]; }
static NSFont *serif(CGFloat t) { return [NSFont fontWithName:@"Newsreader-Regular_Medium" size:t] ?: [NSFont fontWithName:@"Newsreader" size:t] ?: [NSFont fontWithName:@"Georgia" size:t]; }

#pragma mark - Adresses et historique
static NSURL *adresse(NSString *s) {
    s = [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!s.length) return nil;
    NSURL *u = [NSURL URLWithString:s] ?: [NSURL URLWithString:[s stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~:/?#[]@!$&'()*+,;=%"]]];
    if ([@[ @"http", @"https", @"kumo", @"file" ] containsObject:u.scheme.lowercaseString ?: @""] && [s containsString:@"://"]) return u;
    BOOL local = [s hasPrefix:@"localhost"];
    if (![s containsString:@" "] && (local || [s rangeOfString:@"^[^/?#]+\\.[^/?#.\\d]{2,}([/:?#].*)?$" options:NSRegularExpressionSearch].length || [s rangeOfString:@"^\\d+(\\.\\d+){3}" options:NSRegularExpressionSearch].length)
        && (u = [NSURL URLWithString:[(local ? @"http://" : @"https://") stringByAppendingString:s]])) return u;
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://www.google.com/search"];
    c.queryItems = @[ [NSURLQueryItem queryItemWithName:@"q" value:s] ];
    return c.URL;
}

#pragma mark - Mémoire du navigateur : historique et favoris, en clair dans le dossier de l'app, jamais envoyés
@interface Carnet : NSObject @property NSMutableArray<NSArray *> *l; @property NSString *nom; @property BOOL sale; @end // [adresse, titre, date], le plus récent d'abord
@implementation Carnet
+ (NSString *)dossier { NSString *d = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES)[0] stringByAppendingPathComponent:@"Kumo léger"]; [NSFileManager.defaultManager createDirectoryAtPath:d withIntermediateDirectories:YES attributes:@{ NSFilePosixPermissions: @0700 } error:nil]; return d; }
- (instancetype)initAvec:(NSString *)n { self = [super init]; _nom = n; NSData *d = [NSData dataWithContentsOfFile:self.chemin]; id a = d ? [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil] : nil; _l = [a isKindOfClass:NSMutableArray.class] ? a : [NSMutableArray new]; return self; }
- (NSString *)chemin { return [[Carnet dossier] stringByAppendingPathComponent:[_nom stringByAppendingString:@".json"]]; }
- (NSData *)json { return [NSJSONSerialization dataWithJSONObject:_l options:0 error:nil]; }
- (void)ecrire { if (_sale) return; _sale = YES; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self poser]; }); }
- (void)poser { if (!_sale) return; _sale = NO; [self.json writeToFile:self.chemin options:NSDataWritingAtomic | NSDataWritingFileProtectionNone error:nil]; chmod(self.chemin.fileSystemRepresentation, 0600); }
- (void)enlever:(NSString *)u { NSUInteger i = [_l indexOfObjectPassingTest:^BOOL(NSArray *x, NSUInteger i, BOOL *s) { return [x[0] isEqual:u]; }]; if (i != NSNotFound) { [_l removeObjectAtIndex:i]; [self ecrire]; } }
- (BOOL)contient:(NSString *)u { for (NSArray *x in _l) if ([x[0] isEqual:u]) return YES; return NO; }
- (void)noter:(NSString *)u titre:(NSString *)t { if (!u.length || u.length > 2000) return; [self enlever:u]; [_l insertObject:@[ u, t ?: @"", @(round(NSDate.date.timeIntervalSince1970)) ] atIndex:0]; if (_l.count > 4000) [_l removeLastObject]; [self ecrire]; }
@end
static Carnet *historique, *favoris;

#pragma mark - Un onglet
@interface Onglet : NSObject
@property WKWebView *web; @property NSURL *url; @property NSString *titre; @property NSImage *icone; @property id etat; @property BOOL occupe; @property double vu;
@property CALayer *boite, *image, *croix, *nuage; @property CALayer *nom, *domaine; @property NSAttributedString *texteNom, *texteDomaine; @property CGFloat large, x;
@end
@implementation Onglet
- (NSString *)nomAffiche { NSString *t = self.titre.length ? self.titre : self.url.host ?: @"kumo."; return t; }
- (NSString *)hote { NSString *h = [self.url.scheme hasPrefix:@"http"] ? self.url.host : nil; return [h hasPrefix:@"www."] ? [h substringFromIndex:4] : h; }
@end

@class Barre;
@interface Kumo : NSObject <NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, WKURLSchemeHandler, WKDownloadDelegate, NSTextFieldDelegate>
@property NSWindow *fenetre; @property Barre *barre; @property NSView *page; @property NSMutableArray<Onglet *> *onglets; @property Onglet *actuel;
@property WKWebViewConfiguration *conf; @property NSMutableArray<WKContentRuleList *> *regles; @property NSTextField *champ; @property NSView *fondChamp; @property NSView *carte, *voile, *idees; @property NSArray<NSArray *> *trouves; @property NSInteger choisi; @property int telecharge; @property BOOL neuf;
- (void)ouvrir:(NSURL *)u actif:(BOOL)a; - (void)montrer:(Onglet *)o; - (void)fermer:(Onglet *)o; - (void)chercher; - (void)menu:(NSPoint)p; - (void)partager:(NSRect)r; - (void)prendre:(NSInteger)i;
@end
static Kumo *K;

#pragma mark - La barre : tout en calques, aucune vue par bouton
@interface Barre : NSView @end
@implementation Barre { CALayer *_verre, *_bulle, *_bande; CAGradientLayer *_lumiere; NSMutableDictionary<NSString *, CALayer *> *_boutons; NSPoint _bas; Onglet *_pris; NSString *_appuye; CGFloat _decale, _ecart, _total; BOOL _glisse; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f]; self.wantsLayer = YES; self.layer.masksToBounds = NO;
    _verre = [CALayer layer]; _verre.cornerRadius = HB / 2; _verre.borderWidth = 1;
    _lumiere = [CAGradientLayer layer]; _lumiere.cornerRadius = HB / 2;
    _bande = [CALayer layer]; _bande.masksToBounds = YES; _bulle = [CALayer layer]; _bulle.cornerRadius = HO / 2; _bulle.cornerCurve = kCACornerCurveContinuous;
    for (CALayer *c in @[ _verre, _lumiere, _bande ]) [self.layer addSublayer:c];
    [_bande addSublayer:_bulle]; _boutons = [NSMutableDictionary new];
    for (NSString *n in @[ @"fermer", @"reduire", @"agrandir", @"retour", @"avancer", @"plus", @"recharger", @"partager", @"attraper", @"points" ]) { CALayer *c = [CALayer layer]; c.contentsGravity = kCAGravityCenter; c.contentsScale = 2; c.cornerRadius = 24; _boutons[n] = c; [self.layer addSublayer:c]; }
    return self;
}
- (void)viewDidChangeEffectiveAppearance { [self habiller]; }
- (void)habiller {
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    NSColor *barre = melange(couleur(MASSE), couleur(FOND), .18), *bulle = melange(couleur(LENTILLE), couleur(MASSE), .2);
    self.window.backgroundColor = melange(couleur(FOND), couleur(TEINTE), .22); self.layer.backgroundColor = self.window.backgroundColor.CGColor;
    _verre.backgroundColor = barre.CGColor; _verre.borderColor = melange(barre, NSColor.whiteColor, sombre() ? .14 : .5).CGColor;
    _lumiere.colors = @[ (id)[NSColor colorWithWhite:1 alpha:sombre() ? .09 : .35].CGColor, (id)[NSColor colorWithWhite:1 alpha:0].CGColor ]; _lumiere.locations = @[ @0, @.6 ];
    _bulle.backgroundColor = bulle.CGColor;
    NSDictionary *T = @{ @"retour": @"M14 6.500 8.500 12l5.500 5.500", @"avancer": @"M10 6.500 15.500 12 10 17.500", @"plus": @"M12 6v12M6 12h12", @"recharger": @"M18.500 12a6.500 6.500 0 1 1-2.200-4.900M16.700 3.800v3.500h-3.500",
        @"partager": @"M12 14.500V4.500M8.500 7.500 12 4l3.500 3.500M6 12.500v4.500a3 3 0 0 0 3 3h6a3 3 0 0 0 3-3v-4.500", @"attraper": @"M12 4.500v9M8.500 10.500l3.500 3.500 3.500-3.500M5.500 14.500v2a3 3 0 0 0 3 3h7a3 3 0 0 0 3-3v-2" };
    [T enumerateKeysAndObjectsUsingBlock:^(NSString *n, NSString *d, BOOL *s) { self->_boutons[n].contents = trace(d, couleur(ENCRE), 1.5); }];
    _boutons[@"points"].contents = trace(@"M6.500 12h.01M12 12h.01M17.500 12h.01", couleur(ENCRE), 2.6);
    NSArray *F = @[ @[ @"fermer", @"#f4695f", @"M8 8l8 8M16 8l-8 8" ], @[ @"reduire", @"#f5bd4c", @"M7 12h10" ], @[ @"agrandir", @"#62c554", @"M8 13v3h3M16 11V8h-3" ] ];
    for (NSArray *f in F) _boutons[f[0]].contents = toile(26, 26, ^(CGContextRef c) { CGContextSetFillColorWithColor(c, teinteHex(f[1]).CGColor); CGContextFillEllipseInRect(c, CGRectMake(0, 0, 26, 26)); CGContextTranslateCTM(c, 1, 1); tracer(c, f[2], [NSColor colorWithWhite:0 alpha:.55], 2.1); });
    for (Onglet *o in K.onglets) [self habillerOnglet:o];
    [CATransaction commit]; [self ranger:NO];
}
- (void)creer:(Onglet *)o {
    o.boite = [CALayer layer]; o.image = [CALayer layer]; o.croix = [CALayer layer]; o.nom = [CALayer layer]; o.domaine = [CALayer layer];
    o.image.cornerRadius = 5; o.image.masksToBounds = YES; o.image.contentsGravity = kCAGravityResizeAspect; o.croix.contentsGravity = kCAGravityCenter; o.croix.contentsScale = 2;
    for (CALayer *t in @[ o.nom, o.domaine ]) { t.contentsScale = 2; t.contentsGravity = kCAGravityTopLeft; t.masksToBounds = YES; }
    for (CALayer *c in @[ o.image, o.nom, o.domaine, o.croix ]) [o.boite addSublayer:c];
    o.boite.opacity = 0; [_bande addSublayer:o.boite];
}
- (void)habillerOnglet:(Onglet *)o {
    BOOL s = o == K.actuel;
    o.texteNom = [[NSAttributedString alloc] initWithString:o.nomAffiche attributes:@{ NSFontAttributeName: serif(17), NSForegroundColorAttributeName: couleur(s ? ENCRE : ENCRE2) }];
    o.texteDomaine = [[NSAttributedString alloc] initWithString:o.hote ?: @"" attributes:@{ NSFontAttributeName: [NSFont systemFontOfSize:11.5], NSForegroundColorAttributeName: couleur(ENCRE2) }];
    o.nom.contents = ecrire(o.texteNom, 24, 18); o.domaine.contents = ecrire(o.texteDomaine, 16, 12);
    o.croix.contents = trace(@"M8 8l8 8M16 8l-8 8", couleur(ENCRE2), 1.6);
    o.image.contents = o.icone ?: (id)[[NSImage alloc] initWithData:ressource(@"icone.png")]; o.image.opacity = o.occupe ? 0 : 1;
    if (o.occupe && !o.nuage) [self nuage:o]; else if (!o.occupe && o.nuage) { [o.nuage removeFromSuperlayer]; o.nuage = nil; }
}
// Le nuage du logo : trois plis qui glissent, entièrement confiés au serveur de fenêtres.
- (void)nuage:(Onglet *)o {
    static NSDictionary *T; if (!T) T = @{ // fond, puis pour chaque pli : haut, bas, liseré
        @"nuit": @[ @"#5577da", @"#dbe7ff", @"#9db9ff", @"#eaf3ff", @"#a9c3ff", @"#6f95fb", @"#eaf3ff", @"#7ba0ff", @"#4467d8", @"#dbe7ff" ], @"ambre": @[ @"#d08568", @"#ffe9cf", @"#ffc79a", @"#fff4e4", @"#ffd1a0", @"#f2a071", @"#fff4e4", @"#f6ae7c", @"#cf7a62", @"#ffe9cf" ],
        @"sauge": @[ @"#6ea88a", @"#e6f6e6", @"#b4dcbd", @"#f3fcf2", @"#bfe3c5", @"#82bd99", @"#f3fcf2", @"#9bcfac", @"#5b9c7f", @"#e6f6e6" ], @"violette": @[ @"#8a6dda", @"#eee2ff", @"#cbb2ff", @"#f8f2ff", @"#d2bcff", @"#a586f2", @"#f8f2ff", @"#b699fa", @"#7d5fd8", @"#eee2ff" ] };
    NSArray *C = T[theme()]; CALayer *n = [CALayer layer]; n.frame = CGRectMake(11, (HO - 18.9) / 2, 27, 18.9); n.backgroundColor = teinteHex(C[0]).CGColor;
    CAShapeLayer *m = [CAShapeLayer layer]; CGAffineTransform e = CGAffineTransformMakeScale(.225, .225); CGPathRef g = chemin(@"M26 82C10 82 2 71 3 59C4 47 13 39 24 39C25 20 40 7 58 7C73 7 85 15 90 28C106 27 118 39 118 55C118 71 107 82 92 82Z"), q = CGPathCreateCopyByTransformingPath(g, &e); m.path = q; CGPathRelease(g); CGPathRelease(q); n.mask = m;
    for (int i = 0; i < 3; i++) {
        CGFloat Y = (CGFloat[]){ 37, 54, 68 }[i] * .225, A = (CGFloat[]){ 8, 7.5, 6 }[i] * .225; NSColor *h = teinteHex(C[1 + 3 * i]), *b = teinteHex(C[2 + 3 * i]), *l = teinteHex(C[3 + 3 * i]);
        CALayer *p = [CALayer layer]; p.anchorPoint = CGPointZero; p.frame = CGRectMake(0, 0, 54, 18.9); p.contentsScale = 2; [n addSublayer:p];
        p.contents = toile(54, 18.9, ^(CGContextRef c) {
            CGMutablePathRef o = CGPathCreateMutable(); for (int k = -2; k <= 110; k++) { CGFloat t = k / 54. ; CGFloat y = Y - A * sin(2 * M_PI * t + .42 * sin(2 * M_PI * t)); k == -2 ? CGPathMoveToPoint(o, 0, k / 2. * 1, y) : CGPathAddLineToPoint(o, 0, k / 2., y); }
            CGMutablePathRef f = CGPathCreateMutableCopy(o); CGPathAddLineToPoint(f, 0, 55, 20); CGPathAddLineToPoint(f, 0, -1, 20); CGPathCloseSubpath(f);
            CGContextSaveGState(c); CGContextAddPath(c, f); CGContextClip(c); CGGradientRef d = CGGradientCreateWithColors(0, (__bridge CFArrayRef) @[ (id)h.CGColor, (id)b.CGColor ], 0); CGContextDrawLinearGradient(c, d, CGPointMake(0, Y - A), CGPointMake(0, 18.9), kCGGradientDrawsAfterEndLocation); CGGradientRelease(d); CGContextRestoreGState(c);
            CGContextAddPath(c, o); CGContextSetStrokeColorWithColor(c, l.CGColor); CGContextSetLineWidth(c, .5); CGContextStrokePath(c); CGPathRelease(o); CGPathRelease(f); });
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position.x"]; a.fromValue = @0; a.toValue = @-27; a.duration = (double[]){ 3.4, 2.5, 1.9 }[i]; a.repeatCount = HUGE_VALF; [p addAnimation:a forKey:@"pli"];
    }
    o.nuage = n; [o.boite addSublayer:n];
}
- (void)layout { [super layout]; [self ranger:NO]; }
- (void)ranger:(BOOL)anime {
    CGFloat L = self.bounds.size.width - 2 * M; if (L < 300) return;
    [CATransaction begin]; [CATransaction setDisableActions:!anime]; [CATransaction setAnimationDuration:.34]; [CATransaction setAnimationTimingFunction:[CAMediaTimingFunction functionWithControlPoints:.22 :1 :.36 :1]];
    _verre.frame = _lumiere.frame = CGRectMake(M, M, L, HB);
    CGFloat x = M + 8, y = M + (HB - 48) / 2;
    for (NSString *n in @[ @"fermer", @"reduire", @"agrandir" ]) { _boutons[n].frame = CGRectMake(x, y, 42, 48); x += 42; }
    x += 4; for (NSString *n in @[ @"retour", @"avancer" ]) { _boutons[n].frame = CGRectMake(x, y, 44, 48); x += 44; }
    _boutons[@"retour"].opacity = K.actuel.web.canGoBack ? 1 : .3; _boutons[@"avancer"].opacity = K.actuel.web.canGoForward ? 1 : .3; _boutons[@"partager"].opacity = K.actuel.hote ? 1 : .3;
    CGFloat d = M + L - 8; for (NSString *n in @[ @"points", @"attraper", @"partager", @"recharger", @"plus" ]) { d -= 48; _boutons[n].frame = CGRectMake(d, y, 48, 48); }
    CGFloat B = d - x - 12; _bande.frame = CGRectMake(x + 6, M + CREUX, B, HO);
    // Chaque onglet prend la largeur de son nom ; s'ils débordent, ceux du fond se serrent.
    for (Onglet *o in K.onglets) if (!o.texteNom) [self habillerOnglet:o];
    CGFloat total = 0, souples = 0;
    for (Onglet *o in K.onglets) {
        BOOL s = o == K.actuel; CGFloat n = ceil(o.texteNom.size.width), h = s ? ceil(o.texteDomaine.size.width) : 0;
        o.large = s ? MIN(MAX(n, h), 210) + 48 + 42 : MIN(n, 170) + 48 + 12; total += o.large; if (!s) souples += o.large - 108 > 0 ? o.large - 108 : 0;
    }
    if (total > B && souples > 0) { CGFloat k = MIN(1, (total - B) / souples); total = 0; for (Onglet *o in K.onglets) { if (o != K.actuel && o.large > 108) o.large -= (o.large - 108) * k; total += o.large; } }
    _total = total; CGFloat p = 0; for (Onglet *o in K.onglets) { o.x = p; p += o.large; }
    Onglet *a = K.actuel; if (anime && a) { if (a.x < _decale) _decale = a.x; if (a.x + a.large > _decale + B) _decale = a.x + a.large - B; } _decale = MAX(0, MIN(_decale, total - B));
    for (Onglet *o in K.onglets) {
        BOOL s = o == a; CGFloat px = _glisse && o == _pris ? _ecart : o.x - _decale;
        if (!o.boite) { [self creer:o]; [CATransaction begin]; [CATransaction setDisableActions:YES]; [self habillerOnglet:o]; o.boite.frame = CGRectMake(px, 0, o.large, HO); [CATransaction commit]; }
        o.boite.frame = CGRectMake(px, 0, o.large, HO); o.boite.opacity = 1; o.boite.zPosition = o == _pris ? 3 : 1;
        o.image.frame = CGRectMake(14, 16, 20, 20); CGFloat T = o.large - 48 - (s ? 42 : 10);
        o.nom.frame = CGRectMake(46, s && o.hote ? 6 : 14, T, 24); o.domaine.frame = CGRectMake(46, 30, T, 16); o.domaine.opacity = s && o.hote ? 1 : 0; [self fondre:o.nom large:T texte:ceil(o.texteNom.size.width)]; o.croix.frame = CGRectMake(o.large - 42, 7, 38, 38); o.croix.opacity = s ? .85 : 0;
    }
    if (a) { _bulle.frame = CGRectMake(a.boite.frame.origin.x, 0, a.large, HO); _bulle.zPosition = _glisse ? 2 : 0; }
    [CATransaction commit];
}
- (void)fondre:(CALayer *)t large:(CGFloat)L texte:(CGFloat)w { if (w <= L) { t.mask = nil; return; } CAGradientLayer *m = (CAGradientLayer *)t.mask; if (!m) { m = [CAGradientLayer layer]; m.startPoint = CGPointMake(0, .5); m.endPoint = CGPointMake(1, .5); m.colors = @[ (id)NSColor.blackColor.CGColor, (id)NSColor.blackColor.CGColor, (id)NSColor.clearColor.CGColor ]; t.mask = m; } m.frame = CGRectMake(0, 0, L, 24); m.locations = @[ @0, @(MAX(0, 1 - 22 / MAX(L, 1))), @1 ]; }
- (void)activite { _boutons[@"attraper"].backgroundColor = K.telecharge || K.neuf ? [couleur(ACCENT) colorWithAlphaComponent:.28].CGColor : nil; }
- (Onglet *)sous:(NSPoint)p { CGFloat x = p.x - _bande.frame.origin.x; if (x < 0 || x > _bande.frame.size.width) return nil; for (Onglet *o in K.onglets) if (x >= o.x - _decale && x < o.x - _decale + o.large) return o; return nil; }
- (void)mouseDown:(NSEvent *)e {
    NSPoint p = _bas = [self convertPoint:e.locationInWindow fromView:nil]; _pris = nil; _appuye = nil; _glisse = NO;
    for (NSString *n in _boutons) if (CGRectContainsPoint(CGRectInset(_boutons[n].frame, 0, -8), p) && _boutons[n].opacity > .5) { _appuye = n; _boutons[n].transform = CATransform3DMakeScale(.86, .86, 1); return; }
    Onglet *o = [self sous:p];
    if (o) { _pris = o; if (o != K.actuel) { [K montrer:o]; _appuye = @"montre"; } return; }
    if (!(K.fenetre.styleMask & NSWindowStyleMaskFullScreen)) [self.window performWindowDragWithEvent:e];
}
- (void)mouseDragged:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    if (!_pris || (!_glisse && fabs(p.x - _bas.x) < 18)) return;
    if (!_glisse) { _glisse = YES; _ecart = _pris.x - _decale; _bas.x = p.x - _ecart; }
    _ecart = MAX(-20, MIN(p.x - _bas.x, _bande.frame.size.width - _pris.large + 20));
    CGFloat c = _ecart + _decale + _pris.large / 2; NSUInteger i = [K.onglets indexOfObject:_pris], j = i;
    for (NSUInteger k = 0; k < K.onglets.count; k++) { Onglet *o = K.onglets[k]; if (k < i && c < o.x + o.large / 2) { j = k; break; } if (k > i && c > o.x + o.large / 2) j = k; }
    if (j != i) { [K.onglets removeObjectAtIndex:i]; [K.onglets insertObject:_pris atIndex:j]; [self ranger:YES]; }
    [CATransaction begin]; [CATransaction setDisableActions:YES]; CGRect r = _pris.boite.frame; r.origin.x = _ecart; _pris.boite.frame = r; _bulle.frame = CGRectMake(_ecart, 0, _pris.large, HO); [CATransaction commit];
}
- (void)mouseUp:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    if (_appuye && _boutons[_appuye]) {
        CALayer *b = _boutons[_appuye]; b.transform = CATransform3DIdentity; if (!CGRectContainsPoint(CGRectInset(b.frame, -12, -14), p)) return; NSString *n = _appuye; WKWebView *w = K.actuel.web;
        if ([n isEqual:@"fermer"]) [NSApp terminate:nil]; else if ([n isEqual:@"reduire"]) [self.window miniaturize:nil]; else if ([n isEqual:@"agrandir"]) [self.window toggleFullScreen:nil];
        else if ([n isEqual:@"retour"]) [w goBack]; else if ([n isEqual:@"avancer"]) [w goForward]; else if ([n isEqual:@"plus"]) [K ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; else if ([n isEqual:@"recharger"]) w.loading ? [w stopLoading] : (void)[w reload];
        else if ([n isEqual:@"partager"]) [K partager:b.frame]; else if ([n isEqual:@"points"]) [K menu:NSMakePoint(CGRectGetMaxX(b.frame) - 250, M + HB + 8)];
        else if ([n isEqual:@"attraper"]) { K.neuf = NO; [self activite]; [NSWorkspace.sharedWorkspace openURL:[NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask][0]]; }
        return;
    }
    if (_glisse) { _glisse = NO; _pris = nil; [self ranger:YES]; return; }
    if (_pris && _pris == K.actuel) { CGFloat x = p.x - _bande.frame.origin.x + _decale - _pris.x; if (x > _pris.large - 42) [K fermer:_pris]; else if (!_appuye) [K chercher]; }
    _pris = nil;
}
- (void)scrollWheel:(NSEvent *)e { CGFloat d = fabs(e.scrollingDeltaX) > fabs(e.scrollingDeltaY) ? e.scrollingDeltaX : e.scrollingDeltaY; _decale = MAX(0, MIN(_decale - d, _total - _bande.frame.size.width)); [self ranger:NO]; }
@end

#pragma mark - Le menu de Kumo
@interface Voile : NSView @end
@implementation Voile - (void)mouseDown:(NSEvent *)e { [K performSelector:@selector(finMenu)]; } - (void)rightMouseDown:(NSEvent *)e { [K performSelector:@selector(finMenu)]; } @end
@interface Carte : NSView @property NSArray<NSArray *> *lignes; - (CGFloat)hauteur; - (void)habiller; @end
@implementation Carte { CALayer *_survol; NSTrackingArea *_zone; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (CGFloat)hauteur { return 16 + 50 * self.lignes.count; }
- (void)habiller {
    self.wantsLayer = YES; CALayer *L = self.layer; L.sublayers = nil; L.cornerRadius = 26; L.cornerCurve = kCACornerCurveContinuous; L.backgroundColor = melange(couleur(CARTE), couleur(TEINTE), .05).CGColor; L.borderWidth = 1; L.borderColor = [couleur(ENCRE) colorWithAlphaComponent:.1].CGColor;
    _survol = [CALayer layer]; _survol.cornerRadius = 18; _survol.backgroundColor = [couleur(ENCRE) colorWithAlphaComponent:.08].CGColor; _survol.opacity = 0; [L addSublayer:_survol];
    [self.lignes enumerateObjectsUsingBlock:^(NSArray *l, NSUInteger i, BOOL *s) {
        CGFloat y = 8 + 50 * i; void (^pose)(id, CGRect) = ^(id img, CGRect f) { CALayer *c = [CALayer layer]; c.contents = img; c.contentsScale = 2; c.contentsGravity = kCAGravityCenter; c.frame = f; [L addSublayer:c]; };
        NSDictionary *A = @{ NSFontAttributeName: [NSFont systemFontOfSize:16], NSForegroundColorAttributeName: couleur(ENCRE) };
        if ([l[0] isEqual:@"zoom"]) {
            pose(trace(@"M6.500 12h11", couleur(ENCRE), 1.5), CGRectMake(8, y, 92, 50)); pose(trace(@"M12 6.500v11M6.500 12h11", couleur(ENCRE), 1.5), CGRectMake(192, y, 92, 50));
            pose(ecrire([[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%.0f %%", K.actuel.web.pageZoom * 100] attributes:A], 24, 18), CGRectMake(100, y, 92, 50));
        } else if ([l[0] isEqual:@"themes"]) {
            [@[ @"nuit", @"ambre", @"sauge", @"violette" ] enumerateObjectsUsingBlock:^(NSString *t, NSUInteger k, BOOL *s) { CALayer *r = [CALayer layer]; BOOL ici = [t isEqual:theme()]; r.frame = CGRectMake(14 + 66 * k, y + 5, 62, 40); r.cornerRadius = 20; r.backgroundColor = ici ? melange(couleur(LENTILLE), couleur(CARTE), .3).CGColor : nil; CALayer *o = [CALayer layer]; o.frame = CGRectMake(20, 9, 22, 22); o.cornerRadius = 11; o.backgroundColor = teinteHex(@[ @"#4a63d8", @"#f0a05e", @"#79b696", @"#9161f4" ][k]).CGColor; [r addSublayer:o]; [L addSublayer:r]; }];
        } else {
            pose(trace(l[1], couleur(ACCENT), 1.5), CGRectMake(18, y, 26, 50)); NSAttributedString *t = [[NSAttributedString alloc] initWithString:l[0] attributes:A]; pose(ecrire(t, 24, 18), CGRectMake(58, y, ceil(t.size.width) + 2, 50));
            if (l.count > 3) { CALayer *b = [CALayer layer], *p = [CALayer layer]; BOOL oui = [l[3] boolValue]; b.frame = CGRectMake(236, y + 13, 40, 24); b.cornerRadius = 12; b.backgroundColor = (oui ? couleur(ACCENT) : [couleur(ENCRE) colorWithAlphaComponent:.16]).CGColor; p.frame = CGRectMake(oui ? 18 : 2, 2, 20, 20); p.cornerRadius = 10; p.backgroundColor = NSColor.whiteColor.CGColor; [b addSublayer:p]; [L addSublayer:b]; }
        }
    }];
}
- (void)updateTrackingAreas { [super updateTrackingAreas]; if (_zone) [self removeTrackingArea:_zone]; [self addTrackingArea:_zone = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow owner:self userInfo:nil]]; }
- (NSInteger)rang:(NSEvent *)e { NSPoint p = [self convertPoint:e.locationInWindow fromView:nil]; NSInteger i = floor((p.y - 8) / 50); return i >= 0 && i < (NSInteger)self.lignes.count ? i : -1; }
- (void)mouseMoved:(NSEvent *)e { NSInteger i = [self rang:e]; BOOL simple = i >= 0 && self.lignes[i].count > 1; [CATransaction begin]; [CATransaction setDisableActions:YES]; if (simple) _survol.frame = CGRectMake(8, 8 + 50 * i, 276, 50); _survol.opacity = simple; [CATransaction commit]; }
- (void)mouseExited:(NSEvent *)e { _survol.opacity = 0; }
- (void)mouseDown:(NSEvent *)e { [self mouseMoved:e]; }
- (void)mouseUp:(NSEvent *)e {
    NSInteger i = [self rang:e]; if (i < 0) return; NSArray *l = self.lignes[i]; CGFloat x = [self convertPoint:e.locationInWindow fromView:nil].x;
    if ([l[0] isEqual:@"zoom"]) { WKWebView *w = K.actuel.web; w.pageZoom = x < 100 ? MAX(.5, w.pageZoom - .1) : x > 192 ? MIN(3, w.pageZoom + .1) : 1; return [self habiller]; }
    if ([l[0] isEqual:@"themes"]) { [K performSelector:@selector(theme:) withObject:@[ @"nuit", @"ambre", @"sauge", @"violette" ][MAX(0, MIN(3, (int)((x - 14) / 66)))]]; return [self habiller]; }
    [K performSelector:@selector(finMenu)];
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [K performSelector:NSSelectorFromString(l[2])];
}
@end

@interface Idees : NSView - (void)habiller; @end
@implementation Idees
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)habiller {
    self.wantsLayer = YES; CALayer *L = self.layer; L.sublayers = nil; L.cornerRadius = 26; L.cornerCurve = kCACornerCurveContinuous; L.backgroundColor = melange(couleur(CARTE), couleur(TEINTE), .05).CGColor; L.borderWidth = 1; L.borderColor = [couleur(ENCRE) colorWithAlphaComponent:.1].CGColor;
    [K.trouves enumerateObjectsUsingBlock:^(NSArray *x, NSUInteger i, BOOL *s) {
        CGFloat y = 6 + 52 * i; if ((NSInteger)i == K.choisi) { CALayer *c = [CALayer layer]; c.frame = CGRectMake(6, y, self.bounds.size.width - 12, 52); c.cornerRadius = 20; c.backgroundColor = [couleur(ENCRE) colorWithAlphaComponent:.08].CGColor; [L addSublayer:c]; }
        CALayer *(^pose)(NSString *, NSFont *, NSColor *, CGFloat, CGFloat, CGFloat) = ^(NSString *t, NSFont *p, NSColor *k, CGFloat Y, CGFloat h, CGFloat b) { CALayer *c = [CALayer layer]; c.contentsScale = 2; c.contentsGravity = kCAGravityTopLeft; c.masksToBounds = YES; c.contents = ecrire([[NSAttributedString alloc] initWithString:t attributes:@{ NSFontAttributeName: p, NSForegroundColorAttributeName: k }], h, b); c.frame = CGRectMake(22, Y, self.bounds.size.width - 44, h); [L addSublayer:c]; return c; };
        pose(x[1], [NSFont systemFontOfSize:15.5], couleur(ENCRE), y + 6, 22, 16); pose(x[2], [NSFont systemFontOfSize:12], couleur(ENCRE2), y + 28, 16, 12);
    }];
}
- (void)mouseDown:(NSEvent *)e { NSInteger i = floor(([self convertPoint:e.locationInWindow fromView:nil].y - 6) / 52); [K prendre:i]; }
@end

#pragma mark - L'application
@implementation Kumo
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    CTFontManagerRegisterFontsForURL((__bridge CFURLRef)[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"pages/Newsreader.ttf"], kCTFontManagerScopeProcess, NULL);
    historique = [[Carnet alloc] initAvec:@"historique"]; favoris = [[Carnet alloc] initAvec:@"favoris"];
    self.onglets = [NSMutableArray new]; self.regles = [NSMutableArray new];
    self.fenetre = [[NSWindow alloc] initWithContentRect:NSScreen.mainScreen.visibleFrame styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
    NSWindow *f = self.fenetre; f.titlebarAppearsTransparent = YES; f.titleVisibility = NSWindowTitleHidden; f.delegate = self; f.releasedWhenClosed = NO; f.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary; f.title = @"kumo.";
    for (int b = 0; b < 3; b++) [f standardWindowButton:b].hidden = YES;
    NSView *v = f.contentView; v.wantsLayer = YES; NSRect r = v.bounds;
    self.barre = [[Barre alloc] initWithFrame:NSMakeRect(0, r.size.height - HB - 2 * M, r.size.width, HB + 2 * M)]; self.barre.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    self.page = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, r.size.width, r.size.height - HB - 2 * M)]; self.page.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.page.wantsLayer = YES;
    [v addSubview:self.page]; [v addSubview:self.barre]; [self menus];
    WKWebViewConfiguration *c = self.conf = [WKWebViewConfiguration new]; c.applicationNameForUserAgent = @"Version/17.6 Safari/605.1.15"; c.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    if ([NSProcessInfo.processInfo.arguments filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH '--'"]].count) c.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore; // essais : aucune trace
    @try { // réglages internes de WebKit, sans garantie : s'ils manquent, on s'en passe
        id g = [NSClassFromString(@"_WKProcessPoolConfiguration") new]; [g setValue:@NO forKey:@"prewarmsProcessesAutomatically"]; [g setValue:@NO forKey:@"usesWebProcessCache"]; [g setValue:@NO forKey:@"pageCacheEnabled"];
        SEL s = NSSelectorFromString(@"_initWithConfiguration:"); WKProcessPool *p = [WKProcessPool alloc]; if (g && [p respondsToSelector:s]) c.processPool = ((id (*)(id, SEL, id))[p methodForSelector:s])(p, s, g);
    } @catch (NSException *e) { NSLog(@"kumo : mémoire %@", e.reason); }
    [c setURLSchemeHandler:self forURLScheme:@"kumo"]; [c.userContentController addScriptMessageHandler:self name:@"kumo"]; if (@available(macOS 12.3, *)) c.preferences.elementFullscreenEnabled = YES;
    [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[[NSString alloc] initWithData:ressource(@"youtube.js") encoding:NSUTF8StringEncoding] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO]];
    [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[[NSString alloc] initWithData:ressource(@"leger.js") encoding:NSUTF8StringEncoding] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO inContentWorld:WKContentWorld.defaultClientWorld]];
    [self.barre habiller]; [f makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
    if ([NSUserDefaults.standardUserDefaults boolForKey:@"plein"]) [f toggleFullScreen:nil];
    dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0, DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL, dispatch_get_main_queue());
    dispatch_source_set_event_handler(s, ^{ (void)s; [self endormir:1]; }); dispatch_resume(s);
    // Les règles d'abord : rien ne se charge sans blocage. Déjà compilées, elles arrivent en un instant.
    self.choisi = -1;
    [self regler:^{
        NSArray *a = NSProcessInfo.processInfo.arguments; NSUInteger i = [a indexOfObject:@"--mesure"];
        if ([a containsObject:@"--pubs"]) { mesure = YES; return [self essaiPubs]; }
        if ([a containsObject:@"--reste"]) { mesure = YES; return [self ouvrir:[NSURL URLWithString:a[[a indexOfObject:@"--reste"] + 1]] actif:YES]; } // une page, sans toucher à la session
        if ([a containsObject:@"--youtube"]) { mesure = YES; return [self essaiYoutube:a[[a indexOfObject:@"--youtube"] + 1]]; }
        if ([a containsObject:@"--demo"]) { mesure = YES; return [self demo]; }
        if (i != NSNotFound) { mesure = YES; [self mesurer:[a subarrayWithRange:NSMakeRange(i + 1, a.count - i - 1)].mutableCopy]; return; }
        NSArray *l = [NSUserDefaults.standardUserDefaults arrayForKey:@"session"]; NSUInteger k = [NSUserDefaults.standardUserDefaults integerForKey:@"actuel"];
        for (NSArray *x in l) { Onglet *o = [Onglet new]; o.url = [NSURL URLWithString:x[0]]; o.titre = x[1]; if (o.url) [self.onglets addObject:o]; }
        if (self.onglets.count) [self montrer:self.onglets[MIN(k, self.onglets.count - 1)]]; else [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES];
    }];
}
- (void)regler:(void (^)(void))suite {
    NSArray *f = [[NSFileManager.defaultManager contentsOfDirectoryAtPath:[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"filtres"] error:nil] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH 'pubs-'"]];
    NSString *v = NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"] ?: @"0"; WKContentRuleListStore *s = WKContentRuleListStore.defaultStore; NSDate *t = NSDate.date;
    __block NSUInteger i = 0; __block void (^un)(void); __block BOOL dit = NO; void (^fini)(void) = ^{ if (!dit) { dit = YES; suite(); } };
    un = ^{
        if (i >= f.count) { NSLog(@"kumo : %lu listes en %.1f s", self.regles.count, -t.timeIntervalSinceNow); fini(); un = nil; return; }
        NSString *n = f[i++], *cle = [NSString stringWithFormat:@"%@-%@", v, n];
        void (^pose)(WKContentRuleList *, NSError *) = ^(WKContentRuleList *l, NSError *e) { if (l) { [self.regles addObject:l]; if (![NSUserDefaults.standardUserDefaults boolForKey:@"avecPubs"]) [self.conf.userContentController addContentRuleList:l]; } else NSLog(@"kumo : règle %@ %@", n, e); dispatch_async(dispatch_get_main_queue(), un); };
        [s lookUpContentRuleListForIdentifier:cle completionHandler:^(WKContentRuleList *l, NSError *e) {
            if (l) return pose(l, nil);
            // Première fois seulement : on compile, une liste à la fois pour ménager la mémoire, sans faire attendre la fenêtre.
            fini(); dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ NSString *j = [NSString stringWithContentsOfFile:[NSString stringWithFormat:@"%@/filtres/%@", NSBundle.mainBundle.resourcePath, n] encoding:NSUTF8StringEncoding error:nil];
                dispatch_async(dispatch_get_main_queue(), ^{ [s compileContentRuleListForIdentifier:cle encodedContentRuleList:j completionHandler:pose]; }); });
        }];
    };
    un();
}
- (void)reveiller:(Onglet *)o {
    if (o.web) return;
    WKWebView *w = o.web = [[WKWebView alloc] initWithFrame:self.page.bounds configuration:self.conf]; w.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.navigationDelegate = self; w.UIDelegate = self; w.allowsBackForwardNavigationGestures = YES; w.allowsMagnification = YES;
    if (@available(macOS 12.0, *)) w.underPageBackgroundColor = couleur(FOND);
    for (NSString *k in @[ @"title", @"URL", @"loading", @"canGoBack", @"canGoForward" ]) [w addObserver:self forKeyPath:k options:0 context:(__bridge void *)o];
    if (o.etat) { w.interactionState = o.etat; o.etat = nil; } else [w loadRequest:[NSURLRequest requestWithURL:o.url]];
}
- (void)lacher:(Onglet *)o { if (!o.web) return; for (NSString *k in @[ @"title", @"URL", @"loading", @"canGoBack", @"canGoForward" ]) [o.web removeObserver:self forKeyPath:k context:(__bridge void *)o]; [o.web removeFromSuperview]; o.web = nil; o.occupe = NO; }
// Peu de pages vivantes à la fois ; les autres gardent leur historique et reviennent où elles en étaient.
- (void)endormir:(NSUInteger)garder {
    NSMutableArray *v = [NSMutableArray new]; for (Onglet *o in self.onglets) if (o.web && o != self.actuel && o.web.cameraCaptureState == 0 && o.web.microphoneCaptureState == 0) [v addObject:o];
    [v sortUsingComparator:^(Onglet *a, Onglet *b) { return a.vu < b.vu ? NSOrderedDescending : NSOrderedAscending; }];
    for (NSUInteger i = garder; i < v.count; i++) { Onglet *o = v[i]; o.etat = o.web.interactionState; [self lacher:o]; }
}
- (void)observeValueForKeyPath:(NSString *)k ofObject:(WKWebView *)w change:(NSDictionary *)c context:(void *)x {
    Onglet *o = (__bridge Onglet *)x; if (w.URL) o.url = w.URL; if (w.title.length) o.titre = w.title; BOOL avant = o.occupe; o.occupe = w.loading;
    if (!mesure && avant && !o.occupe && o.hote) [historique noter:o.url.absoluteString titre:o.titre];
    if ([k isEqual:@"URL"]) [self icone:o]; if ((avant && !o.occupe) || [k isEqual:@"title"]) [self garder];
    [self.barre habillerOnglet:o]; [self.barre ranger:YES];
}
- (void)icone:(Onglet *)o {
    static NSCache *c; if (!c) c = [NSCache new]; NSString *h = [o.url.scheme hasPrefix:@"http"] ? o.url.host : nil; if (!h) { o.icone = nil; return; }
    NSImage *i = [c objectForKey:h]; if (i) { o.icone = i; return; }
    NSURL *u = o.url; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        [o.web evaluateJavaScript:@"(()=>{const l=[...document.querySelectorAll('link[rel~=icon],link[rel=apple-touch-icon]')].filter(e=>!/svg/.test(e.type+e.href)).sort((a,b)=>Math.abs((parseInt(a.sizes?.value)||32)-64)-Math.abs((parseInt(b.sizes?.value)||32)-64));return l[0]?.href??location.origin+'/favicon.ico'})()" completionHandler:^(NSString *s, NSError *e) {
            NSURL *v = [s isKindOfClass:NSString.class] ? [NSURL URLWithString:s] : nil; if (![@[ @"https", @"http", @"data" ] containsObject:v.scheme ?: @""]) return;
            [[NSURLSession.sharedSession dataTaskWithURL:v completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { NSImage *g = d.length < 600000 ? [[NSImage alloc] initWithData:d] : nil; if (!g) return;
                dispatch_async(dispatch_get_main_queue(), ^{ [c setObject:g forKey:h]; if ([o.url.host isEqual:u.host]) { o.icone = g; [self.barre habillerOnglet:o]; } }); }] resume]; }]; });
}
- (void)garder { if (mesure) return; NSMutableArray *a = [NSMutableArray new]; for (Onglet *o in self.onglets) if (o.url) [a addObject:@[ o.url.absoluteString, o.titre ?: @"" ]]; [NSUserDefaults.standardUserDefaults setObject:a forKey:@"session"]; NSUInteger i = self.actuel ? [self.onglets indexOfObject:self.actuel] : 0; [NSUserDefaults.standardUserDefaults setInteger:i forKey:@"actuel"]; }
- (void)ouvrir:(NSURL *)u actif:(BOOL)a {
    Onglet *o = [Onglet new]; o.url = u; NSUInteger i = self.actuel ? [self.onglets indexOfObject:self.actuel] + 1 : self.onglets.count; if ([u.scheme isEqual:@"kumo"]) i = self.onglets.count;
    [self.onglets insertObject:o atIndex:i]; if (a) [self montrer:o]; else [self.barre ranger:YES]; [self garder];
}
- (void)montrer:(Onglet *)o {
    [self finMenu]; Onglet *v = self.actuel; self.actuel = o; o.vu = CACurrentMediaTime(); [self finChamp]; [self reveiller:o];
    if (o.web.superview != self.page) { o.web.frame = self.page.bounds; [self.page addSubview:o.web]; } o.web.hidden = NO; if (v != o) v.web.hidden = YES;
    [CATransaction begin]; [CATransaction setDisableActions:YES]; if (v) [self.barre habillerOnglet:v]; if (o.boite) [self.barre habillerOnglet:o]; [CATransaction commit];
    [self.barre ranger:YES]; [self.fenetre makeFirstResponder:o.web]; [self endormir:3]; [self garder];
}
- (void)fermer:(Onglet *)o {
    NSUInteger i = [self.onglets indexOfObject:o]; if (i == NSNotFound) return; if (self.onglets.count == 1) { [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; i = [self.onglets indexOfObject:o]; }
    [self.onglets removeObject:o]; CALayer *b = o.boite; b.opacity = 0; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [b removeFromSuperlayer]; });
    if (self.actuel == o) { self.actuel = nil; [self montrer:self.onglets[MIN(i, self.onglets.count - 1)]]; } [self lacher:o]; [self.barre ranger:YES]; [self garder];
}
#pragma mark Recherche
- (void)chercher {
    if (self.fondChamp) return; Onglet *o = self.actuel; NSRect b = [self.barre convertRect:o.boite.superlayer.frame toView:self.fenetre.contentView];
    CGFloat L = MIN(600, self.fenetre.frame.size.width - 40), x = MAX(20, MIN(b.origin.x + o.boite.frame.origin.x, self.fenetre.frame.size.width - L - 20));
    NSView *f = self.fondChamp = [[NSView alloc] initWithFrame:NSMakeRect(x, self.fenetre.contentView.bounds.size.height - M - CREUX - HO, L, HO)]; f.wantsLayer = YES; f.layer.cornerRadius = HO / 2; f.layer.backgroundColor = melange(couleur(MASSE), couleur(FOND), .35).CGColor; f.layer.borderWidth = 1.5; f.layer.borderColor = [couleur(ACCENT) colorWithAlphaComponent:.55].CGColor;
    f.autoresizingMask = NSViewMinYMargin; NSTextField *c = self.champ = [[NSTextField alloc] initWithFrame:NSMakeRect(22, 14, L - 44, 24)]; c.bezeled = NO; c.drawsBackground = NO; c.focusRingType = NSFocusRingTypeNone; c.font = [NSFont systemFontOfSize:17]; c.textColor = couleur(ENCRE); c.placeholderString = @"on va où ?"; c.delegate = self; c.cell.scrollable = YES; c.cell.wraps = NO;
    c.stringValue = [o.url.scheme isEqual:@"kumo"] ? @"" : (o.url.absoluteString.stringByRemovingPercentEncoding ?: o.url.absoluteString) ?: @""; [f addSubview:c]; [self.fenetre.contentView addSubview:f]; [self.fenetre makeFirstResponder:c]; [c selectText:nil]; ((NSTextView *)c.currentEditor).insertionPointColor = couleur(ACCENT);
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"]; a.fromValue = @0; a.duration = .12; [f.layer addAnimation:a forKey:nil];
}
- (void)controlTextDidChange:(NSNotification *)n {
    NSString *q = self.champ.stringValue.lowercaseString; NSMutableArray *t = [NSMutableArray new]; NSMutableSet *vus = [NSMutableSet new]; self.choisi = -1;
    if (q.length) for (Carnet *c in @[ favoris, historique ]) for (NSArray *x in c.l) { if (t.count >= 5) break; NSString *u = x[0]; if ([vus containsObject:u]) continue; NSString *h = [NSURL URLWithString:u].host ?: @""; if ([h hasPrefix:@"www."]) h = [h substringFromIndex:4]; if ([h hasPrefix:q] || [[x[1] lowercaseString] containsString:q] || (q.length > 3 && [u.lowercaseString containsString:q])) { [vus addObject:u]; [t addObject:@[ u, [x[1] length] ? x[1] : h, h ]]; } }
    self.trouves = t; [self proposer];
}
- (void)proposer {
    [self.idees removeFromSuperview]; self.idees = nil; if (!self.trouves.count) return; NSRect f = self.fondChamp.frame; CGFloat h = 12 + 52 * self.trouves.count;
    Idees *v = [[Idees alloc] initWithFrame:NSMakeRect(f.origin.x, f.origin.y - h - 6, f.size.width, h)]; v.autoresizingMask = NSViewMinYMargin; self.idees = v; [self.fenetre.contentView addSubview:v]; [v habiller];
}
- (void)prendre:(NSInteger)i { if (i < 0 || i >= (NSInteger)self.trouves.count) return; NSURL *u = [NSURL URLWithString:self.trouves[i][0]]; [self finChamp]; if (u) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; }
- (void)finChamp { NSView *f = self.fondChamp; if (!f) return; [self.idees removeFromSuperview]; self.idees = nil; self.trouves = nil; self.choisi = -1; self.fondChamp = nil; self.champ.delegate = nil; self.champ = nil; [f removeFromSuperview]; [self.fenetre makeFirstResponder:self.actuel.web]; }
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)s {
    if (s == @selector(moveDown:) || s == @selector(moveUp:)) { NSInteger n = self.trouves.count; if (!n) return NO; self.choisi = s == @selector(moveDown:) ? MIN(n - 1, self.choisi + 1) : MAX(-1, self.choisi - 1); [(Idees *)self.idees habiller]; return YES; }
    if (s == @selector(insertNewline:) && self.choisi >= 0) { NSInteger i = self.choisi; dispatch_async(dispatch_get_main_queue(), ^{ [self prendre:i]; }); return YES; }
    if (s == @selector(insertNewline:)) { NSURL *u = adresse(c.stringValue); dispatch_async(dispatch_get_main_queue(), ^{ [self finChamp]; if (u) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; }); return YES; }
    if (s == @selector(cancelOperation:)) { dispatch_async(dispatch_get_main_queue(), ^{ [self finChamp]; }); return YES; } return NO;
}
- (void)controlTextDidEndEditing:(NSNotification *)n { NSTextField *c = n.object; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 80 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (c == self.champ && !c.currentEditor) [self finChamp]; }); }
#pragma mark Pages de Kumo
- (void)webView:(WKWebView *)w startURLSchemeTask:(id<WKURLSchemeTask>)t {
    NSURL *u = t.request.URL; NSString *n = u.lastPathComponent, *p = [u.host isEqual:@"pages"] ? [@"pages" stringByAppendingPathComponent:n] : nil; NSData *d = p ? ressource(p) : nil;
    if ([u.host isEqual:@"donnees"] && [t.request.mainDocumentURL.scheme isEqual:@"kumo"]) d = [n hasPrefix:@"favoris"] ? favoris.json : historique.json;
    if (!d) return [t didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorFileDoesNotExist userInfo:nil]];
    NSString *m = @{ @"html": @"text/html", @"png": @"image/png", @"ttf": @"font/ttf", @"json": @"application/json" }[n.pathExtension] ?: @"application/octet-stream";
    if ([n.pathExtension isEqual:@"html"]) {
        NSMutableString *s = [[NSMutableString alloc] initWithData:d encoding:NSUTF8StringEncoding], *c = [NSMutableString new]; NSArray *N = @[ @"fond", @"carte", @"encre", @"encre2", @"accent", @"masse", @"lentille" ];
        for (int k = 0; k < 2; k++) { NSArray *v = [THEMES[theme()][k] componentsSeparatedByString:@" "]; [c appendString:k ? @"@media (prefers-color-scheme: dark) { :root {" : @":root {"]; for (int i = 0; i < 7; i++) [c appendFormat:@"--%@: %@;", N[i], v[i]]; unsigned x = 0; [[NSScanner scannerWithString:[v[7] substringFromIndex:1]] scanHexInt:&x]; [c appendFormat:@"--teinte: %u %u %u;}%@", x >> 16, x >> 8 & 255, x & 255, k ? @"}" : @""]; }
        [s replaceOccurrencesOfString:@"</style>" withString:[c stringByAppendingString:@"</style>"] options:0 range:NSMakeRange(0, s.length)]; d = [s dataUsingEncoding:NSUTF8StringEncoding];
    }
    [t didReceiveResponse:[[NSHTTPURLResponse alloc] initWithURL:u statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{ @"Content-Type": [m stringByAppendingString:@"; charset=utf-8"], @"Access-Control-Allow-Origin": @"kumo://pages" }]]; [t didReceiveData:d]; [t didFinish];
}
- (void)webView:(WKWebView *)w stopURLSchemeTask:(id<WKURLSchemeTask>)t {}
- (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m { if (![m.frameInfo.securityOrigin.protocol isEqual:@"kumo"]) return;
    if ([m.body isKindOfClass:NSDictionary.class]) { NSDictionary *d = m.body; if (d[@"enlever"]) [[d[@"de"] isEqual:@"favoris"] ? favoris : historique enlever:d[@"enlever"]]; if (d[@"vider"]) { [historique.l removeAllObjects]; [historique ecrire]; } if (!d[@"aller"]) return; }
    NSURL *u = adresse([m.body isKindOfClass:NSDictionary.class] ? m.body[@"aller"] : [m.body isKindOfClass:NSString.class] ? m.body : @""); if (u) [m.webView loadRequest:[NSURLRequest requestWithURL:u]]; }
#pragma mark Navigation
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))d {
    NSString *s = a.request.URL.scheme.lowercaseString; BOOL interne = [a.sourceFrame.securityOrigin.protocol isEqual:@"kumo"];
    if ([s isEqual:@"kumo"] && a.navigationType == WKNavigationTypeLinkActivated && !interne) return d(WKNavigationActionPolicyCancel);
    if (a.shouldPerformDownload) return d(WKNavigationActionPolicyDownload);
    if (a.navigationType == WKNavigationTypeLinkActivated && (a.modifierFlags & NSEventModifierFlagCommand || a.buttonNumber == 2)) { [self ouvrir:a.request.URL actif:NO]; return d(WKNavigationActionPolicyCancel); }
    d(WKNavigationActionPolicyAllow);
}
- (void)webView:(WKWebView *)w decidePolicyForNavigationResponse:(WKNavigationResponse *)r decisionHandler:(void (^)(WKNavigationResponsePolicy))d { NSString *c = [r.response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)r.response valueForHTTPHeaderField:@"Content-Disposition"] : nil; d(r.canShowMIMEType && ![c.lowercaseString hasPrefix:@"attachment"] ? WKNavigationResponsePolicyAllow : WKNavigationResponsePolicyDownload); }
- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(WKNavigation *)n withError:(NSError *)e {
    if (e.code == NSURLErrorCancelled || e.code == 102 || e.code == 204) return;
    NSString *t = [e.localizedDescription stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"];
    [w loadHTMLString:[NSString stringWithFormat:@"<meta name=color-scheme content='light dark'><title>oups</title><body style='margin:0;height:100vh;display:grid;place-items:center;text-align:center;font:17px -apple-system;background:%@;color:%@'><div><h1 style='font:450 34px Georgia'>cette page ne répond pas.</h1>%@</div>", hex(FOND), hex(ENCRE), t] baseURL:e.userInfo[NSURLErrorFailingURLErrorKey]];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { if (w == self.actuel.web) [w reload]; else for (Onglet *o in self.onglets) if (o.web == w) { o.etat = w.interactionState; [self lacher:o]; } }
- (WKWebView *)webView:(WKWebView *)w createWebViewWithConfiguration:(WKWebViewConfiguration *)c forNavigationAction:(WKNavigationAction *)a windowFeatures:(WKWindowFeatures *)f { if (a.request.URL.absoluteString.length && a.navigationType == WKNavigationTypeLinkActivated) [self ouvrir:a.request.URL actif:YES]; else if (a.request.URL.absoluteString.length && a.navigationType == WKNavigationTypeOther && w == self.actuel.web) [self ouvrir:a.request.URL actif:YES]; return nil; }
- (void)webView:(WKWebView *)w runJavaScriptAlertPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(void))d { NSAlert *a = [NSAlert new]; a.messageText = f.securityOrigin.host; a.informativeText = m; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(); }]; }
- (void)webView:(WKWebView *)w runJavaScriptConfirmPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(BOOL))d { NSAlert *a = [NSAlert new]; a.messageText = f.securityOrigin.host; a.informativeText = m; [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Annuler"]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(r == NSAlertFirstButtonReturn); }]; }
- (void)webView:(WKWebView *)w runJavaScriptTextInputPanelWithPrompt:(NSString *)m defaultText:(NSString *)t initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSString *))d { NSAlert *a = [NSAlert new]; a.messageText = f.securityOrigin.host; a.informativeText = m; NSTextField *c = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 280, 24)]; c.stringValue = t ?: @""; a.accessoryView = c; [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Annuler"]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(r == NSAlertFirstButtonReturn ? c.stringValue : nil); }]; }
- (void)webView:(WKWebView *)w runOpenPanelWithParameters:(WKOpenPanelParameters *)p initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSArray<NSURL *> *))d { NSOpenPanel *o = [NSOpenPanel openPanel]; o.allowsMultipleSelection = p.allowsMultipleSelection; o.canChooseDirectories = p.allowsDirectories; [o beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(r == NSModalResponseOK ? o.URLs : nil); }]; }
#pragma mark Téléchargements
- (void)webView:(WKWebView *)w navigationAction:(WKNavigationAction *)a didBecomeDownload:(WKDownload *)d { d.delegate = self; self.telecharge++; [self.barre activite]; }
- (void)webView:(WKWebView *)w navigationResponse:(WKNavigationResponse *)r didBecomeDownload:(WKDownload *)d { d.delegate = self; self.telecharge++; [self.barre activite]; }
- (void)download:(WKDownload *)d decideDestinationUsingResponse:(NSURLResponse *)r suggestedFilename:(NSString *)n completionHandler:(void (^)(NSURL *))f {
    NSURL *D = [NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask][0], *u = [D URLByAppendingPathComponent:n.lastPathComponent]; NSString *b = n.lastPathComponent.stringByDeletingPathExtension, *e = n.pathExtension;
    for (int i = 2; [NSFileManager.defaultManager fileExistsAtPath:u.path]; i++) u = [D URLByAppendingPathComponent:e.length ? [NSString stringWithFormat:@"%@ (%d).%@", b, i, e] : [NSString stringWithFormat:@"%@ (%d)", b, i]]; f(u);
}
- (void)downloadDidFinish:(WKDownload *)d { self.telecharge--; self.neuf = YES; [self.barre activite]; }
- (void)download:(WKDownload *)d didFailWithError:(NSError *)e resumeData:(NSData *)r { self.telecharge--; [self.barre activite]; }
#pragma mark Menus
- (void)partager:(NSRect)r { if (self.actuel.url) [[[NSSharingServicePicker alloc] initWithItems:@[ self.actuel.url ]] showRelativeToRect:r ofView:self.barre preferredEdge:NSRectEdgeMaxY]; }
- (void)menu:(NSPoint)p {
    if (self.carte) return [self finMenu];
    NSView *v = self.fenetre.contentView; Carte *c = [[Carte alloc] initWithFrame:NSZeroRect]; BOOL sans = [NSUserDefaults.standardUserDefaults boolForKey:@"avecPubs"], aime = self.actuel.hote && [favoris contient:self.actuel.url.absoluteString];
    c.lignes = @[ @[ @"zoom" ], @[ @"copier le lien", @"M10.500 13.500a3.500 3.500 0 0 0 5 0l3-3a3.500 3.500 0 0 0-5-5l-.8.8M13.500 10.500a3.500 3.500 0 0 0-5 0l-3 3a3.500 3.500 0 0 0 5 5l.8-.8", @"copier" ], @[ sans ? @"bloquer les pubs" : @"pubs bloquées", @"M12 4 6 6.200v5c0 4 2.500 7 6 8.300 3.500-1.300 6-4.300 6-8.300v-5z", @"pubs", @(!sans) ], @[ aime ? @"retirer des coups de cœur" : @"coup de cœur", @"M12 19c-5.500-3.800-7.500-6.500-7.500-9.300a3.900 3.900 0 0 1 7.500-1.600a3.900 3.900 0 0 1 7.500 1.600c0 2.800-2 5.500-7.500 9.300z", @"aimer" ], @[ @"mes coups de cœur", @"M8.500 5h7A1.500 1.500 0 0 1 17 6.500V19l-5-3.500L7 19V6.500A1.500 1.500 0 0 1 8.500 5z", @"voirFavoris" ], @[ @"traces de pattes", @"M12 4.500a7.500 7.500 0 1 0 0 15 7.500 7.500 0 0 0 0-15M12 8.500V12l2.500 1.500", @"voirHistorique" ], @[ @"téléchargements", @"M12 5v10M8 11.500l4 4 4-4M6 19.500h12", @"dossier" ], @[ @"themes" ] ];
    NSSize t = NSMakeSize(292, c.hauteur); c.frame = NSMakeRect(v.bounds.size.width - t.width - 18, v.bounds.size.height - HB - 2 * M - t.height - 4, t.width, t.height); c.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin;
    self.voile = [[Voile alloc] initWithFrame:v.bounds]; self.voile.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [v addSubview:self.voile]; [v addSubview:c]; self.carte = c; [c habiller];
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"]; a.fromValue = @0; a.duration = .11; [c.layer addAnimation:a forKey:nil];
}
- (void)finMenu { [self.carte removeFromSuperview]; [self.voile removeFromSuperview]; self.carte = nil; self.voile = nil; }
- (void)dossier { [NSWorkspace.sharedWorkspace openURL:[NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask][0]]; }
- (void)aimer { Onglet *o = self.actuel; if (!o.hote) return; NSString *u = o.url.absoluteString; [favoris contient:u] ? [favoris enlever:u] : [favoris noter:u titre:o.titre]; }
- (void)voir:(NSString *)v { NSURL *u = [NSURL URLWithString:[@"kumo://pages/biblio.html#" stringByAppendingString:v]]; if ([self.actuel.url.scheme isEqual:@"kumo"]) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; else [self ouvrir:u actif:YES]; }
- (void)voirFavoris { [self voir:@"favoris"]; } - (void)voirHistorique { [self voir:@"historique"]; }
- (void)normal { self.actuel.web.pageZoom = 1; }
- (void)copier { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString:self.actuel.url.absoluteString ?: @"" forType:NSPasteboardTypeString]; }
- (void)grand { self.actuel.web.pageZoom = MIN(3, self.actuel.web.pageZoom + .1); } - (void)petit { self.actuel.web.pageZoom = MAX(.5, self.actuel.web.pageZoom - .1); }
- (void)theme:(NSString *)t { [NSUserDefaults.standardUserDefaults setObject:t forKey:@"theme"]; [self.barre habiller]; for (Onglet *o in self.onglets) if ([o.url.scheme isEqual:@"kumo"]) [o.web reload]; }
- (void)pubs { BOOL sans = ![NSUserDefaults.standardUserDefaults boolForKey:@"avecPubs"]; [NSUserDefaults.standardUserDefaults setBool:sans forKey:@"avecPubs"]; for (WKContentRuleList *l in self.regles) sans ? [self.conf.userContentController removeContentRuleList:l] : [self.conf.userContentController addContentRuleList:l]; [self.actuel.web reload]; }
- (void)nouveau { [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; } - (void)fermerActuel { [self fermer:self.actuel]; } - (void)recharger { [self.actuel.web reload]; } - (void)reculer { [self.actuel.web goBack]; } - (void)avancer { [self.actuel.web goForward]; }
- (void)menus {
    NSMenu *b = [NSMenu new]; NSArray *D = @[ @[ @"Kumo", @[ @"Masquer", @"hide:", @"h" ], @[ @"Quitter Kumo", @"terminate:", @"q" ] ], @[ @"Fichier", @[ @"Nouvel onglet", @"nouveau", @"t" ], @[ @"Ouvrir une adresse", @"chercher", @"l" ], @[ @"Fermer l’onglet", @"fermerActuel", @"w" ] ],
        @[ @"Édition", @[ @"Annuler", @"undo:", @"z" ], @[ @"Rétablir", @"redo:", @"Z" ], @[ @"Couper", @"cut:", @"x" ], @[ @"Copier", @"copy:", @"c" ], @[ @"Coller", @"paste:", @"v" ], @[ @"Tout sélectionner", @"selectAll:", @"a" ] ],
        @[ @"Page", @[ @"Recharger", @"recharger", @"r" ], @[ @"Revenir", @"reculer", @"[" ], @[ @"Avancer", @"avancer", @"]" ], @[ @"Plus grand", @"grand", @"+" ], @[ @"Plus petit", @"petit", @"-" ] ], @[ @"Souvenirs", @[ @"Traces de pattes", @"voirHistorique", @"y" ], @[ @"Coups de cœur", @"voirFavoris", @"b" ], @[ @"Coup de cœur pour cette page", @"aimer", @"d" ] ] ];
    for (NSArray *m in D) { NSMenuItem *i = [b addItemWithTitle:m[0] action:nil keyEquivalent:@""]; NSMenu *s = [[NSMenu alloc] initWithTitle:m[0]]; i.submenu = s; for (NSArray *x in [m subarrayWithRange:NSMakeRange(1, m.count - 1)]) { NSMenuItem *y = [s addItemWithTitle:x[0] action:NSSelectorFromString(x[1]) keyEquivalent:x[2]]; if (![x[1] hasSuffix:@":"]) y.target = self; } } NSApp.mainMenu = b;
}
#pragma mark Fenêtre
- (void)windowDidEnterFullScreen:(NSNotification *)n { [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"plein"]; } - (void)windowDidExitFullScreen:(NSNotification *)n { if (!_sort) [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"plein"]; for (int b = 0; b < 3; b++) [self.fenetre standardWindowButton:b].hidden = YES; if (_sort) [NSApp replyToApplicationShouldTerminate:YES]; }
static BOOL _sort;
// Sortir du plein écran avant de quitter : sinon macOS garde un bureau fantôme.
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)a { [self garder]; [historique poser]; [favoris poser]; if (_sort || !(self.fenetre.styleMask & NSWindowStyleMaskFullScreen)) return NSTerminateNow; _sort = YES; [self.fenetre toggleFullScreen:nil]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [a replyToApplicationShouldTerminate:YES]; }); return NSTerminateLater; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)a hasVisibleWindows:(BOOL)v { [self.fenetre makeKeyAndOrderFront:nil]; return YES; }
- (void)application:(NSApplication *)a openURLs:(NSArray<NSURL *> *)l { for (NSURL *u in l) [self ouvrir:u actif:YES]; }
#pragma mark Les pubs sont-elles bloquées ? (--pubs)
- (void)essaiPubs {
    [self ouvrir:[NSURL URLWithString:@"https://example.com/"] actif:YES]; Onglet *o = self.actuel;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [o.web callAsyncJavaScript:@"const U={temoin:'https://cdn.jsdelivr.net/npm/jquery@3.7.1/dist/jquery.min.js',google:'https://securepubads.g.doubleclick.net/tag/js/gpt.js',adsense:'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',criteo:'https://static.criteo.net/js/ld/publishertag.js',taboola:'https://cdn.taboola.com/libtrc/loader.js',mesure:'https://www.google-analytics.com/analytics.js',amazon:'https://c.amazon-adsystem.com/aax2/apstag.js'};const r={};await Promise.all(Object.entries(U).map(([n,u])=>new Promise(f=>{const s=document.createElement('script');s.src=u;s.onload=()=>{r[n]='PASSE';f()};s.onerror=()=>{r[n]='bloqué';f()};document.head.append(s);setTimeout(()=>{r[n]??='délai';f()},6000)})));const d=document.createElement('div');d.className='adsbygoogle ad-banner';d.textContent='pub';document.body.append(d);await new Promise(f=>setTimeout(f,500));r.encart=getComputedStyle(d).display;return JSON.stringify(r)" arguments:@{} inFrame:nil inContentWorld:WKContentWorld.pageWorld completionHandler:^(id r, NSError *e) { printf("pubs %lu listes %s\n", self.regles.count, [[r ?: e description] UTF8String]); fflush(stdout); [NSApp terminate:nil]; }]; });
}
#pragma mark YouTube : ça joue, et sans pub ? (--youtube adresse)
- (void)essaiYoutube:(NSString *)u {
    [self ouvrir:[NSURL URLWithString:u] actif:YES]; Onglet *o = self.actuel; __block int n = 0; __block BOOL clic = NO;
    [NSTimer scheduledTimerWithTimeInterval:3 repeats:YES block:^(NSTimer *t) {
        [o.web evaluateJavaScript:@"(()=>{const b=[...document.querySelectorAll('button')].find(b=>/refuser|reject all/i.test(b.getAttribute('aria-label')||b.textContent));const v=document.querySelector('video');if(b&&b.offsetParent){b.click();return 'cookies refusés'}if(v&&v.paused){v.muted=true;v.play()}const q=v?.getVideoPlaybackQuality?.();return JSON.stringify({t:v&&+v.currentTime.toFixed(1),duree:v&&Math.round(v.duration),taille:v&&v.videoWidth+'x'+v.videoHeight,images:q?.totalVideoFrames,perdues:q?.droppedVideoFrames,pub:!!document.querySelector('.ad-showing'),donnees:!!(window.ytInitialPlayerResponse?.adPlacements||window.ytInitialPlayerResponse?.playerAds)})})()" completionHandler:^(id r, NSError *e) { printf("yt %s\n", [[r ?: e description] UTF8String]); fflush(stdout); }];
        if (++n >= 13) { [t invalidate]; printf("fini\n"); fflush(stdout); } }];
}
#pragma mark Visite guidée, pour photographier chaque état (--demo)
- (void)demo {
    NSArray *E = @[ ^{ [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; }, ^{ for (NSString *u in @[ @"https://ja.wikipedia.org/wiki/月", @"https://github.com/TaoEffects/kumo" ]) [self ouvrir:[NSURL URLWithString:[u stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ:/.-"]]] actif:YES]; },
        ^{ [self montrer:self.onglets[1]]; }, ^{ [self chercher]; }, ^{ [self finChamp]; self.actuel.occupe = YES; [self.barre habillerOnglet:self.actuel]; },
        ^{ self.actuel.occupe = NO; for (int i = 0; i < 6; i++) { Onglet *o = [Onglet new]; o.titre = [NSString stringWithFormat:@"Un onglet numéro %d", i]; o.url = [NSURL URLWithString:@"https://exemple.test/"]; [self.onglets addObject:o]; } [self.barre ranger:YES]; }, ^{ for (NSArray *x in @[ @[ @"https://ja.wikipedia.org/wiki/%E9%9B%B2", @"雲 - Wikipedia" ], @[ @"https://github.com/TaoEffects/kumo", @"Kumo" ], @[ @"https://fr.wikipedia.org/wiki/Chat", @"Chat — Wikipédia" ] ]) [historique noter:x[0] titre:x[1]]; historique.sale = NO; [self chercher]; self.champ.stringValue = @"wiki"; [self controlTextDidChange:nil]; }, ^{ [self finChamp]; [self voir:@"historique"]; }, ^{ [self menu:NSMakePoint(self.barre.bounds.size.width - 266, M + HB + 8)]; } ];
    __block NSUInteger n = 0; [NSTimer scheduledTimerWithTimeInterval:7 repeats:YES block:^(NSTimer *t) { if (n >= E.count) return [t invalidate]; printf("etape %lu\n", n); fflush(stdout); ((void (^)(void))E[n++])(); }];
}
#pragma mark Mesures (--mesure adresse…)
- (void)mesurer:(NSMutableArray<NSString *> *)l {
    if (!l.count) { printf("fini\n"); fflush(stdout); [NSApp terminate:nil]; return; } NSString *u = l[0]; [l removeObjectAtIndex:0]; NSDate *t = NSDate.date; [self ouvrir:[NSURL URLWithString:u] actif:YES]; Onglet *o = self.actuel; __block double charge = 0;
    [NSTimer scheduledTimerWithTimeInterval:.1 repeats:YES block:^(NSTimer *m) { if ((o.web.loading && -t.timeIntervalSinceNow < 40) || -t.timeIntervalSinceNow < .5) return; [m invalidate]; charge = -t.timeIntervalSinceNow;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            [o.web callAsyncJavaScript:@"return await new Promise(f=>{const t=[],t0=performance.now();const g=x=>{t.push(x);scrollBy({top:14,behavior:'instant'});performance.now()-t0<4000?requestAnimationFrame(g):(()=>{const e=t.slice(1).map((v,i)=>v-t[i]).sort((a,b)=>a-b);f(JSON.stringify({parSeconde:Math.round(t.length/4),lentes:e.filter(v=>v>34).length,pire:Math.round(e.at(-1)||0),y:Math.round(scrollY)}))})()};requestAnimationFrame(g)})" arguments:@{} inFrame:nil inContentWorld:WKContentWorld.defaultClientWorld completionHandler:^(id r, NSError *e) {
                printf("%s charge %.1f s %s\n", u.UTF8String, charge, [[r ?: e description] UTF8String]); fflush(stdout); [self fermer:o]; [self mesurer:l]; }]; }); }];
}
@end

int main(int c, const char **v) {
    @autoreleasepool {
        THEMES = @{ @"nuit": @[ @"#eaf0fa #fbfcff #1b2342 #56607f #3b57c4 #c9daee #f4f9ff #6284ff", @"#0b1026 #1a2146 #f4f0e6 #aeb6d6 #8fd8f0 #27326a #4557ab #4a62f0" ], @"ambre": @[ @"#f3eee4 #fffaf1 #2a241c #6a5f51 #9e461a #f6dcc2 #fff6ea #f09c58", @"#15120e #302a23 #f3eadb #c3b7a5 #fcc18a #4b3a2b #7a5d42 #f09c58" ],
            @"sauge": @[ @"#f3eee4 #fffaf1 #2a241c #6a5f51 #316346 #cbdac8 #f3f9f0 #68ba8e", @"#15120e #272c25 #f3eadb #c3b7a5 #b1ddb8 #334239 #556c5b #68ba8e" ], @"violette": @[ @"#f3eee4 #fffaf1 #2a241c #6a5f51 #6941b9 #dccff0 #f8f3ff #9161f4", @"#15120e #2b2631 #f3eadb #c3b7a5 #c6aaff #3f3453 #665388 #9161f4" ] };
        [NSUserDefaults.standardUserDefaults registerDefaults:@{ @"plein": @YES, @"AppleMenuBarVisibleInFullscreen": @NO, @"NSFullScreenMenuItemEverywhere": @NO }];
        [NSApplication sharedApplication]; NSApp.activationPolicy = NSApplicationActivationPolicyRegular; K = [Kumo new]; NSApp.delegate = K; [NSApp run];
    }
}
