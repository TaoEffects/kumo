// Kumo léger, pour iPad : l'interface de Kumo dessinée par Core Animation, sur un WebKit compilé pour A8.
// API publique de WKWebView seulement ; les protections de WebKit (bac à sable, TLS) restent par défaut.
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <CoreText/CoreText.h>
#import <QuartzCore/QuartzCore.h>
#import <sys/stat.h>

static const CGFloat M = 8, CREUX = 6; static CGFloat HB = 64, HO = 52, LB = 48; // marge, creux ; barre, onglet, bouton : plus fins sur Mac
static BOOL doigt = YES; // iPad : tout pour le doigt. Mac : la même interface que côté Firefox
static NSString *const ACCUEIL = @"kumo://pages/accueil.html";
static BOOL mesure;
static BOOL essai(void) { for (NSString *a in NSProcessInfo.processInfo.arguments) if ([a hasPrefix:@"--"]) return YES; return NO; } // un essai ne prend jamais le clavier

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
static NSString *coin(void) { return [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"safari"]; }
static NSData *ressource(NSString *n) { return [NSData dataWithContentsOfFile:[coin() stringByAppendingPathComponent:n]]; }
// Réglages et mots : les mêmes que côté Firefox.
static BOOL oui(NSString *k) { return [NSUserDefaults.standardUserDefaults boolForKey:k]; }
static double loupe(void) { // la toute première fois : le zoom le plus choisi du temps où chaque site avait le sien
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; NSNumber *z = [u objectForKey:@"zoom"]; if (![z isKindOfClass:NSNumber.class]) { NSCountedSet *c = [NSCountedSet new]; for (NSNumber *v in [u dictionaryForKey:@"zooms"].allValues) if ([v isKindOfClass:NSNumber.class]) [c addObject:v]; z = @1; for (NSNumber *v in c) if ([c countForObject:v] > [c countForObject:z] || ([c countForObject:v] == [c countForObject:z] && v.doubleValue > z.doubleValue)) z = v; if (!essai()) { [u setObject:z forKey:@"zoom"]; [u removeObjectForKey:@"zooms"]; } }
    return MAX(.3, MIN(5, z.doubleValue));
}
static NSString *langue(void) { NSString *l = [NSUserDefaults.standardUserDefaults stringForKey:@"langue"]; return [@[ @"fr", @"ja", @"en" ] containsObject:l ?: @""] ? l : @"fr"; }
static NSDictionary *mots(void) { static NSDictionary *T; if (!T) T = [NSJSONSerialization JSONObjectWithData:ressource(@"mots.json") ?: [@"{}" dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil]; return T[langue()]; }
static NSString *mot(NSString *k) { NSString *m = mots()[k] ?: k; return oui(@"minuscules") ? m.lowercaseString : m; }
static NSString *chat(void) { NSString *c = [NSUserDefaults.standardUserDefaults stringForKey:@"chat"]; return [@[ @"A1", @"A3", @"A4", @"B2", @"B3", @"B4" ] containsObject:c ?: @""] ? c : @{ @"ambre": @"A4", @"sauge": @"B3", @"violette": @"B4", @"nuit": @"B2" }[theme()]; }
static NSImage *portrait(void) { static NSString *n; static NSImage *i; if (![n isEqual:chat()]) { n = chat(); i = [[NSImage alloc] initWithData:ressource([NSString stringWithFormat:@"pages/%@-dock.png", n])]; } return i; }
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
+ (NSString *)dossier { NSString *d = NSProcessInfo.processInfo.environment[@"KUMO_PARTAGE"] ?: [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES)[0] stringByAppendingPathComponent:@"Kumo/partage"]; [NSFileManager.defaultManager createDirectoryAtPath:d withIntermediateDirectories:YES attributes:@{ NSFilePosixPermissions: @0700 } error:nil]; return d; }
+ (void)poser:(id)o dans:(NSString *)n { NSString *f = [[Carnet dossier] stringByAppendingPathComponent:n]; NSData *d = [o isKindOfClass:NSString.class] ? [o dataUsingEncoding:NSUTF8StringEncoding] : [NSJSONSerialization dataWithJSONObject:o options:0 error:nil]; [NSFileManager.defaultManager createFileAtPath:f contents:NSData.data attributes:@{ NSFilePosixPermissions: @0600 }]; chmod(f.fileSystemRepresentation, 0600); [d writeToFile:f atomically:NO]; }
+ (id)prendre:(NSString *)n { NSString *f = [[Carnet dossier] stringByAppendingPathComponent:n]; NSData *d = [NSData dataWithContentsOfFile:f]; return d ? [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil] : nil; }
// Le prototype vivait sous un autre nom : on copie ses onglets, ses carnets et ses sites, sans rien enlever là-bas.
+ (void)heriter {
    if (!doigt) return;
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; NSString *moi = NSBundle.mainBundle.bundleIdentifier, *lui = @"local.kumo.leger"; if ([moi isEqual:lui] || [u boolForKey:@"herite"]) return; for (NSString *a in NSProcessInfo.processInfo.arguments) if ([a hasPrefix:@"--"]) return; [u setBool:YES forKey:@"herite"];
    NSFileManager *f = NSFileManager.defaultManager; NSString *b = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES)[0]; NSDictionary *d = [u persistentDomainForName:lui]; if (!d) return;
    for (NSString *k in @[ @"session", @"actuel", @"theme", @"avecPubs", @"plein" ]) if (d[k]) [u setObject:d[k] forKey:k];
    for (NSString *n in @[ @"historique.json", @"favoris.json" ]) [f copyItemAtPath:[b stringByAppendingFormat:@"/Application Support/Kumo léger/%@", n] toPath:[[Carnet dossier] stringByAppendingPathComponent:n] error:nil];
    for (NSString *n in @[ @"WebKit/%@", @"HTTPStorages/%@", @"HTTPStorages/%@.binarycookies", @"Cookies/%@.binarycookies" ]) [f copyItemAtPath:[b stringByAppendingPathComponent:[NSString stringWithFormat:n, lui]] toPath:[b stringByAppendingPathComponent:[NSString stringWithFormat:n, moi]] error:nil];
}
+ (void)jeter:(NSString *)n { [NSFileManager.defaultManager removeItemAtPath:[[Carnet dossier] stringByAppendingPathComponent:n] error:nil]; }
// Ce qu'on efface ici devra l'être aussi dans l'autre moteur.
+ (void)oublier:(NSString *)u de:(NSString *)c { NSMutableDictionary *o = [Carnet prendre:@"oublies.json"] ?: [NSMutableDictionary new]; if (!u) { o[@"avant"] = @(ceil(NSDate.date.timeIntervalSince1970)); [o removeObjectForKey:@"historique"]; } else { NSMutableArray *l = o[c] ?: [NSMutableArray new]; [l addObject:u]; o[c] = l; } [Carnet poser:o dans:@"oublies.json"]; }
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
@interface Cadre : NSView @property int coins; - (void)peindre; @end
@class Kumo; static Kumo *K; static NSMutableArray<Kumo *> *fenetres; // K : la fenêtre de devant
@interface Onglet : NSObject
@property WKWebView *web; @property NSURL *url; @property NSString *titre; @property NSImage *icone; @property id etat; @property BOOL occupe, arrive; @property double vu;
@property CALayer *boite, *image, *croix, *nuage; @property CALayer *nom, *domaine; @property NSAttributedString *texteNom, *texteDomaine; @property CGFloat large, x; @property BOOL range, posee, epingle; @property NSInteger numero; @property BOOL son, muet, ecoute, traduite; @property (weak) Onglet *ouvreur; @property WKWebViewConfiguration *conf; @property NSInteger nombre; @property CALayer *pastille;
@end
static Kumo *chezQui(Onglet *o); static BOOL secrete(Onglet *o);
@implementation Onglet
- (instancetype)init { static NSInteger n; if ((self = [super init])) _numero = ++n; return self; }
- (NSString *)nomAffiche { if (!doigt && [self.url.absoluteString isEqual:ACCUEIL] && secrete(self)) return mot(@"prive"); if (!self.titre.length && [self.url.scheme isEqual:@"kumo"]) return @"kumo."; NSString *t = self.titre.length ? self.titre : self.url.host ?: @"kumo."; return t; }
- (id)windowForWebExtensionContext:(id)c { return chezQui(self); } - (WKWebView *)webViewForWebExtensionContext:(id)c { return self.web; } - (NSURL *)urlForWebExtensionContext:(id)c { return self.url; } - (NSString *)titleForWebExtensionContext:(id)c { return self.titre; } - (BOOL)isSelectedForWebExtensionContext:(id)c { return self == (id)[(id)chezQui(self) performSelector:@selector(actuel)]; } - (BOOL)isPinnedForWebExtensionContext:(id)c { return self.epingle; } - (BOOL)isLoadingCompleteForWebExtensionContext:(id)c { return !self.occupe; }
- (NSString *)hote { NSString *h = [self.url.scheme hasPrefix:@"http"] ? self.url.host : nil; return [h hasPrefix:@"www."] ? [h substringFromIndex:4] : h; }
@end

// Des animations confiées au serveur de fenêtres : elles restent fluides même quand une page travaille.
static BOOL calme(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }
static CAMediaTimingFunction *doux(void) { return [CAMediaTimingFunction functionWithControlPoints:.22 :1 :.36 :1]; }
static void depuis(CALayer *c, NSString *k, id de, double d, double attente) { // part de « de » et rejoint l'état réel
    if (calme() && ![k isEqual:@"opacity"]) return; CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:k]; a.fromValue = de; a.duration = d; a.timingFunction = doux(); if (attente) { a.beginTime = [c convertTime:CACurrentMediaTime() fromLayer:nil] + attente; a.fillMode = kCAFillModeBackwards; } [c addAnimation:a forKey:[@"k-" stringByAppendingString:k]];
}
static void ressort(CALayer *c, NSString *k, id de) { if (calme()) return; CASpringAnimation *a = [CASpringAnimation animationWithKeyPath:k]; a.fromValue = de; a.stiffness = 420; a.damping = 22; a.duration = a.settlingDuration; [c addAnimation:a forKey:[@"k-" stringByAppendingString:k]]; }
// Une icône presque noire disparaît dans un ciel de nuit : on lui pose un fond clair.
static BOOL foncee(NSImage *i) {
    static NSMapTable *T; if (!T) T = [NSMapTable weakToStrongObjectsMapTable]; NSNumber *v = [T objectForKey:i]; if (v) return v.boolValue;
    unsigned char p[16 * 16 * 4] = { 0 }; CGColorSpaceRef e = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(p, 16, 16, 8, 64, e, kCGImageAlphaPremultipliedLast); CGColorSpaceRelease(e);
    [NSGraphicsContext saveGraphicsState]; NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:c flipped:NO]; [i drawInRect:NSMakeRect(0, 0, 16, 16)]; [NSGraphicsContext restoreGraphicsState]; CGContextRelease(c);
    double l = 0, a = 0; for (int k = 0; k < 1024; k += 4) { l += .3 * p[k] + .59 * p[k + 1] + .11 * p[k + 2]; a += p[k + 3]; } BOOL f = a > 0 && l / a < .22 && a < 255 * 250; // une icône qui a déjà son carré plein reste comme elle est
    [T setObject:@(f) forKey:i]; return f;
}
@class Barre;
@interface Kumo : NSObject <NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, WKURLSchemeHandler, WKDownloadDelegate, NSTextFieldDelegate>
@property NSWindow *fenetre; @property Barre *barre; @property NSView *page; @property NSMutableArray<Onglet *> *onglets; @property Onglet *actuel;
@property WKWebViewConfiguration *conf; @property NSMutableArray<WKContentRuleList *> *regles; @property NSTextField *champ; @property NSView *fondChamp; @property NSView *carte, *voile, *idees; @property NSArray<NSArray *> *trouves; @property NSInteger choisi; @property int telecharge; @property BOOL neuf;
@property NSMutableArray<NSMutableDictionary *> *prises; @property NSMutableArray<NSURL *> *fermes; @property BOOL trouve; @property id dixten; @property NSDate *debut; @property CAGradientLayer *fond; @property CALayer *filet; @property NSView *bulle; @property CGFloat bas; @property NSCache<NSString *, NSImage *> *dessins; @property NSTimer *suivi;
- (void)zoomerTout:(double)z; - (void)loupe:(WKWebView *)w url:(NSURL *)u; @property NSString *emporter; @property (readonly) NSString *bloqueur;
- (void)extensions:(void (^)(void))suite; - (BOOL)aExtension:(NSString *)n; - (void)bloquer:(NSString *)b; - (void)ouvrirUblock; - (void)basculerDixten; - (void)scripts; - (void)repandre; - (void)accorderDixten; - (void)montrer:(Onglet *)o; @property id cle; @property BOOL replace, transition; @property (weak) Onglet *dernier;
- (void)recevoir:(id)d de:(WKWebView *)w; - (void)garder; - (void)arrondir:(BOOL)o; - (NSDictionary *)etat; - (void)rouvrir; - (void)dossier; - (void)prendreVideo:(NSString *)format numero:(NSNumber *)numero; - (void)finMenu; - (void)pubs;
@property BOOL prive, fermee; @property NSMutableArray *depart; @property Cadre *cadre;
- (void)batir; - (void)basculer; - (void)regler:(void (^)(void))suite; - (void)installer:(Onglet *)o web:(WKWebView *)w; - (void)icone:(Onglet *)o; - (void)fermer:(Onglet *)o; - (void)ecouter:(WKWebView *)w pour:(Onglet *)o oui:(BOOL)b; - (void)lacher:(Onglet *)o; - (void)reveiller:(Onglet *)o; - (void)detacher:(Onglet *)o x:(double)x y:(double)y; - (void)epingler:(Onglet *)o; - (void)accueillir:(Onglet *)o a:(NSUInteger)i;
- (void)attraper; - (void)reglage:(NSString *)n valeur:(id)v; - (void)pile:(Onglet *)o; - (void)feux;
- (void)ouvrir:(NSURL *)u actif:(BOOL)a; - (void)montrer:(Onglet *)o; - (void)fermer:(Onglet *)o; - (void)chercher; - (void)menu:(NSPoint)p; - (void)partager:(NSRect)r; - (void)prendre:(NSInteger)i;
@end

#pragma mark - Le bord de la page
// Posé au-dessus de la page et invisible pour le doigt : des coins peints de la couleur de la fenêtre. Découper vraiment la page serait refait à chaque image, trop cher pour un iPad.
@implementation Cadre
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (BOOL)isFlipped { return YES; }
- (void)setFrame:(NSRect)r { [super setFrame:r]; [self peindre]; }
- (void)peindre { // coins : 1 haut gauche, 2 haut droit, 4 bas gauche, 8 bas droit
    self.wantsLayer = YES; [CATransaction begin]; [CATransaction setDisableActions:YES]; self.layer.sublayers = nil; NSColor *f = self.window.backgroundColor ?: couleur(FOND); CGFloat R = 18, L = self.bounds.size.width, H = self.bounds.size.height;
    NSImage *i = [NSImage imageWithSize:NSMakeSize(R, R) flipped:YES drawingHandler:^BOOL(NSRect r) { NSBezierPath *p = [NSBezierPath bezierPathWithRect:r]; [p appendBezierPathWithOvalInRect:NSMakeRect(0, 0, 2 * R, 2 * R)]; p.windingRule = NSWindingRuleEvenOdd; [[NSBezierPath bezierPathWithRect:r] addClip]; [f setFill]; [p fill]; return YES; }];
    id c = [i layerContentsForContentsScale:2]; for (int k = 0; k < 4; k++) if (self.coins & 1 << k) { CALayer *x = [CALayer layer]; x.contents = c; x.contentsScale = 2; x.bounds = CGRectMake(0, 0, R, R); x.position = CGPointMake(k & 1 ? L - R / 2 : R / 2, k & 2 ? H - R / 2 : R / 2); x.transform = CATransform3DMakeScale(k & 1 ? -1 : 1, k & 2 ? -1 : 1, 1); [self.layer addSublayer:x]; }
    [CATransaction commit];
}
@end

#pragma mark - La barre : tout en calques, aucune vue par bouton
@interface Barre : NSView - (void)grouper; @end
@implementation Barre { CALayer *_verre, *_bulle, *_bande; CAGradientLayer *_lumiere; NSMutableDictionary<NSString *, CALayer *> *_boutons; NSPoint _bas; Onglet *_pris; NSString *_appuye, *_sur; Onglet *_surOnglet; NSTrackingArea *_zone; CGFloat _decale, _ecart, _total; BOOL _glisse; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f]; self.wantsLayer = YES; self.layer.masksToBounds = NO;
    _verre = [CALayer layer]; _verre.cornerRadius = HB / 2; _verre.borderWidth = 1;
    _lumiere = [CAGradientLayer layer]; _lumiere.cornerRadius = HB / 2;
    _bande = [CALayer layer]; _bande.masksToBounds = YES; _bulle = [CALayer layer]; _bulle.cornerRadius = HO / 2; _bulle.cornerCurve = kCACornerCurveContinuous;
    for (CALayer *c in @[ _verre, _lumiere, _bande ]) [self.layer addSublayer:c];
    if (!doigt) { _verre.shadowOpacity = .28; _verre.shadowRadius = 10; _verre.shadowOffset = CGSizeMake(0, 6); _bulle.shadowOpacity = .28; _bulle.shadowRadius = 4; _bulle.shadowOffset = CGSizeMake(0, 2); }
    [_bande addSublayer:_bulle]; _boutons = [NSMutableDictionary new];
    for (NSString *n in @[ @"fermer", @"reduire", @"agrandir", @"retour", @"avancer", @"plus", @"recharger", @"partager", @"attraper", @"points" ]) { CALayer *c = [CALayer layer]; c.contentsGravity = kCAGravityCenter; c.contentsScale = 2; c.cornerRadius = LB / 2; c.hidden = !doigt && [@[ @"fermer", @"reduire", @"agrandir" ] containsObject:n]; _boutons[n] = c; [self.layer addSublayer:c]; }
    return self;
}
- (void)viewDidChangeEffectiveAppearance { [self habiller]; }
- (void)habiller {
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    NSColor *barre = melange(couleur(MASSE), couleur(FOND), .18), *bulle = melange(couleur(LENTILLE), couleur(MASSE), .2);
    self.window.backgroundColor = melange(couleur(FOND), couleur(TEINTE), .22); self.layer.backgroundColor = self.window.backgroundColor.CGColor; for (Kumo *k in fenetres) if (k.barre == self) [k.cadre peindre];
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
    o.boite = [CALayer layer]; o.image = [CALayer layer]; o.croix = [CALayer layer]; o.nom = [CALayer layer]; o.domaine = [CALayer layer]; o.pastille = [CALayer layer]; o.pastille.cornerRadius = 12; o.pastille.contentsGravity = kCAGravityCenter; o.pastille.contentsScale = 2; o.pastille.opacity = 0; o.boite.cornerRadius = HO / 2;
    o.image.cornerRadius = 5; o.image.masksToBounds = YES; o.image.contentsGravity = kCAGravityResizeAspect; o.croix.contentsGravity = kCAGravityCenter; o.croix.contentsScale = 2;
    for (CALayer *t in @[ o.nom, o.domaine ]) { t.contentsScale = 2; t.contentsGravity = kCAGravityTopLeft; t.masksToBounds = YES; }
    for (CALayer *c in @[ o.image, o.nom, o.domaine, o.croix, o.pastille ]) [o.boite addSublayer:c];
    o.boite.opacity = 0; [_bande addSublayer:o.boite];
}
- (void)habillerOnglet:(Onglet *)o {
    BOOL s = o == K.actuel;
    o.texteNom = [[NSAttributedString alloc] initWithString:o.nomAffiche attributes:@{ NSFontAttributeName: serif(17), NSForegroundColorAttributeName: couleur(s ? ENCRE : ENCRE2) }];
    o.texteDomaine = [[NSAttributedString alloc] initWithString:o.hote ?: @"" attributes:@{ NSFontAttributeName: [NSFont systemFontOfSize:11.5], NSForegroundColorAttributeName: couleur(ENCRE2) }];
    o.nom.contents = ecrire(o.texteNom, 24, 18); o.domaine.contents = ecrire(o.texteDomaine, 16, 12);
    o.croix.contents = trace(doigt ? @"M8 8l8 8M16 8l-8 8" : @"M8.800 8.800l6.400 6.400M15.200 8.800l-6.400 6.400", couleur(ENCRE2), 1.5);
    if (o.nombre > 1) { NSAttributedString *n = [[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%ld", o.nombre] attributes:@{ NSFontAttributeName: [NSFont systemFontOfSize:13 weight:NSFontWeightMedium], NSForegroundColorAttributeName: couleur(ENCRE) }]; CGFloat w = MAX(28, ceil(n.size.width) + 16);
        o.pastille.bounds = CGRectMake(0, 0, w, 24); o.pastille.backgroundColor = [couleur(ACCENT) colorWithAlphaComponent:.26].CGColor; o.pastille.contents = ecrire(n, 24, 16.5); }
    o.image.contents = o.icone ?: (id)portrait(); o.image.opacity = o.occupe ? 0 : 1; o.image.backgroundColor = o.icone && sombre() && foncee(o.icone) ? [NSColor colorWithWhite:1 alpha:.88].CGColor : nil;
    if (o.occupe && !o.nuage && o.boite) { [self nuage:o]; depuis(o.nuage, @"opacity", @0, .2, 0); }
    else if (!o.occupe && o.nuage) { [o.nuage removeFromSuperlayer]; o.nuage = nil; depuis(o.image, @"opacity", @0, .25, 0); ressort(o.image, @"transform.scale", @.55); ressort(o.image, @"transform.rotation.z", @(-.44)); } // l'icône se pose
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
    if (!calme()) { CABasicAnimation *f = [CABasicAnimation animationWithKeyPath:@"transform.scale"]; f.fromValue = @.97; f.toValue = @1.05; f.duration = 1.3; f.autoreverses = YES; f.repeatCount = HUGE_VALF; f.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]; [n addAnimation:f forKey:@"flotte"]; }
    o.nuage = n; [o.boite addSublayer:n];
}
- (void)layout { [super layout]; [self ranger:NO]; }
// Même site côte à côte ; quand ça se serre, les gros paquets se replient en un seul onglet avec leur nombre.
- (void)grouper {
    if (!oui(@"rangement") || _glisse) return; NSMutableArray *v = [NSMutableArray new]; NSMutableDictionary<NSString *, NSMutableArray *> *g = [NSMutableDictionary new];
    for (Onglet *o in K.onglets) { NSString *h = o.posee ? nil : o.hote; if (!h) { [v addObject:@[ o ]]; continue; } if (!g[h]) { g[h] = [NSMutableArray new]; [v addObject:g[h]]; } [g[h] addObject:o]; }
    NSMutableArray *l = [NSMutableArray new]; for (NSArray *x in v) [l addObjectsFromArray:x]; if (![l isEqual:K.onglets]) [K.onglets setArray:l];
}
- (void)empiler:(CGFloat)B {
    NSMutableDictionary<NSString *, NSMutableArray<Onglet *> *> *g = [NSMutableDictionary new]; CGFloat total = 0; for (Onglet *o in K.onglets) { total += o.large; if (o.hote) { if (!g[o.hote]) g[o.hote] = [NSMutableArray new]; [g[o.hote] addObject:o]; } }
    NSMutableDictionary *n = [NSMutableDictionary new]; NSMutableSet *caches = [NSMutableSet new];
    if (oui(@"rangement") && !_glisse) for (NSArray<Onglet *> *p in [g.allValues sortedArrayUsingComparator:^(NSArray *a, NSArray *b) { return a.count > b.count ? NSOrderedAscending : a.count < b.count ? NSOrderedDescending : NSOrderedSame; }]) {
        if (total <= B || p.count < 3) break; Onglet *chef = nil; for (Onglet *o in p) { if (o == K.actuel) continue; if (!chef) { chef = o; n[[NSValue valueWithNonretainedObject:o]] = @(p.count); total += 40; } else { [caches addObject:o]; total -= o.large; } }
    }
    for (Onglet *o in K.onglets) { NSInteger k = [n[[NSValue valueWithNonretainedObject:o]] integerValue]; o.range = [caches containsObject:o]; if (k != o.nombre) { o.nombre = k; if (o.boite) [self habillerOnglet:o]; } if (o.range) o.large = 0; else if (k) o.large += 40; }
}
- (void)ranger:(BOOL)anime {
    CGFloat L = self.bounds.size.width - 2 * M; if (L < 300) return; BOOL plein = K.fenetre.styleMask & NSWindowStyleMaskFullScreen;
    [CATransaction begin]; [CATransaction setDisableActions:!anime]; [CATransaction setAnimationDuration:.34]; [CATransaction setAnimationTimingFunction:[CAMediaTimingFunction functionWithControlPoints:.22 :1 :.36 :1]];
    _verre.frame = _lumiere.frame = CGRectMake(M, M, L, HB);
    CGFloat x = M + 8, y = M + (HB - LB) / 2, F = doigt ? 44 : 42;
    if (doigt) for (NSString *n in @[ @"fermer", @"reduire", @"agrandir" ]) { _boutons[n].frame = CGRectMake(x, y, 42, LB); x += 42; } else x += plein ? 0 : 68;
    x += 4; for (NSString *n in @[ @"retour", @"avancer" ]) { _boutons[n].frame = CGRectMake(x + (F - MIN(F, LB)) / 2, y, MIN(F, LB), LB); x += F; }
    _boutons[@"retour"].opacity = K.actuel.web.canGoBack ? 1 : .3; _boutons[@"avancer"].opacity = K.actuel.web.canGoForward ? 1 : .3; _boutons[@"partager"].opacity = K.actuel.hote ? 1 : .3;
    BOOL suit = oui(@"plusSuit"); CGFloat d = M + L - 8; for (NSString *n in suit ? @[ @"points", @"attraper", @"partager", @"recharger" ] : @[ @"points", @"attraper", @"partager", @"recharger", @"plus" ]) { d -= LB; _boutons[n].frame = CGRectMake(d, y, LB, LB); }
    CGFloat B = d - x - 12 - (suit ? LB + 4 : 0); _bande.frame = CGRectMake(x + 6, M + CREUX, B, HO);
    // Chaque onglet prend la largeur de son nom ; s'ils débordent, ceux du fond se serrent.
    for (Onglet *o in K.onglets) if (!o.texteNom) [self habillerOnglet:o];
    CGFloat total = 0, souples = 0, X = doigt ? 42 : 34, mini = doigt ? 108 : 84; NSInteger montres = 0;
    for (Onglet *o in K.onglets) { BOOL s = o == K.actuel; CGFloat n = ceil(o.texteNom.size.width), h = s ? ceil(o.texteDomaine.size.width) : 0; o.large = s ? MIN(MAX(n, h), 210) + 46 + X : MIN(n, 170) + 46 + 14; }
    [self empiler:B];
    for (Onglet *o in K.onglets) if (!o.range) { total += o.large; montres++; if (o != K.actuel) souples += MAX(0, o.large - mini - (o.nombre ? 40 : 0)); }
    if (total > B && souples > 0) { CGFloat k = MIN(1, (total - B) / souples); total = 0; for (Onglet *o in K.onglets) { CGFloat m = mini + (o.nombre ? 40 : 0); if (!o.range && o != K.actuel && o.large > m) o.large -= (o.large - m) * k; total += o.large; } }
    CGFloat air = doigt ? 0 : MAX(0, MIN(12, floor((B - total - 40) / MAX(1, montres)))); // de l'air entre les onglets tant qu'il y a de la place
    CGFloat p = 0; for (Onglet *o in K.onglets) { o.x = p; p += o.large + (o.range ? 0 : air); } _total = total = p;
    if (suit) _boutons[@"plus"].frame = CGRectMake(_bande.frame.origin.x + MIN(total, B) + 4, y, LB, LB);
    Onglet *a = K.actuel; if (anime && a) { if (a.x < _decale) _decale = a.x; if (a.x + a.large > _decale + B) _decale = a.x + a.large - B; } _decale = MAX(0, MIN(_decale, total - B));
    for (Onglet *o in K.onglets) {
        BOOL s = o == a, ici = !doigt && !s && o == _surOnglet && !o.nombre; CGFloat px = _glisse && o == _pris ? _ecart : o.x - _decale;
        if (!o.boite) { [self creer:o]; [CATransaction begin]; [CATransaction setDisableActions:YES]; [self habillerOnglet:o]; o.boite.frame = CGRectMake(px, 0, o.large, HO); o.boite.opacity = o.range ? 0 : 1; [CATransaction commit]; if (anime && !o.range) { depuis(o.boite, @"opacity", @0, .22, 0); depuis(o.boite, @"transform.scale", @.86, .38, 0); } }
        o.boite.frame = CGRectMake(px, 0, o.large, HO); o.boite.opacity = o.range ? 0 : 1; o.boite.zPosition = o == _pris ? 3 : 1; o.boite.backgroundColor = !doigt && !s && o == _surOnglet ? [couleur(ENCRE) colorWithAlphaComponent:.075].CGColor : nil;
        CGFloat T = MAX(0, o.large - 46 - (s ? X : 10) - (o.nombre ? 40 : 0)), c = HO / 2; BOOL deux = s && o.hote;
        o.image.frame = CGRectMake(14, c - 10, 20, 20); if (!o.occupe) o.image.opacity = ici ? 0 : 1;
        o.nom.frame = CGRectMake(46, deux ? c - 20 : c - 12, T, 24); o.domaine.frame = CGRectMake(46, c + 4, T, 16); if (anime && deux && o.domaine.opacity < .5) depuis(o.domaine, @"transform.translation.y", @6, .36, 0); o.domaine.opacity = deux ? 1 : 0; [self fondre:o.nom large:T texte:ceil(o.texteNom.size.width)];
        o.croix.frame = doigt ? CGRectMake(o.large - 42, 7, 38, 38) : CGRectMake(ici ? 11 : o.large - 34, c - 13, 26, 26); o.croix.opacity = s ? (doigt ? .85 : .6) : ici ? .8 : 0;
        o.pastille.position = CGPointMake(o.large - 12 - o.pastille.bounds.size.width / 2, c); o.pastille.opacity = o.nombre ? 1 : 0;
    }
    if (a) { _bulle.frame = CGRectMake(a.boite.frame.origin.x, 0, a.large, HO); _bulle.zPosition = _glisse ? 2 : 0; }
    [CATransaction commit]; [K feux];
}
// La souris, sur Mac seulement : les boutons et les onglets s'éclairent.
- (void)updateTrackingAreas { [super updateTrackingAreas]; if (doigt) return; if (_zone) [self removeTrackingArea:_zone]; [self addTrackingArea:_zone = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow owner:self userInfo:nil]]; }
- (void)survoler:(NSPoint)p { NSString *b = nil; for (NSString *n in _boutons) if (!_boutons[n].hidden && _boutons[n].opacity > .5 && CGRectContainsPoint(_boutons[n].frame, p)) b = n; Onglet *o = p.y > M && p.y < M + HB ? [self sous:p] : nil; if (b == _sur && o == _surOnglet) return; if (_sur) _boutons[_sur].backgroundColor = nil; _sur = b; if (b) _boutons[b].backgroundColor = [couleur(ENCRE) colorWithAlphaComponent:.075].CGColor; [self activite]; if (o != _surOnglet) { _surOnglet = o; [self ranger:YES]; } }
- (void)mouseMoved:(NSEvent *)e { if (!_glisse) [self survoler:[self convertPoint:e.locationInWindow fromView:nil]]; }
- (void)mouseExited:(NSEvent *)e { [self survoler:NSMakePoint(-99, -99)]; }
- (void)otherMouseUp:(NSEvent *)e { Onglet *o = e.buttonNumber == 2 ? [self sous:[self convertPoint:e.locationInWindow fromView:nil]] : nil; if (o) [K fermer:o]; }
- (void)fondre:(CALayer *)t large:(CGFloat)L texte:(CGFloat)w { if (w <= L) { t.mask = nil; return; } CAGradientLayer *m = (CAGradientLayer *)t.mask; if (!m) { m = [CAGradientLayer layer]; m.startPoint = CGPointMake(0, .5); m.endPoint = CGPointMake(1, .5); m.colors = @[ (id)NSColor.blackColor.CGColor, (id)NSColor.blackColor.CGColor, (id)NSColor.clearColor.CGColor ]; t.mask = m; } m.frame = CGRectMake(0, 0, L, 24); m.locations = @[ @0, @(MAX(0, 1 - 22 / MAX(L, 1))), @1 ]; }
- (void)activite { _boutons[@"attraper"].backgroundColor = [_sur isEqual:@"attraper"] ? [couleur(ENCRE) colorWithAlphaComponent:.075].CGColor : K.telecharge || K.neuf ? [couleur(ACCENT) colorWithAlphaComponent:.28].CGColor : nil; }
- (Onglet *)sous:(NSPoint)p { CGFloat x = p.x - _bande.frame.origin.x; if (x < 0 || x > _bande.frame.size.width) return nil; for (Onglet *o in K.onglets) if (!o.range && x >= o.x - _decale && x < o.x - _decale + o.large) return o; return nil; }
- (void)mouseDown:(NSEvent *)e {
    NSPoint p = _bas = [self convertPoint:e.locationInWindow fromView:nil]; _pris = nil; _appuye = nil; _glisse = NO;
    for (NSString *n in _boutons) if (!_boutons[n].hidden && CGRectContainsPoint(CGRectInset(_boutons[n].frame, 0, doigt ? -8 : 0), p) && _boutons[n].opacity > .5) { _appuye = n; _boutons[n].transform = CATransform3DMakeScale(.86, .86, 1); return; }
    Onglet *o = [self sous:p];
    if (o.nombre > 1) return [K pile:o];
    if (o && !doigt && o != K.actuel && p.x - _bande.frame.origin.x + _decale - o.x < 40) return [K fermer:o]; // la croix a pris la place de l'icône
    if (o) { _pris = o; if (o != K.actuel) { [K montrer:o]; _appuye = @"montre"; } return; }
    if (e.clickCount == 2 && !doigt) return [self.window zoom:nil];
    if (!(K.fenetre.styleMask & NSWindowStyleMaskFullScreen)) [self.window performWindowDragWithEvent:e];
}
- (void)mouseDragged:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    if (!_pris || (!_glisse && fabs(p.x - _bas.x) < 18)) return;
    if (!_glisse) { _glisse = YES; _ecart = _pris.x - _decale; _bas.x = p.x - _ecart; }
    _ecart = MAX(-20, MIN(p.x - _bas.x, _bande.frame.size.width - _pris.large + 20));
    CGFloat c = _ecart + _decale + _pris.large / 2; NSUInteger i = [K.onglets indexOfObject:_pris], j = i;
    for (NSUInteger k = 0; k < K.onglets.count; k++) { Onglet *o = K.onglets[k]; if (o.range) continue; if (k < i && c < o.x + o.large / 2) { j = k; break; } if (k > i && c > o.x + o.large / 2) j = k; }
    if (j != i) { [K.onglets removeObjectAtIndex:i]; [K.onglets insertObject:_pris atIndex:j]; [self ranger:YES]; }
    [CATransaction begin]; [CATransaction setDisableActions:YES]; CGRect r = _pris.boite.frame; r.origin.x = _ecart; _pris.boite.frame = r; _bulle.frame = CGRectMake(_ecart, 0, _pris.large, HO); [CATransaction commit];
}
- (void)mouseUp:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    if (_appuye && _boutons[_appuye]) {
        CALayer *b = _boutons[_appuye]; [CATransaction begin]; [CATransaction setDisableActions:YES]; b.transform = CATransform3DIdentity; [CATransaction commit]; ressort(b, @"transform.scale", @.84); if (!CGRectContainsPoint(CGRectInset(b.frame, -12, -14), p)) return; NSString *n = _appuye; WKWebView *w = K.actuel.web;
        if ([n isEqual:@"retour"]) ressort(b, @"transform.translation.x", @(-7)); else if ([n isEqual:@"avancer"]) ressort(b, @"transform.translation.x", @7); else if ([n isEqual:@"partager"]) ressort(b, @"transform.translation.y", @(-5)); else if ([n isEqual:@"attraper"]) ressort(b, @"transform.translation.y", @5);
        else if ([n isEqual:@"plus"]) depuis(b, @"transform.rotation.z", @(-M_PI_2), .5, 0); else if ([n isEqual:@"recharger"]) depuis(b, @"transform.rotation.z", @(-2 * M_PI), .72, 0);
        if ([n isEqual:@"fermer"]) [NSApp terminate:nil]; else if ([n isEqual:@"reduire"]) [self.window miniaturize:nil]; else if ([n isEqual:@"agrandir"]) [self.window toggleFullScreen:nil];
        else if ([n isEqual:@"retour"]) [w goBack]; else if ([n isEqual:@"avancer"]) [w goForward]; else if ([n isEqual:@"plus"]) [K ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; else if ([n isEqual:@"recharger"]) w.loading ? [w stopLoading] : (void)[w reload];
        else if ([n isEqual:@"partager"]) [K partager:b.frame]; else if ([n isEqual:@"points"]) [K menu:NSMakePoint(CGRectGetMaxX(b.frame) - 250, M + HB + 8)];
        else if ([n isEqual:@"attraper"]) [K attraper];
        return;
    }
    if (_glisse) { _glisse = NO; _pris.posee = YES; _pris = nil; [self ranger:YES]; return; }
    // Un onglet qu'on vient d'ouvrir ne se ferme pas du même geste : sa croix apparaît sous le doigt.
    if (_pris && _pris == K.actuel && !_appuye) { CGFloat x = p.x - _bande.frame.origin.x + _decale - _pris.x; if (x > _pris.large - (doigt ? 42 : 36)) [K fermer:_pris]; else [K chercher]; }
    _pris = nil;
}
// Au doigt, un geste vertical parti de la barre fait défiler la page : la page garde le geste jusqu'au bout, élan compris.
- (void)scrollWheel:(NSEvent *)e {
    static BOOL page; if (e.phase & (NSEventPhaseBegan | NSEventPhaseMayBegin) || (e.phase == NSEventPhaseNone && e.momentumPhase == NSEventPhaseNone)) page = NO; if (doigt && !page && fabs(e.scrollingDeltaY) > fabs(e.scrollingDeltaX)) page = YES; if (doigt && page) return [K.actuel.web scrollWheel:e];
    CGFloat d = fabs(e.scrollingDeltaX) > fabs(e.scrollingDeltaY) ? e.scrollingDeltaX : e.scrollingDeltaY; _decale = MAX(0, MIN(_decale - d, _total - _bande.frame.size.width)); [self ranger:NO]; }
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
            pose(ecrire([[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%.0f %%", loupe() * 100] attributes:A], 24, 18), CGRectMake(100, y, 92, 50));
        } else if ([l[0] isEqual:@"themes"]) {
            [@[ @"nuit", @"ambre", @"sauge", @"violette" ] enumerateObjectsUsingBlock:^(NSString *t, NSUInteger k, BOOL *s) { CALayer *r = [CALayer layer]; BOOL ici = [t isEqual:theme()]; r.frame = CGRectMake(14 + 66 * k, y + 5, 62, 40); r.cornerRadius = 20; r.backgroundColor = ici ? melange(couleur(LENTILLE), couleur(CARTE), .3).CGColor : nil; CALayer *o = [CALayer layer]; o.frame = CGRectMake(20, 9, 22, 22); o.cornerRadius = 11; o.backgroundColor = teinteHex(@[ @"#4a63d8", @"#f0a05e", @"#79b696", @"#9161f4" ][k]).CGColor; [r addSublayer:o]; [L addSublayer:r]; }];
        } else {
            pose(trace(l[1], couleur(ACCENT), 1.5), CGRectMake(18, y, 26, 50)); NSAttributedString *t = [[NSAttributedString alloc] initWithString:l[0] attributes:A]; CGFloat T = MIN(ceil(t.size.width) + 2, l.count > 3 ? 172 : 220); pose(ecrire(t, 24, 18), CGRectMake(58, y, T, 50)); L.sublayers.lastObject.masksToBounds = YES; L.sublayers.lastObject.contentsGravity = kCAGravityLeft;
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
    if ([l[0] isEqual:@"zoom"]) { [K zoomerTout:x < 100 ? loupe() - .1 : x > 192 ? loupe() + .1 : 1]; return [self habiller]; }
    if ([l[0] isEqual:@"themes"]) { [K performSelector:@selector(theme:) withObject:@[ @"nuit", @"ambre", @"sauge", @"violette" ][MAX(0, MIN(3, (int)((x - 14) / 66)))]]; return [self habiller]; }
    [K performSelector:@selector(finMenu)];
    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    if (![l[2] isKindOfClass:NSString.class]) { void (^f)(void) = l[2]; return f(); }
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

#include "mac/barre.m"
#include "mac/extensions.m"
#include "mac/traduire.m"

#pragma mark - L'application
@implementation Kumo
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    CTFontManagerRegisterFontsForURL((__bridge CFURLRef)[NSURL fileURLWithPath:[coin() stringByAppendingPathComponent:@"pages/Newsreader.ttf"]], kCTFontManagerScopeProcess, NULL);
    historique = [[Carnet alloc] initAvec:@"historique"]; favoris = [[Carnet alloc] initAvec:@"favoris"];
    fenetres = [NSMutableArray new]; [self batir];
    // Les boutons « retour » et « suivant » de la souris : WebKit les donnerait à la page, qui n'en fait rien. Certaines souris envoient plutôt un balayage.
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskOtherMouseDown | NSEventMaskOtherMouseUp | NSEventMaskSwipe handler:^NSEvent *(NSEvent *e) {
        NSUInteger i = e.window ? [fenetres indexOfObjectPassingTest:^BOOL(Kumo *k, NSUInteger n, BOOL *f) { return k.fenetre == e.window; }] : NSNotFound; if (i == NSNotFound) return e; Kumo *k = fenetres[i];
        if (e.type == NSEventTypeSwipe) { if (!e.deltaX) return e; e.deltaX > 0 ? [k reculer] : [k avancer]; return nil; }
        if (e.buttonNumber != 3 && e.buttonNumber != 4) return e; if (e.type == NSEventTypeOtherMouseUp) e.buttonNumber == 3 ? [k reculer] : [k avancer]; return nil;
    }];
    dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0, DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL, dispatch_get_main_queue());
    dispatch_source_set_event_handler(s, ^{ (void)s; for (Kumo *k in fenetres) [k endormir:1]; }); dispatch_resume(s);
    // Les règles d'abord : rien ne se charge sans blocage. Déjà compilées, elles arrivent en un instant.
    [self premierChoix]; [self reprendre:^{ historique = [[Carnet alloc] initAvec:@"historique"]; favoris = [[Carnet alloc] initAvec:@"favoris"]; [self extensions:^{ [self regler:^{
        NSArray *a = NSProcessInfo.processInfo.arguments; NSUInteger i = [a indexOfObject:@"--mesure"];
        if ([a containsObject:@"--dixten"]) { mesure = YES; return [self essaiDixten]; }
        if ([a containsObject:@"--video"]) { mesure = YES; [self ouvrir:[NSURL URLWithString:a[[a indexOfObject:@"--video"] + 1]] actif:YES]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self prendreVideo:a.lastObject]; }); return; }
        if ([a containsObject:@"--plein"]) { mesure = YES; [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; NSString *(^ou)(void) = ^{ NSButton *b = [self.fenetre standardWindowButton:0], *v = [self.fenetre standardWindowButton:2]; NSRect r = [b convertRect:b.bounds toView:nil], z = [v convertRect:v.bounds toView:nil]; return [NSString stringWithFormat:@"rouge %.0f,%.0f vert %.0f sous le haut de %.0f, visible %d", r.origin.x, r.origin.y, z.origin.x, self.fenetre.frame.size.height - NSMaxY(r), !b.hiddenOrHasHiddenAncestor]; };
            NSArray *E = @[ ^{ printf("avant   : %s\n", ou().UTF8String); [self.fenetre toggleFullScreen:nil]; }, ^{ [BW.vue evaluateJavaScript:@"(()=>{const r=[...document.querySelectorAll('.k-feu')].map(e=>{const b=e.getBoundingClientRect();return [b.x,b.y,b.width].map(Math.round).join()});return r.join(' ')+' '+getComputedStyle(document.querySelector('#k-fermer')).backgroundColor})()" completionHandler:^(id r, NSError *e) { printf("plein   : %s\n", [r description].UTF8String); }]; [self photoVers:@"plein.png"]; }, ^{ [self.fenetre toggleFullScreen:nil]; }, ^{ printf("après   : %s\n", ou().UTF8String); [self photoVers:@"apres.png"]; }, ^{ fflush(stdout); exit(0); } ]; __block NSUInteger n = 0; [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *t) { if (n < E.count) ((void (^)(void))E[n++])(); }]; return; }
        if ([a containsObject:@"--page"]) { // --page adresse code secondes : ouvre, exécute, photographie la fenêtre, dit le titre et où vont les fenêtres ouvertes
            mesure = YES; NSUInteger q = [a indexOfObject:@"--page"]; if (a.count < q + 4) exit(2); [self ouvrir:[NSURL URLWithString:a[q + 1]] actif:YES]; Onglet *o = self.actuel;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [o.web evaluateJavaScript:a[q + 2] completionHandler:^(id r, NSError *e) { printf("fait : %s\n", [[r ?: e description] UTF8String]); fflush(stdout); }]; });
            if (doigt && NSProcessInfo.processInfo.environment[@"KUMO_TOUCHER"]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ // un doigt au bout droit d'un autre onglet : il s'ouvre et reste ; un deuxième toucher sur sa croix le ferme
                [self ouvrir:[NSURL URLWithString:@"https://example.org/"] actif:NO]; [self.barre ranger:NO]; void (^toucher)(Onglet *) = ^(Onglet *t) { NSPoint p = [self.barre convertPoint:NSMakePoint(CGRectGetMinX(t.boite.superlayer.frame) + CGRectGetMaxX(t.boite.frame) - 12, M + HB / 2) toView:nil]; for (int k = 0; k < 2; k++) { NSEvent *e = [NSEvent mouseEventWithType:k ? NSEventTypeLeftMouseUp : NSEventTypeLeftMouseDown location:p modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:self.fenetre.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1]; k ? [self.barre mouseUp:e] : [self.barre mouseDown:e]; } };
                Onglet *t = self.onglets.lastObject; for (int k = 0; k < 2; k++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (1 + k) * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ toucher(t); printf("toucher %d : %lu onglets, ouvert %d\n", k + 1, self.onglets.count, self.actuel == t); fflush(stdout); }); });
            if (NSProcessInfo.processInfo.environment[@"KUMO_FAUX_PLEIN"]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self arrondir:NO]; }); // le dessin du plein écran, sans prendre l'écran
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (6 + [a[q + 3] intValue]) * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self photoVers:@"page.png"]; printf("titre : %s, %lu onglets, zoom %.2f\n", o.web.title.UTF8String, self.onglets.count, o.web.pageZoom); fflush(stdout); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self.cle finir:@{ @"erreur": @"annule" }]; exit(0); }); }); return; }
        if (([a containsObject:@"--gestes"] || [a containsObject:@"--fenetres"]) && [NSBundle.mainBundle.bundleIdentifier isEqual:@"local.kumo.browser"]) { printf("non : cet essai change des réglages, pas sur le vrai Kumo\n"); exit(1); }
        if ([a containsObject:@"--fenetres"]) return [self essaiFenetres];
        if ([a containsObject:@"--gestes"]) { mesure = YES; self.fenetre.level = NSFloatingWindowLevel; [self.fenetre setContentSize:NSMakeSize(1180, 760)]; for (NSString *u in @[ ACCUEIL, @"https://fr.wikipedia.org/wiki/Nuage", @"https://example.com/" ]) [self ouvrir:[NSURL URLWithString:u] actif:[u isEqual:ACCUEIL]]; [historique noter:@"https://example.com/page" titre:@"Exemple"]; NSString *j = [NSString stringWithContentsOfFile:a[[a indexOfObject:@"--gestes"] + 1] encoding:NSUTF8StringEncoding error:nil];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [BW.vue callAsyncJavaScript:j arguments:@{} inFrame:nil inContentWorld:WKContentWorld.pageWorld completionHandler:^(id r, NSError *e) { printf("%s\n", [[r ?: e.userInfo description] UTF8String]); fflush(stdout); [self photoVers:@"gestes.png"]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ exit(0); }); }]; }); return; }
        if ([a containsObject:@"--interface"]) { mesure = YES; return [self essaiInterface]; }
        if ([a containsObject:@"--pubs"]) { mesure = YES; return [self essaiPubs]; }
        if ([a containsObject:@"--reste"]) { mesure = YES; return [self ouvrir:[NSURL URLWithString:a[[a indexOfObject:@"--reste"] + 1]] actif:YES]; } // une page, sans toucher à la session
        if ([a containsObject:@"--laisser"] || [a containsObject:@"--reprendre"]) { mesure = YES; return [self essaiPassage:a]; }
        if ([a containsObject:@"--score"]) { mesure = YES; [self ouvrir:[NSURL URLWithString:@"https://browserbench.org/Speedometer3.1/?startAutomatically=true&iterationCount=5"] actif:YES]; Onglet *o = self.actuel; __block int n = 0;
            [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *t) { [o.web evaluateJavaScript:@"document.querySelector('#result-number')?.textContent??''" completionHandler:^(NSString *r, NSError *e) { if (r.length || n++ > 40) { [t invalidate]; printf("score %s\n", r.UTF8String); fflush(stdout); [NSApp terminate:nil]; } }]; }]; return; }
        if ([a containsObject:@"--youtube"]) { mesure = YES; return [self essaiYoutube:a[[a indexOfObject:@"--youtube"] + 1]]; }
        if ([a containsObject:@"--demo"]) { mesure = YES; return [self demo]; }
        if (i != NSNotFound) { mesure = YES; [self mesurer:[a subarrayWithRange:NSMakeRange(i + 1, a.count - i - 1)].mutableCopy]; return; }
        NSArray *l = [NSUserDefaults.standardUserDefaults arrayForKey:@"session"]; NSUInteger k = [NSUserDefaults.standardUserDefaults integerForKey:@"actuel"];
        NSArray *autres = doigt ? nil : [NSUserDefaults.standardUserDefaults arrayForKey:@"autres"]; [self remplir:l actuel:k]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self surveillerDefaut]; }); for (NSDictionary *x in autres) [self fenetre:NO puis:^(Kumo *n) { [n remplir:x[@"onglets"] actuel:[x[@"actuel"] unsignedIntegerValue]]; }];
        if (NSProcessInfo.processInfo.environment[@"KUMO_ESSAI_BASCULE"]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self basculer]; });
    }]; }]; }];
}
- (void)batir {
    [fenetres addObject:self]; self.choisi = -1; self.onglets = [NSMutableArray new]; self.regles = [NSMutableArray new];
    self.fenetre = [[NSWindow alloc] initWithContentRect:NSScreen.mainScreen.visibleFrame styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
    NSWindow *f = self.fenetre; f.titlebarAppearsTransparent = YES; f.titleVisibility = NSWindowTitleHidden; f.delegate = self; f.releasedWhenClosed = NO; f.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary; f.title = @"kumo.";
    if (doigt) for (int b = 0; b < 3; b++) [f standardWindowButton:b].hidden = YES; else { NSRect e = NSScreen.mainScreen.visibleFrame; [f setFrame:NSInsetRect(e, MAX(0, (e.size.width - 1440) / 2), MAX(0, (e.size.height - 900) / 2)) display:NO]; if (fenetres.count > 1) { NSRect q = K.fenetre.frame; [f setFrame:NSOffsetRect(q, 28, -28) display:NO]; } else if (!essai()) [f setFrameAutosaveName:@"kumo"]; f.minSize = NSMakeSize(620, 400); }
    [self mode]; [self icones]; if (!self.prises) self.prises = fenetres.firstObject.prises ?: [NSMutableArray new]; self.fermes = [NSMutableArray new];
    NSView *v = f.contentView; v.wantsLayer = YES; NSRect r = v.bounds;
    self.dessins = fenetres.firstObject.dessins ?: [NSCache new]; self.barre = (Barre *)[[doigt ? Barre.class : BarreWeb.class alloc] initWithFrame:NSMakeRect(0, r.size.height - HB - 2 * M, r.size.width, HB + 2 * M)]; self.barre.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; if (!doigt) ((BarreWeb *)self.barre).k = self;
    self.page = [[NSView alloc] initWithFrame:doigt ? NSMakeRect(0, 0, r.size.width, r.size.height - HB - 2 * M) : NSMakeRect(M, M, r.size.width - 2 * M, r.size.height - HB - 3 * M)]; self.page.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.page.wantsLayer = YES; if (!doigt) [self arrondir:YES];
    self.cadre = [Cadre new]; [v addSubview:self.page]; [v addSubview:self.cadre]; [v addSubview:self.barre]; if (doigt) [self arrondir:YES]; [self menus];
    WKWebViewConfiguration *c = self.conf = [WKWebViewConfiguration new]; c.applicationNameForUserAgent = [NSString stringWithFormat:@"Version/%@ Safari/605.1.15", (doigt ? nil : [NSBundle bundleWithPath:@"/Applications/Safari.app"].infoDictionary[@"CFBundleShortVersionString"]) ?: @"17.6"]; c.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    if ([NSProcessInfo.processInfo.arguments filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH '--'"]].count) c.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore; // essais : aucune trace
    static WKWebsiteDataStore *__weak secret; if (self.prive) { WKWebsiteDataStore *m = secret ?: WKWebsiteDataStore.nonPersistentDataStore; secret = m; c.websiteDataStore = m; } // privé : en mémoire, commun aux fenêtres privées, et oublié avec la dernière
    if (doigt) @try { // réglages internes de WebKit, sans garantie : s'ils manquent, on s'en passe
        id g = [NSClassFromString(@"_WKProcessPoolConfiguration") new]; [g setValue:@NO forKey:@"prewarmsProcessesAutomatically"]; [g setValue:@NO forKey:@"usesWebProcessCache"]; [g setValue:@NO forKey:@"pageCacheEnabled"];
        SEL s = NSSelectorFromString(@"_initWithConfiguration:"); WKProcessPool *p = [WKProcessPool alloc]; if (g && [p respondsToSelector:s]) c.processPool = ((id (*)(id, SEL, id))[p methodForSelector:s])(p, s, g);
    } @catch (NSException *e) { NSLog(@"kumo : mémoire %@", e.reason); }
    c.preferences.javaScriptCanOpenWindowsAutomatically = NO; // une fenêtre ne s'ouvre que si on a cliqué
    [c setURLSchemeHandler:self forURLScheme:@"kumo"]; [c.userContentController addScriptMessageHandler:self name:@"kumo"]; if (@available(macOS 12.3, *)) c.preferences.elementFullscreenEnabled = YES;
    if (!doigt) { [NSNotificationCenter.defaultCenter addObserverForName:NSPreferredScrollerStyleDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { [self scripts]; }]; [self preparer:c]; [c.userContentController addScriptMessageHandler:self contentWorld:WKContentWorld.defaultClientWorld name:@"page"]; } [c.userContentController addScriptMessageHandlerWithReply:self.cle = [Cle new] contentWorld:WKContentWorld.pageWorld name:@"cle"]; [self scripts];
    [self.barre habiller]; if (doigt) [f makeKeyAndOrderFront:nil]; else { __block BOOL vu = NO; void (^paraitre)(void) = ^{ if (vu) return; vu = YES; if (essai()) { [f orderFrontRegardless]; [self surveillerFeux]; return [self feux]; } [f makeKeyAndOrderFront:nil]; [self surveillerFeux]; [self feux]; [NSApp activateIgnoringOtherApps:YES]; }; BW.quandPret = paraitre; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), paraitre); } if (doigt) [NSApp activateIgnoringOtherApps:YES];
    if (fenetres.count == 1 && [NSUserDefaults.standardUserDefaults boolForKey:@"plein"]) [f toggleFullScreen:nil];
}
- (void)regler:(void (^)(void))suite {
    NSArray *f = [[NSFileManager.defaultManager contentsOfDirectoryAtPath:[coin() stringByAppendingPathComponent:@"filtres"] error:nil] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH 'pubs-'"]];
    NSString *v = [[NSString alloc] initWithData:ressource(@"filtres/version") encoding:NSUTF8StringEncoding] ?: @"0"; WKContentRuleListStore *s = WKContentRuleListStore.defaultStore; NSDate *t = NSDate.date;
    __block NSUInteger i = 0; __block void (^un)(void); __block BOOL dit = NO; void (^fini)(void) = ^{ if (!dit) { dit = YES; suite(); } };
    un = ^{
        if (i >= f.count) { NSLog(@"kumo : %lu listes en %.1f s", self.regles.count, -t.timeIntervalSinceNow); fini(); un = nil; return; }
        NSString *z = f[i++], *n = [z hasSuffix:@".z"] ? z.stringByDeletingPathExtension : z, *cle = [NSString stringWithFormat:@"%@-%@", v, n];
        void (^pose)(WKContentRuleList *, NSError *) = ^(WKContentRuleList *l, NSError *e) { if (l) { [self.regles addObject:l]; if (doigt ? !oui(@"avecPubs") : [self.bloqueur isEqual:@"integre"]) [self.conf.userContentController addContentRuleList:l]; } else NSLog(@"kumo : règle %@ %@", n, e); dispatch_async(dispatch_get_main_queue(), un); };
        [s lookUpContentRuleListForIdentifier:cle completionHandler:^(WKContentRuleList *l, NSError *e) {
            if (l) return pose(l, nil);
            // Première fois seulement : on compile, une liste à la fois pour ménager la mémoire, sans faire attendre la fenêtre.
            fini(); dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ NSData *d = ressource([@"filtres/" stringByAppendingString:z]); if ([z hasSuffix:@".z"]) d = [d decompressedDataUsingAlgorithm:NSDataCompressionAlgorithmZlib error:nil]; NSString *j = [[NSString alloc] initWithData:d ?: NSData.data encoding:NSUTF8StringEncoding];
                dispatch_async(dispatch_get_main_queue(), ^{ [s compileContentRuleListForIdentifier:cle encodedContentRuleList:j completionHandler:pose]; }); });
        }];
    };
    un();
}
- (void)reveiller:(Onglet *)o {
    if (o.web) return;
    [self installer:o web:[[WKWebView alloc] initWithFrame:self.page.bounds configuration:o.conf ?: self.conf]]; WKWebView *w = o.web;
    if (o.etat) { w.interactionState = o.etat; o.etat = nil; } else [w loadRequest:[NSURLRequest requestWithURL:o.url]];
}
- (void)installer:(Onglet *)o web:(WKWebView *)w {
    o.web = w; w.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.navigationDelegate = self; w.UIDelegate = self; w.allowsBackForwardNavigationGestures = YES; w.allowsMagnification = YES;
    if (doigt) w.underPageBackgroundColor = couleur(FOND); // sur Mac, celle de la page, comme côté Firefox
    for (NSString *k in @[ @"title", @"URL", @"loading", @"canGoBack", @"canGoForward" ]) [w addObserver:self forKeyPath:k options:0 context:(__bridge void *)o];
    [self loupe:w url:o.url]; if (!doigt) [self soigner:o];
}
- (void)lacher:(Onglet *)o { if (!o.web) return; if (o.ecoute) { [o.web removeObserver:self forKeyPath:@"_isPlayingAudio" context:(__bridge void *)o]; o.ecoute = NO; } for (NSString *k in @[ @"title", @"URL", @"loading", @"canGoBack", @"canGoForward" ]) [o.web removeObserver:self forKeyPath:k context:(__bridge void *)o]; [o.web removeFromSuperview]; o.web = nil; o.occupe = NO; }
// Peu de pages vivantes à la fois ; les autres gardent leur historique et reviennent où elles en étaient.
- (void)endormir:(NSUInteger)garder {
    NSMutableArray *v = [NSMutableArray new]; for (Onglet *o in self.onglets) if (o.web && o != self.actuel && !(o.ouvreur && [self.onglets containsObject:o.ouvreur]) && ![[self.onglets valueForKey:@"ouvreur"] containsObject:o] && o.web.cameraCaptureState == 0 && o.web.microphoneCaptureState == 0) [v addObject:o];
    [v sortUsingComparator:^(Onglet *a, Onglet *b) { return a.vu < b.vu ? NSOrderedDescending : NSOrderedAscending; }];
    for (NSUInteger i = garder; i < v.count; i++) { Onglet *o = v[i]; o.etat = o.web.interactionState; [self lacher:o]; }
}
- (void)observeValueForKeyPath:(NSString *)k ofObject:(WKWebView *)w change:(NSDictionary *)c context:(void *)x {
    Onglet *o = (__bridge Onglet *)x; if ([k isEqual:@"_isPlayingAudio"]) { o.son = [[w valueForKey:k] boolValue]; return [self.barre ranger:YES]; } if ([k isEqual:@"URL"]) [self loupe:w url:w.URL];
    if (w.URL) o.url = w.URL; if (w.title.length) o.titre = w.title; BOOL avant = o.occupe; o.occupe = w.loading; if (o.occupe && !avant) o.traduite = NO;
    if (!mesure && !self.prive && avant && !o.occupe && o.hote) [historique noter:o.url.absoluteString titre:o.titre];
    if (!doigt && oui(@"transparence")) { if (o == self.actuel && [k isEqual:@"URL"]) [self arrondir:!(self.fenetre.styleMask & NSWindowStyleMaskFullScreen)]; if ([k isEqual:@"loading"] && o.hote) [w evaluateJavaScript:[NSString stringWithFormat:@"globalThis.kumoVerre?.(true,%d)", sombre()] inFrame:nil inContentWorld:WKContentWorld.defaultClientWorld completionHandler:nil]; }
    if ([k isEqual:@"URL"]) [self icone:o]; if ((avant && !o.occupe) || [k isEqual:@"title"]) [self garder]; if (avant && !o.occupe) { [self.barre grouper]; if (!doigt) [self icone:o]; }
    [self.barre habillerOnglet:o]; [self.barre ranger:YES];
}
- (void)icone:(Onglet *)o {
    NSCache *c = self.dessins; NSString *h = [o.url.scheme hasPrefix:@"http"] ? o.url.host : nil; if (!h) { o.icone = nil; return; }
    NSImage *i = [c objectForKey:h]; if (!i && !doigt && (i = [[NSImage alloc] initWithContentsOfFile:[self fichierIcone:h]])) [c setObject:i forKey:h]; static NSMutableSet *vues; if (!vues) vues = [NSMutableSet new]; if (i) { o.icone = i; if (doigt || [vues containsObject:h]) return; } else o.icone = nil;
    NSURL *u = o.url; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (doigt ? 1200 : 350) * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        [o.web evaluateJavaScript:!doigt ? @"(()=>{const t=e=>/svg/.test(e.type+e.href)?64:Math.max(...(e.sizes?.value.match(/\\d+/g)??[32]).map(Number)),l=[...document.querySelectorAll('link[rel~=icon]')].sort((a,b)=>Math.abs(t(a)-48)-Math.abs(t(b)-48));return location.hostname+'\\n'+(l[0]?.href??location.origin+'/favicon.ico')})()" : @"(()=>{const l=[...document.querySelectorAll('link[rel~=icon],link[rel=apple-touch-icon]')].filter(e=>!/svg/.test(e.type+e.href)).sort((a,b)=>Math.abs((parseInt(a.sizes?.value)||32)-64)-Math.abs((parseInt(b.sizes?.value)||32)-64));return l[0]?.href??location.origin+'/favicon.ico'})()" completionHandler:^(NSString *s, NSError *e) { if (!doigt) { NSArray *q = [s isKindOfClass:NSString.class] ? [s componentsSeparatedByString:@"\n"] : nil; if (q.count != 2 || ![q[0] isEqual:h]) return; s = q[1]; [vues addObject:h]; } // la page a pu changer de site entre-temps
            NSURL *v = [s isKindOfClass:NSString.class] ? [NSURL URLWithString:s] : nil; if (![@[ @"https", @"http", @"data" ] containsObject:v.scheme ?: @""]) return;
            [[NSURLSession.sharedSession dataTaskWithURL:v completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { NSImage *g = d.length < 600000 ? [[NSImage alloc] initWithData:d] : nil; if (!g) return;
                dispatch_async(dispatch_get_main_queue(), ^{ [c setObject:g forKey:h]; if (!doigt) [self garderIcone:g pour:h]; if ([o.url.host isEqual:u.host]) { o.icone = g; [self.barre habillerOnglet:o]; } }); }] resume]; }]; });
}
- (NSArray *)liste { NSMutableArray *a = [NSMutableArray new]; for (Onglet *o in self.onglets) if (o.url && ![o.url.scheme hasPrefix:@"webkit-ext"]) [a addObject:@[ o.url.absoluteString, o.titre ?: @"", @(o.epingle) ]]; return a; }
- (void)garder {
    if (mesure) return; NSMutableArray *S = [NSMutableArray new]; for (Kumo *k in fenetres) if (!k.prive && k.onglets.count) [S addObject:@{ @"onglets": [k liste], @"actuel": @(k.actuel ? [k.onglets indexOfObject:k.actuel] : 0) }]; if (!S.count) return;
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; [u setObject:S[0][@"onglets"] forKey:@"session"]; [u setObject:S[0][@"actuel"] forKey:@"actuel"]; [u setObject:[S subarrayWithRange:NSMakeRange(1, S.count - 1)] forKey:@"autres"];
}
- (void)remplir:(NSArray *)l actuel:(NSUInteger)k {
    for (NSArray *x in l) if ([x isKindOfClass:NSArray.class] && x.count > 1) { Onglet *o = [Onglet new]; o.url = [NSURL URLWithString:x[0]]; o.titre = x[1]; o.epingle = x.count > 2 && [x[2] boolValue]; if (o.url) [self.onglets addObject:o]; }
    if (self.onglets.count) [self montrer:self.onglets[MIN(k, self.onglets.count - 1)]]; else [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES];
}
- (void)ouvrir:(NSURL *)u actif:(BOOL)a {
    Onglet *o = [Onglet new]; o.url = u; NSUInteger i = self.actuel ? [self.onglets indexOfObject:self.actuel] + 1 : self.onglets.count; if ([u.scheme isEqual:@"kumo"]) i = self.onglets.count; if (!doigt && !a) { NSUInteger s = self.dernier ? [self.onglets indexOfObject:self.dernier] : NSNotFound; if (s != NSNotFound) i = s + 1; self.dernier = o; }
    if (!doigt) { NSUInteger e = 0; while (e < self.onglets.count && self.onglets[e].epingle) e++; i = MAX(i, e); }
    [self.onglets insertObject:o atIndex:i]; if (a) [self montrer:o]; else { if (!doigt) { [self reveiller:o]; o.web.hidden = YES; o.web.frame = self.page.bounds; [self.page addSubview:o.web]; } [self.barre ranger:YES]; } [self garder];
}
- (void)montrer:(Onglet *)o {
    [self finMenu]; Onglet *v = self.actuel; self.actuel = o; self.dernier = nil; if (!doigt && !BW.vue) { [self reveiller:o]; [BW demarrer]; } o.vu = CACurrentMediaTime(); [self finChamp]; [self reveiller:o];
    if (o.web.superview != self.page) { o.web.frame = self.page.bounds; [self.page addSubview:o.web]; } o.web.hidden = NO; if (v != o) v.web.hidden = YES;
    [CATransaction begin]; [CATransaction setDisableActions:YES]; if (v) [self.barre habillerOnglet:v]; if (o.boite) [self.barre habillerOnglet:o]; [CATransaction commit];
    [self.barre ranger:YES]; [self.fenetre makeFirstResponder:o.web]; if (!doigt && oui(@"transparence")) [self arrondir:!(self.fenetre.styleMask & NSWindowStyleMaskFullScreen)]; [self endormir:doigt ? 3 : 14]; [self garder]; [self suivreDixten:v];
}
- (void)fermer:(Onglet *)o {
    NSUInteger i = [self.onglets indexOfObject:o]; if (i == NSNotFound) return; if (self.onglets.count == 1) { [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; i = [self.onglets indexOfObject:o]; }
    if (!doigt && self.onglets.count == 1 && fenetres.count > 1) return [self.fenetre performClose:nil];
    if (o.hote) { [self.fermes addObject:o.url]; if (self.fermes.count > 30) [self.fermes removeObjectAtIndex:0]; }
    [self.onglets removeObject:o]; CALayer *b = o.boite; b.zPosition = -1; [CATransaction begin]; [CATransaction setAnimationDuration:.2]; b.opacity = 0; if (!calme()) b.transform = CATransform3DMakeScale(.9, .9, 1); [CATransaction commit]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [b removeFromSuperlayer]; });
    if (self.actuel == o) { self.actuel = nil; [self montrer:self.onglets[MIN(i, self.onglets.count - 1)]]; } [self lacher:o]; [self.barre ranger:YES]; [self garder];
}
#pragma mark Recherche
- (CGFloat)largeurChamp { NSString *t = self.champ.stringValue.length ? self.champ.stringValue : self.champ.placeholderString; CGFloat w = ceil([t sizeWithAttributes:@{ NSFontAttributeName: self.champ.font }].width) + 46; return MIN(MAX(w, 160), MIN(600, self.fenetre.contentView.bounds.size.width - 40)); }
- (void)etirer:(NSRect)de { // l'état final tout de suite, l'élan par-dessus
    NSView *f = self.fondChamp; CGFloat L = [self largeurChamp], T = self.fenetre.contentView.bounds.size.width, x = MAX(20, MIN(de.origin.x, T - L - 20)); NSRect r = f.frame; r.origin.x = x; r.size.width = L; f.frame = r; NSRect c = self.champ.frame; c.size.width = L - 40; self.champ.frame = c;
    if (fabs(de.size.width - L) < 1 && fabs(de.origin.x - x) < 1) return; depuis(f.layer, @"bounds.size.width", @(de.size.width), .34, 0); depuis(f.layer, @"position.x", @(f.layer.position.x + de.origin.x - x), .34, 0);
}
- (void)chercher {
    if (BW) return [BW js:@"kumo.chercher()"]; if (self.fondChamp) return; Onglet *o = self.actuel; NSRect b = [self.barre convertRect:NSRectFromCGRect(o.boite.superlayer.frame) toView:self.fenetre.contentView]; b.origin.x += o.boite.frame.origin.x; b.size.width = o.large;
    NSView *f = self.fondChamp = [[NSView alloc] initWithFrame:NSMakeRect(b.origin.x, self.fenetre.contentView.bounds.size.height - M - CREUX - HO, b.size.width, HO)]; f.wantsLayer = YES; f.layer.masksToBounds = YES; f.layer.cornerRadius = HO / 2; f.layer.cornerCurve = kCACornerCurveContinuous; f.layer.backgroundColor = melange(melange(couleur(LENTILLE), couleur(MASSE), .2), couleur(FOND), .3).CGColor; f.layer.borderWidth = 1.5; f.layer.borderColor = [couleur(ACCENT) colorWithAlphaComponent:.55].CGColor;
    f.autoresizingMask = NSViewMinYMargin; NSTextField *c = self.champ = [[NSTextField alloc] initWithFrame:NSZeroRect]; c.bezeled = NO; c.drawsBackground = NO; c.focusRingType = NSFocusRingTypeNone; c.font = [NSFont systemFontOfSize:16]; c.textColor = couleur(ENCRE); c.placeholderString = mot(@"chercher"); c.delegate = self; c.cell.scrollable = YES; c.cell.wraps = NO; c.cell.usesSingleLineMode = YES; if (self.trouve) c.placeholderString = mot(@"trouver");
    c.stringValue = self.trouve || [o.url.scheme isEqual:@"kumo"] ? @"" : (o.url.absoluteString.stringByRemovingPercentEncoding ?: o.url.absoluteString) ?: @"";
    CGFloat h = ceil(c.cell.cellSize.height), bas = -c.font.descender, creux = (HO - c.font.capHeight) / 2 - bas; c.frame = NSMakeRect(20, round(creux), 100, h); // centré sur la hauteur des lettres
    [f addSubview:c]; [self.fenetre.contentView addSubview:f]; [self etirer:b]; [self.fenetre makeFirstResponder:c]; [c selectText:nil]; ((NSTextView *)c.currentEditor).insertionPointColor = couleur(ACCENT);
    depuis(f.layer, @"opacity", @0, .14, 0); c.wantsLayer = YES; depuis(c.layer, @"opacity", @0, .22, .05);
}
- (void)controlTextDidChange:(NSNotification *)n {
    if (self.trouve) { [self.actuel.web findString:self.champ.stringValue withConfiguration:[WKFindConfiguration new] completionHandler:^(WKFindResult *x) {}]; return [self etirer:self.fondChamp.frame]; }
    NSString *q = self.champ.stringValue.lowercaseString; NSMutableArray *t = [NSMutableArray new]; NSMutableSet *vus = [NSMutableSet new]; self.choisi = -1;
    if (q.length) for (Carnet *c in @[ favoris, historique ]) for (NSArray *x in c.l) { if (t.count >= 5) break; NSString *u = x[0]; if ([vus containsObject:u]) continue; NSString *h = [NSURL URLWithString:u].host ?: @""; if ([h hasPrefix:@"www."]) h = [h substringFromIndex:4]; if ([h hasPrefix:q] || [[x[1] lowercaseString] containsString:q] || (q.length > 3 && [u.lowercaseString containsString:q])) { [vus addObject:u]; [t addObject:@[ u, [x[1] length] ? x[1] : h, h ]]; } }
    self.trouves = t; [self etirer:self.fondChamp.frame]; [self proposer];
}
- (void)proposer {
    BOOL deja = self.idees != nil; [self.idees removeFromSuperview]; self.idees = nil; if (!self.trouves.count) return; NSRect f = self.fondChamp.frame; f.size.width = MAX(f.size.width, 420); f.origin.x = MIN(f.origin.x, self.fenetre.contentView.bounds.size.width - f.size.width - 20); CGFloat h = 12 + 52 * self.trouves.count;
    Idees *v = [[Idees alloc] initWithFrame:NSMakeRect(f.origin.x, f.origin.y - h - 6, f.size.width, h)]; v.autoresizingMask = NSViewMinYMargin; self.idees = v; [self.fenetre.contentView addSubview:v]; [v habiller]; if (!deja) { depuis(v.layer, @"opacity", @0, .16, 0); depuis(v.layer, @"position.y", @(v.layer.position.y + 12), .34, 0); }
}
- (void)prendre:(NSInteger)i { if (i < 0 || i >= (NSInteger)self.trouves.count) return; NSURL *u = [NSURL URLWithString:self.trouves[i][0]]; [self finChamp]; if (u) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; }
- (void)trouver { if (BW) return [BW js:@"pontTrouver()"]; self.trouve = YES; [self chercher]; }
- (void)finChamp { self.trouve = NO; NSView *f = self.fondChamp; if (!f) return; [self.idees removeFromSuperview]; self.idees = nil; self.trouves = nil; self.choisi = -1; self.fondChamp = nil; self.champ.delegate = nil; self.champ = nil; [self.fenetre makeFirstResponder:self.actuel.web];
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *x) { x.duration = calme() ? 0 : .2; x.timingFunction = doux(); NSRect r = f.frame; r.size.width = MIN(r.size.width, MAX(120, self.actuel.large)); if (!calme()) f.animator.frame = r; f.animator.alphaValue = 0; } completionHandler:^{ [f removeFromSuperview]; }]; }
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)s {
    if (s == @selector(moveDown:) || s == @selector(moveUp:)) { NSInteger n = self.trouves.count; if (!n) return NO; self.choisi = s == @selector(moveDown:) ? MIN(n - 1, self.choisi + 1) : MAX(-1, self.choisi - 1); [(Idees *)self.idees habiller]; return YES; }
    if (s == @selector(insertNewline:) && self.trouve) { [self.actuel.web findString:c.stringValue withConfiguration:[WKFindConfiguration new] completionHandler:^(WKFindResult *x) { if (!x.matchFound) NSBeep(); }]; return YES; }
    if (s == @selector(insertNewline:) && self.choisi >= 0) { NSInteger i = self.choisi; dispatch_async(dispatch_get_main_queue(), ^{ [self prendre:i]; }); return YES; }
    if (s == @selector(insertNewline:)) { NSURL *u = adresse(c.stringValue); dispatch_async(dispatch_get_main_queue(), ^{ [self finChamp]; if (u) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; }); return YES; }
    if (s == @selector(cancelOperation:)) { dispatch_async(dispatch_get_main_queue(), ^{ [self finChamp]; }); return YES; } return NO;
}
- (void)controlTextDidEndEditing:(NSNotification *)n { NSTextField *c = n.object; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 80 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (c == self.champ && !c.currentEditor) [self finChamp]; }); }
#pragma mark Pages de Kumo
- (void)webView:(WKWebView *)w startURLSchemeTask:(id<WKURLSchemeTask>)t {
    if (!doigt && [self image:t]) return; NSURL *u = t.request.URL; NSString *n = u.lastPathComponent, *p = [u.host isEqual:@"pages"] ? [@"pages" stringByAppendingPathComponent:n] : nil; NSData *d = p ? ressource(p) : nil;
    if ([u.host isEqual:@"donnees"] && [t.request.mainDocumentURL.scheme isEqual:@"kumo"]) d = [n hasPrefix:@"favoris"] ? favoris.json : historique.json;
    if (!d) return [t didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorFileDoesNotExist userInfo:nil]];
    NSString *m = @{ @"html": @"text/html", @"png": @"image/png", @"ttf": @"font/ttf", @"json": @"application/json", @"css": @"text/css", @"js": @"text/javascript", @"mjs": @"text/javascript", @"svg": @"image/svg+xml" }[n.pathExtension] ?: @"application/octet-stream";
    if ([n.pathExtension isEqual:@"css"]) { // les feuilles de la version Firefox, avec le thème choisi
        NSMutableString *s = [[NSMutableString alloc] initWithData:d encoding:NSUTF8StringEncoding]; for (NSString *t in THEMES) [s replaceOccurrencesOfString:[NSString stringWithFormat:@"-moz-pref(\"kumo.theme\", \"%@\")", t] withString:[t isEqual:theme()] ? @"all" : @"not all" options:0 range:NSMakeRange(0, s.length)];
        [s replaceOccurrencesOfString:@"-moz-pref(\"kumo.leger\")" withString:doigt ? @"all" : @"not all" options:0 range:NSMakeRange(0, s.length)]; [s replaceOccurrencesOfString:@"chrome://kumo/content/" withString:@"" options:0 range:NSMakeRange(0, s.length)]; if (!doigt) [s replaceOccurrencesOfString:@"url(\"themes.css\")" withString:[NSString stringWithFormat:@"url(\"themes.css?%@\")", theme()] options:0 range:NSMakeRange(0, s.length)]; d = [s dataUsingEncoding:NSUTF8StringEncoding];
    }
    if (!doigt && [@[ @"js", @"mjs" ] containsObject:n.pathExtension]) { // les scripts de la version Firefox, tels quels : seules les adresses changent
        NSMutableString *s = [[NSMutableString alloc] initWithData:d encoding:NSUTF8StringEncoding]; for (NSString *x in @[ @"chrome://kumo/content/", @"resource://kumo/", @"resource://gre/modules/", @"resource:///modules/" ]) [s replaceOccurrencesOfString:x withString:@"kumo://pages/" options:0 range:NSMakeRange(0, s.length)]; d = [s dataUsingEncoding:NSUTF8StringEncoding];
    }
    if (!doigt && [n.pathExtension isEqual:@"html"]) {
        NSMutableString *s = [[NSMutableString alloc] initWithData:d encoding:NSUTF8StringEncoding]; [s replaceOccurrencesOfString:@"chrome://kumo/content/" withString:@"" options:0 range:NSMakeRange(0, s.length)];
        NSMutableDictionary *e = [self etat].mutableCopy; e[@"tous"] = [NSJSONSerialization JSONObjectWithData:ressource(@"mots.json") options:0 error:nil] ?: @{}; e[@"raccourcis"] = [NSJSONSerialization JSONObjectWithData:ressource(@"pages/raccourcis.json") options:0 error:nil] ?: @[]; if ([n isEqual:@"barre.html"]) e[@"etat"] = [BW etat];
        NSString *j = [json(e) stringByReplacingOccurrencesOfString:@"</" withString:@"<\\/"]; NSRange x = [s rangeOfString:@"<script"]; if (x.length) [s insertString:[NSString stringWithFormat:@"<script>const K=%@;</script><script src=\"pont.js\"></script>", j] atIndex:x.location]; d = [s dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([n.pathExtension isEqual:@"html"]) {
        NSMutableString *s = [[NSMutableString alloc] initWithData:d encoding:NSUTF8StringEncoding], *c = [NSMutableString new]; NSArray *N = @[ @"fond", @"carte", @"encre", @"encre2", @"accent", @"masse", @"lentille" ];
        for (int k = 0; k < 2; k++) { NSArray *v = [THEMES[theme()][k] componentsSeparatedByString:@" "]; [c appendString:k ? @"@media (prefers-color-scheme: dark) { :root {" : @":root {"]; for (int i = 0; i < 7; i++) [c appendFormat:@"--%@: %@;", N[i], v[i]]; unsigned x = 0; [[NSScanner scannerWithString:[v[7] substringFromIndex:1]] scanHexInt:&x]; [c appendFormat:@"--teinte: %u %u %u;}%@", x >> 16, x >> 8 & 255, x & 255, k ? @"}" : @""]; }
        NSRange js = [s rangeOfString:@"<script>"]; if (js.length) [s insertString:[NSString stringWithFormat:@"<script>const K=%@;</script>", [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:[self etat] options:0 error:nil] encoding:NSUTF8StringEncoding]] atIndex:js.location];
        [s replaceOccurrencesOfString:@"</style>" withString:[c stringByAppendingString:@"</style>"] options:0 range:NSMakeRange(0, s.length)]; d = [s dataUsingEncoding:NSUTF8StringEncoding];
    }
    [t didReceiveResponse:[[NSHTTPURLResponse alloc] initWithURL:u statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{ @"Content-Type": [m stringByAppendingString:@"; charset=utf-8"], @"Access-Control-Allow-Origin": @"kumo://pages" }]]; [t didReceiveData:d]; [t didFinish];
}
- (void)webView:(WKWebView *)w stopURLSchemeTask:(id<WKURLSchemeTask>)t {}
- (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m {
    Onglet *ici = nil; for (Kumo *k in fenetres) for (Onglet *o in k.onglets) if (o.web == m.webView) ici = o; Kumo *k = ici ? chezQui(ici) : nil; if (k && k != self) return [k userContentController:c didReceiveScriptMessage:m]; // l'onglet a changé de fenêtre
    if ([m.name isEqual:@"page"]) { NSDictionary *d = [m.body isKindOfClass:NSDictionary.class] ? m.body : @{}; if (m.webView != self.actuel.web) { if (!d[@"video"]) return; } else if (d[@"bouge"]) return [BW js:@"pontBouge()"]; else if ([d[@"survol"] isKindOfClass:NSString.class]) return [self survol:[d[@"survol"] length] > 2000 ? @"" : d[@"survol"]]; if (d[@"video"]) for (Onglet *o in self.onglets) if (o.web == m.webView) [BW js:[NSString stringWithFormat:@"pontVideo(%ld)", o.numero]]; return; }
    if ([m.frameInfo.securityOrigin.protocol isEqual:@"kumo"]) [self recevoir:m.body de:m.webView]; }
- (void)recevoir:(id)corps de:(WKWebView *)w {
    if ([corps isKindOfClass:NSDictionary.class]) { NSDictionary *d = corps; if ([d[@"enlever"] isKindOfClass:NSString.class]) { BOOL f = [d[@"de"] isEqual:@"favoris"]; [f ? favoris : historique enlever:d[@"enlever"]]; [Carnet oublier:d[@"enlever"] de:f ? @"favoris" : @"historique"]; }
        if (d[@"vider"]) { [historique.l removeAllObjects]; [historique ecrire]; [Carnet oublier:nil de:nil]; }
        if ([d[@"reglage"] isKindOfClass:NSString.class]) [self reglage:d[@"reglage"] valeur:d[@"valeur"]];
        if ([d[@"faire"] isKindOfClass:NSString.class]) { NSDictionary *F = @{ @"historique": @"voirHistorique", @"favoris": @"voirFavoris", @"telechargements": @"dossier", @"motsdepasse": @"motsApple", @"dixten": @"basculerDixten", @"motsApple": @"motsApple", @"quitter": @"quitter", @"fermerFenetre": @"fermerFenetre", @"partager": @"partagerPage", @"viderHistorique": @"viderHistorique", @"reculer": @"reculer", @"avancer": @"avancer", @"recharger": @"recharger", @"rechargerTout": @"rechargerTout", @"arreter": @"arreter", @"nouveau": @"nouveau", @"reduire": @"reduire", @"pleinEcran": @"pleinEcran", @"zoomer": @"zoomer", @"ouvrirUblock": @"ouvrirUblock", @"traduire": @"traduire", @"emmenager": @"emmenager", @"defaut": @"mettreParDefaut" }; if (F[d[@"faire"]]) [self performSelector:NSSelectorFromString(F[d[@"faire"]])]; }
        if ([d[@"theme"] isKindOfClass:NSString.class] && THEMES[d[@"theme"]]) [self theme:d[@"theme"]]; if (d[@"pubs"]) [self pubs]; if (!doigt && [d[@"bloquer"] isKindOfClass:NSString.class]) [self bloquer:d[@"bloquer"]]; if (d[@"moteur"]) [self changerMoteur];
        if (!doigt) { [self demandes:d]; if ([d[@"aller"] isKindOfClass:NSString.class] && [d[@"ou"] isEqual:@"page"] && [d[@"aller"] hasPrefix:@"kumo://pages/"]) return [self page:d[@"aller"]]; if ([d[@"aller"] isKindOfClass:NSString.class] && [d[@"ou"] isEqual:@"neuf"]) { NSURL *u = adresse(d[@"aller"]); if (u) [self ouvrir:u actif:YES]; return; } }
        if (!d[@"aller"]) return; }
    NSURL *u = adresse([corps isKindOfClass:NSDictionary.class] ? corps[@"aller"] : [corps isKindOfClass:NSString.class] ? corps : @""); if (u) [w loadRequest:[NSURLRequest requestWithURL:u]]; }
- (void)quitter { [NSApp terminate:nil]; } - (void)arreter { [self.actuel.web stopLoading]; } - (void)rechargerTout { [self.actuel.web reloadFromOrigin]; } - (void)reduire { [self.fenetre miniaturize:nil]; } - (void)zoomer { [self.fenetre zoom:nil]; }
- (void)partagerPage { [self partager:NSMakeRect(self.barre.superview.bounds.size.width - 141, self.barre.bounds.size.height - 58, 42, 42)]; }
- (void)viderHistorique { NSAlert *a = [NSAlert new]; a.messageText = mot(@"effacerHistorique"); a.informativeText = mot(@"vraiment"); [a addButtonWithTitle:mot(@"toutEffacer")]; [a addButtonWithTitle:mot(@"annuler")]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { if (r != NSAlertFirstButtonReturn) return; [historique.l removeAllObjects]; [historique ecrire]; [Carnet oublier:nil de:nil]; [NSFileManager.defaultManager removeItemAtPath:[self icones_] error:nil]; [self.dessins removeAllObjects]; [self.actuel.web evaluateJavaScript:@"dispatchEvent(new Event('focus'))" completionHandler:nil]; }]; }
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
// Une page qui en ouvre une autre (connexion Apple, Google…) attend une vraie fenêtre, reliée à elle pour recevoir la réponse : on la lui donne, dans un onglet.
- (WKWebView *)webView:(WKWebView *)w createWebViewWithConfiguration:(WKWebViewConfiguration *)c forNavigationAction:(WKNavigationAction *)a windowFeatures:(WKWindowFeatures *)f {
    NSURL *u = a.request.URL; if ([u.scheme.lowercaseString isEqual:@"kumo"]) return nil; Onglet *de = nil; for (Onglet *o in self.onglets) if (o.web == w) de = o; if (!de) return nil;
    Onglet *o = [Onglet new]; o.url = u.absoluteString.length ? u : [NSURL URLWithString:@"about:blank"]; o.ouvreur = de; WKWebView *v = [[WKWebView alloc] initWithFrame:self.page.bounds configuration:c]; [self installer:o web:v];
    NSUInteger i = [self.onglets indexOfObject:de] + 1, e = 0; while (e < self.onglets.count && self.onglets[e].epingle) e++; [self.onglets insertObject:o atIndex:MAX(i, e)]; [self montrer:o]; return v; // WebKit charge la page lui-même
}
// La page a fini et se ferme : on revient à celle qui l'avait ouverte.
- (void)webViewDidClose:(WKWebView *)w { Onglet *o = nil; for (Onglet *x in self.onglets) if (x.web == w) o = x; if (!o) return; Onglet *de = o.ouvreur; if (o == self.actuel && de && [self.onglets containsObject:de]) [self montrer:de]; [self fermer:o]; }
- (void)webView:(WKWebView *)w runJavaScriptAlertPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(void))d { NSAlert *a = [NSAlert new]; a.messageText = f.securityOrigin.host; a.informativeText = m; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(); }]; }
- (void)webView:(WKWebView *)w runJavaScriptConfirmPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(BOOL))d { NSAlert *a = [NSAlert new]; a.messageText = f.securityOrigin.host; a.informativeText = m; [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Annuler"]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(r == NSAlertFirstButtonReturn); }]; }
- (void)webView:(WKWebView *)w runJavaScriptTextInputPanelWithPrompt:(NSString *)m defaultText:(NSString *)t initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSString *))d { NSAlert *a = [NSAlert new]; a.messageText = f.securityOrigin.host; a.informativeText = m; NSTextField *c = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 280, 24)]; c.stringValue = t ?: @""; a.accessoryView = c; [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Annuler"]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(r == NSAlertFirstButtonReturn ? c.stringValue : nil); }]; }
- (void)webView:(WKWebView *)w runOpenPanelWithParameters:(WKOpenPanelParameters *)p initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSArray<NSURL *> *))d { NSOpenPanel *o = [NSOpenPanel openPanel]; o.allowsMultipleSelection = p.allowsMultipleSelection; o.canChooseDirectories = p.allowsDirectories; [o beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { d(r == NSModalResponseOK ? o.URLs : nil); }]; }
#pragma mark Téléchargements
- (void)webView:(WKWebView *)w navigationAction:(WKNavigationAction *)a didBecomeDownload:(WKDownload *)d { d.delegate = self; self.telecharge++; [self.barre activite]; }
- (void)webView:(WKWebView *)w navigationResponse:(WKNavigationResponse *)r didBecomeDownload:(WKDownload *)d { d.delegate = self; self.telecharge++; [self.barre activite]; }
- (void)download:(WKDownload *)d decideDestinationUsingResponse:(NSURLResponse *)r suggestedFilename:(NSString *)n completionHandler:(void (^)(NSURL *))f {
    NSURL *D = [NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask][0], *u = [D URLByAppendingPathComponent:n.lastPathComponent]; NSString *b = n.lastPathComponent.stringByDeletingPathExtension, *e = n.pathExtension;
    if (!doigt) { void (^h)(NSURL *) = f; f = ^(NSURL *u) { h(u); NSMutableDictionary *x = self.prises.firstObject; x[@"dl"] = d; [self telechargement:x id:[NSString stringWithFormat:@"%p", d] part:@0]; if (!self.suivi) self.suivi = [NSTimer scheduledTimerWithTimeInterval:.25 repeats:YES block:^(NSTimer *t) { BOOL n = NO; for (NSDictionary *x in self.prises) if (x[@"dl"]) { n = YES; [self telechargement:x id:[NSString stringWithFormat:@"%p", x[@"dl"]] part:@([(WKDownload *)x[@"dl"] progress].fractionCompleted)]; } if (!n) { [t invalidate]; self.suivi = nil; } }]; }; }
    void (^g)(NSURL *) = f; f = ^(NSURL *u) { [self.prises insertObject:@{ @"nom": u.lastPathComponent, @"fichier": u.path, @"etat": @"…", @"qui": [NSValue valueWithNonretainedObject:d] }.mutableCopy atIndex:0]; g(u); };
    for (int i = 2; [NSFileManager.defaultManager fileExistsAtPath:u.path]; i++) u = [D URLByAppendingPathComponent:e.length ? [NSString stringWithFormat:@"%@ (%d).%@", b, i, e] : [NSString stringWithFormat:@"%@ (%d)", b, i]]; f(u);
}
- (void)noter:(WKDownload *)d etat:(NSString *)e { for (NSMutableDictionary *x in self.prises) if ([x[@"qui"] isEqual:[NSValue valueWithNonretainedObject:d]]) { x[@"etat"] = e; [x removeObjectForKey:@"qui"]; if (x[@"dl"]) { NSString *i = x[@"id"] = [NSString stringWithFormat:@"%p", x[@"dl"]]; [x removeObjectForKey:@"dl"]; x[@"fini"] = @YES; if (e.length) x[@"erreur"] = @"rate"; [self telechargement:x id:i part:@1]; } break; } }
- (void)downloadDidFinish:(WKDownload *)d { [self noter:d etat:@""]; self.telecharge--; self.neuf = YES; [self.barre activite]; }
- (void)download:(WKDownload *)d didFailWithError:(NSError *)e resumeData:(NSData *)r { [self noter:d etat:@"✕"]; self.telecharge--; [self.barre activite]; }
#pragma mark Menus
- (void)partager:(NSRect)r { if (self.actuel.url) [[[NSSharingServicePicker alloc] initWithItems:@[ self.actuel.url ]] showRelativeToRect:r ofView:self.barre preferredEdge:NSRectEdgeMaxY]; }
- (void)menu:(NSPoint)p {
    if (BW) return [BW appeler:@"ouvrirMenu"];
    if (self.carte) return [self finMenu];
    Carte *c = [[Carte alloc] initWithFrame:NSZeroRect]; BOOL sans = [NSUserDefaults.standardUserDefaults boolForKey:@"avecPubs"], aime = self.actuel.hote && [favoris contient:self.actuel.url.absoluteString];
    NSMutableArray *l = @[ @[ @"zoom" ], @[ mot(@"lien"), @"M10.500 13.500a3.500 3.500 0 0 0 5 0l3-3a3.500 3.500 0 0 0-5-5l-.8.8M13.500 10.500a3.500 3.500 0 0 0-5 0l-3 3a3.500 3.500 0 0 0 5 5l.8-.8", @"copier" ] ].mutableCopy;
    if (self.dixten) [l addObject:@[ mot(@"dixten"), @"M5 6h14M12 6v12.500M7.500 11h9M6 18.500h12", @"basculerDixten", @(oui(@"dixten")) ]];
    if (self.actuel.hote) [l addObject:@[ mot(aime ? @"plusAimer" : @"aimer"), @"M12 19c-5.500-3.800-7.500-6.500-7.500-9.300a3.900 3.900 0 0 1 7.500-1.600a3.900 3.900 0 0 1 7.500 1.600c0 2.800-2 5.500-7.500 9.300z", @"aimer" ]];
    [l addObjectsFromArray:@[ @[ mot(@"favoris"), @"M8.500 5h7A1.500 1.500 0 0 1 17 6.500V19l-5-3.500L7 19V6.500A1.500 1.500 0 0 1 8.500 5z", @"voirFavoris" ], @[ mot(@"historique"), @"M12 4.500a7.500 7.500 0 1 0 0 15 7.500 7.500 0 0 0 0-15M12 8.500V12l2.500 1.500", @"voirHistorique" ], @[ mot(@"telechargements"), @"M12 5v10M8 11.500l4 4 4-4M6 19.500h12", @"attraper" ], @[ mot(@"reglages"), @"M6 8.500h7M17 8.500h1M6 15.500h1M11 15.500h7M15 6.500v4M9 13.500v4", @"voirReglages" ] ]];
    [self carte:c lignes:l droite:18];
}
- (void)carte:(Carte *)c lignes:(NSArray *)l droite:(CGFloat)droite {
    NSView *v = self.fenetre.contentView; c.lignes = l;
    NSSize t = NSMakeSize(292, c.hauteur); c.frame = NSMakeRect(v.bounds.size.width - t.width - droite, v.bounds.size.height - HB - 2 * M - t.height - 4, t.width, t.height); c.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin;
    self.voile = [[Voile alloc] initWithFrame:v.bounds]; self.voile.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [v addSubview:self.voile]; [v addSubview:c]; self.carte = c; [c habiller];
    depuis(c.layer, @"opacity", @0, .12, 0); if (calme()) return; CATransform3D d = CATransform3DMakeTranslation(t.width * .12, t.height * .12, 0); d = CATransform3DScale(d, .88, .88, 1); depuis(c.layer, @"transform", [NSValue valueWithCATransform3D:d], .38, 0);
    for (CALayer *x in c.layer.sublayers) if (x.contents) { double w = .012 * (x.frame.origin.y / 50) + .02; depuis(x, @"opacity", @0, .2, w); depuis(x, @"transform.translation.y", @(-8), .36, w); }
}
- (void)finMenu { NSView *c = self.carte; [self.voile removeFromSuperview]; self.carte = nil; self.voile = nil; [NSAnimationContext runAnimationGroup:^(NSAnimationContext *x) { x.duration = .13; c.animator.alphaValue = 0; } completionHandler:^{ [c removeFromSuperview]; }]; }
- (void)dossier { [NSWorkspace.sharedWorkspace openURL:[NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask][0]]; }
- (void)aimer { Onglet *o = self.actuel; if (!o.hote) return; NSString *u = o.url.absoluteString; if ([favoris contient:u]) { [favoris enlever:u]; [Carnet oublier:u de:@"favoris"]; } else [favoris noter:u titre:o.titre]; }
- (void)voir:(NSString *)v { if (BW) return [self page:[@"kumo://pages/biblio.html#" stringByAppendingString:v]]; NSURL *u = [NSURL URLWithString:[@"kumo://pages/biblio.html#" stringByAppendingString:v]]; if ([self.actuel.url.scheme isEqual:@"kumo"]) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; else [self ouvrir:u actif:YES]; }
- (void)voirReglages { if (BW) return [self page:@"kumo://pages/reglages.html"]; NSURL *u = [NSURL URLWithString:@"kumo://pages/reglages.html"]; if ([self.actuel.url.scheme isEqual:@"kumo"]) [self.actuel.web loadRequest:[NSURLRequest requestWithURL:u]]; else [self ouvrir:u actif:YES]; }
- (BOOL)autre { if (essai() && NSProcessInfo.processInfo.environment[@"KUMO_AUTRE"]) return YES; return [NSFileManager.defaultManager isExecutableFileAtPath:[NSBundle.mainBundle.executablePath.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"firefox"]] || [NSBundle.mainBundle.bundlePath containsString:@"Kumo-essai"]; }
#pragma mark Changer de moteur
- (void)laisser:(void (^)(void))suite { // tout poser dans le dossier commun
    NSMutableArray *a = [NSMutableArray new]; for (Kumo *k in fenetres) if (!k.prive) for (Onglet *o in k.onglets) if (o.url && ![o.url.scheme hasPrefix:@"webkit-ext"]) [a addObject:@[ o.url.absoluteString, o.titre ?: @"" ]];
    historique.sale = favoris.sale = YES; [historique poser]; [favoris poser];
    NSUInteger i = self.actuel ? [self.onglets indexOfObject:self.actuel] : 0; if (self.emporter) { [a addObject:@[ self.emporter, @"kumo." ]]; i = a.count - 1; }
    [Carnet poser:@{ @"de": @"safari", @"actuel": @(i), @"theme": theme(), @"reglages": [self choix], @"onglets": a } dans:@"onglets.json"];
    [self.conf.websiteDataStore.httpCookieStore getAllCookies:^(NSArray<NSHTTPCookie *> *l) {
        NSMutableArray *c = [NSMutableArray new]; for (NSHTTPCookie *k in l) [c addObject:@{ @"hote": k.domain, @"chemin": k.path ?: @"/", @"nom": k.name, @"valeur": k.value, @"sur": @(k.secure), @"http": @(k.HTTPOnly), @"fin": k.expiresDate ? @(floor(k.expiresDate.timeIntervalSince1970 * 1000)) : (id)NSNull.null, @"meme": k.sameSitePolicy.lowercaseString ?: @"" }];
        [Carnet poser:c dans:@"connexions.json"]; [Carnet poser:@"firefox" dans:@"moteur"]; suite(); }];
}
- (void)reprendre:(void (^)(void))suite { // ce que Firefox a laissé
    NSDictionary *o = [Carnet prendre:@"onglets.json"]; if (![o isKindOfClass:NSDictionary.class] || ![o[@"de"] isEqual:@"firefox"]) return suite();
    NSArray *c = [Carnet prendre:@"connexions.json"]; for (NSString *n in @[ @"onglets.json", @"connexions.json", @"oublies.json" ]) [Carnet jeter:n];
    NSMutableArray *l = [NSMutableArray new]; for (NSArray *x in o[@"onglets"]) if ([x isKindOfClass:NSArray.class] && x.count > 1 && [x[0] isKindOfClass:NSString.class] && ([x[0] hasPrefix:@"http"] || [x[0] hasPrefix:@"kumo:"])) [l addObject:@[ x[0], [x[1] isKindOfClass:NSString.class] ? x[1] : @"" ]];
    if (l.count) { [NSUserDefaults.standardUserDefaults setObject:l forKey:@"session"]; [NSUserDefaults.standardUserDefaults setInteger:MAX(0, [o[@"actuel"] integerValue]) forKey:@"actuel"]; }
    if ([o[@"reglages"] isKindOfClass:NSDictionary.class]) for (NSString *k in o[@"reglages"]) [self poser:k valeur:o[@"reglages"][k]]; [self mode]; [self icones];
    if ([o[@"theme"] isKindOfClass:NSString.class] && THEMES[o[@"theme"]]) { [NSUserDefaults.standardUserDefaults setObject:o[@"theme"] forKey:@"theme"]; [self.barre habiller]; }
    NSMutableArray<NSHTTPCookie *> *k = [NSMutableArray new]; NSDateFormatter *d = [NSDateFormatter new]; d.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; d.timeZone = [NSTimeZone timeZoneWithAbbreviation:@"GMT"]; d.dateFormat = @"EEE, dd MMM yyyy HH:mm:ss 'GMT'";
    for (NSDictionary *x in [c isKindOfClass:NSArray.class] ? c : @[]) { // par l'en-tête : la seule façon publique de garder « HttpOnly »
        NSString *h = x[@"hote"], *nu = [h hasPrefix:@"."] ? [h substringFromIndex:1] : h; NSMutableString *e = [NSMutableString stringWithFormat:@"%@=%@; Path=%@", x[@"nom"], x[@"valeur"], x[@"chemin"]];
        if ([h hasPrefix:@"."]) [e appendFormat:@"; Domain=%@", h]; if ([x[@"fin"] isKindOfClass:NSNumber.class]) [e appendFormat:@"; Expires=%@", [d stringFromDate:[NSDate dateWithTimeIntervalSince1970:[x[@"fin"] doubleValue] / 1000]]]; if ([x[@"sur"] boolValue]) [e appendString:@"; Secure"]; if ([x[@"http"] boolValue]) [e appendString:@"; HttpOnly"]; if ([x[@"meme"] length]) [e appendFormat:@"; SameSite=%@", [x[@"meme"] capitalizedString]];
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"%@://%@/", [x[@"sur"] boolValue] ? @"https" : @"http", nu]]; if (u) [k addObjectsFromArray:[NSHTTPCookie cookiesWithResponseHeaderFields:@{ @"Set-Cookie": e } forURL:u]];
    }
    NSLog(@"kumo : repris %lu onglets, %lu connexions sur %lu", l.count, k.count, [c count]);
    if (!k.count) return suite(); dispatch_group_t g = dispatch_group_create(); for (NSHTTPCookie *x in k) { dispatch_group_enter(g); [self.conf.websiteDataStore.httpCookieStore setCookie:x completionHandler:^{ dispatch_group_leave(g); }]; } dispatch_group_notify(g, dispatch_get_main_queue(), suite);
}
- (void)changerMoteur {
    NSAlert *a = [NSAlert new]; a.messageText = mot(@"versFirefox"); a.informativeText = mot(@"moteurDemande"); [a addButtonWithTitle:mot(@"redemarrer")]; [a addButtonWithTitle:mot(@"annuler")];
    [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { if (r != NSAlertFirstButtonReturn) return; [self basculer]; }];
}
- (void)basculer { [self laisser:^{ NSTask *t = [NSTask new]; t.launchPath = @"/bin/sh"; t.arguments = @[ @"-c", @"(while kill -0 \"$1\" 2>/dev/null; do sleep .2; done; sleep .3; /usr/bin/open \"$2\") >/dev/null 2>&1 &", @"sh", [NSString stringWithFormat:@"%d", getpid()], NSBundle.mainBundle.bundlePath ]; [t launch]; [NSApp terminate:nil]; }]; }
- (void)voirFavoris { [self voir:@"favoris"]; } - (void)voirHistorique { [self voir:@"historique"]; }
// Un seul zoom, le même pour tous les sites ; les pages de Kumo suivent déjà la taille de la fenêtre.
- (void)loupe:(WKWebView *)w url:(NSURL *)u { CGFloat z = [u.scheme isEqual:@"kumo"] || !u ? 1 : loupe(); if (fabs(w.pageZoom - z) > .001) w.pageZoom = z; }
- (void)zoomerTout:(double)z { z = MAX(.3, MIN(5, round(z * 100) / 100)); [NSUserDefaults.standardUserDefaults setObject:@(z) forKey:@"zoom"]; for (Kumo *k in fenetres) { for (Onglet *o in k.onglets) if (o.web) [k loupe:o.web url:o.url]; [k.barre ranger:NO]; } }
- (void)normal { [self zoomerTout:1]; }
- (void)copier { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString:self.actuel.url.absoluteString ?: @"" forType:NSPasteboardTypeString]; }
- (void)grand { double P[] = { .5, .67, .8, .9, 1, 1.1, 1.2, 1.33, 1.5, 1.7, 2, 2.4, 3, 4, 5 }; for (int i = 0; i < 15; i++) if (P[i] > loupe() + .001) return [self zoomerTout:P[i]]; } - (void)petit { double P[] = { 5, 4, 3, 2.4, 2, 1.7, 1.5, 1.33, 1.2, 1.1, 1, .9, .8, .67, .5, .3 }; for (int i = 0; i < 16; i++) if (P[i] < loupe() - .001) return [self zoomerTout:P[i]]; }
- (void)theme:(NSString *)t { BOOL neuf = ![t isEqual:theme()]; [NSUserDefaults.standardUserDefaults setObject:t forKey:@"theme"]; if (neuf) for (Kumo *k in fenetres) if (k != self) [k theme:t]; [self icones]; [self scripts]; CATransition *f = [CATransition animation]; f.duration = .35; [self.barre.layer addAnimation:f forKey:@"ciel"]; [self.barre habiller]; if (!doigt) return [self repandre]; for (Onglet *o in self.onglets) if ([o.url.scheme isEqual:@"kumo"]) [o.web reload]; }
- (void)repandre { NSString *j = [NSString stringWithFormat:@"globalThis.pontReglages?.(%@)", json([self etat])]; for (Onglet *o in self.onglets) if ([o.url.scheme isEqual:@"kumo"]) [o.web evaluateJavaScript:j completionHandler:nil]; }
- (void)pubs { BOOL sans = ![NSUserDefaults.standardUserDefaults boolForKey:@"avecPubs"]; [NSUserDefaults.standardUserDefaults setBool:sans forKey:@"avecPubs"]; for (WKContentRuleList *l in self.regles) sans ? [self.conf.userContentController removeContentRuleList:l] : [self.conf.userContentController addContentRuleList:l]; [self.actuel.web reload]; }
- (void)nouveau { [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; } - (void)fermerActuel { [self fermer:self.actuel]; } - (void)recharger { [self.actuel.web reload]; } - (void)reculer { [self.actuel.web goBack]; } - (void)avancer { [self.actuel.web goForward]; }
- (void)menus {
    NSMenu *b = [NSMenu new]; NSArray *D = @[ @[ @"Kumo", @[ @"Petits réglages", @"voirReglages", @"," ], @[ @"Masquer", @"hide:", @"h" ], @[ @"Quitter Kumo", @"terminate:", @"q" ] ], @[ @"Fichier", @[ @"Nouvel onglet", @"nouveau", @"t" ], @[ @"Ouvrir une adresse", @"chercher", @"l" ], @[ @"Fermer l’onglet", @"fermerActuel", @"w" ], @[ @"Rouvrir l’onglet fermé", @"rouvrir", @"T" ] ],
        @[ @"Édition", @[ @"Annuler", @"undo:", @"z" ], @[ @"Rétablir", @"redo:", @"Z" ], @[ @"Couper", @"cut:", @"x" ], @[ @"Copier", @"copy:", @"c" ], @[ @"Coller", @"paste:", @"v" ], @[ @"Tout sélectionner", @"selectAll:", @"a" ], @[ @"Chercher dans la page", @"trouver", @"f" ] ],
        @[ @"Page", @[ @"Recharger", @"recharger", @"r" ], @[ @"Revenir", @"reculer", @"[" ], @[ @"Avancer", @"avancer", @"]" ], @[ @"Plus grand", @"grand", @"+" ], @[ @"Plus petit", @"petit", @"-" ], @[ @"Taille normale", @"normal", @"0" ], @[ @"Onglet suivant", @"suivant", @"}" ], @[ @"Onglet précédent", @"precedent", @"{" ], @[ @"Plein écran", @"pleinEcran", @"F" ] ], @[ @"Souvenirs", @[ @"Traces de pattes", @"voirHistorique", @"y" ], @[ @"Coups de cœur", @"voirFavoris", @"b" ], @[ @"Coup de cœur pour cette page", @"aimer", @"d" ] ] ];
    for (NSArray *m in D) { NSMenuItem *i = [b addItemWithTitle:m[0] action:nil keyEquivalent:@""]; NSMenu *s = [[NSMenu alloc] initWithTitle:m[0]]; i.submenu = s; for (NSArray *x in [m subarrayWithRange:NSMakeRange(1, m.count - 1)]) { NSMenuItem *y = [s addItemWithTitle:x[0] action:NSSelectorFromString(x[1]) keyEquivalent:x[2]]; if (![x[1] hasSuffix:@":"]) if (doigt) y.target = self; if (!doigt && [x[1] isEqual:@"pleinEcran"]) { y.keyEquivalent = @"f"; y.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl; } } } if (!doigt) [self menusMac:b]; NSApp.mainMenu = b;
}
- (void)sauter:(NSInteger)d { NSInteger n = self.onglets.count, i = [self.onglets indexOfObject:self.actuel]; [self montrer:self.onglets[((i + d) % n + n) % n]]; }
- (void)suivant { [self sauter:1]; } - (void)precedent { [self sauter:-1]; } - (void)pleinEcran { [self.fenetre toggleFullScreen:nil]; }
- (void)rouvrir { NSURL *u = self.fermes.lastObject; if (!u) return; [self.fermes removeLastObject]; [self ouvrir:u actif:YES]; }
#pragma mark Plusieurs fenêtres (Mac)
static Kumo *chezQui(Onglet *o) { for (Kumo *k in fenetres) if ([k.onglets containsObject:o]) return k; return K; }
static BOOL secrete(Onglet *o) { return chezQui(o).prive; }
- (void)fenetre:(BOOL)prive puis:(void (^)(Kumo *))suite { if (!reserve) reserve = [NSMutableArray new]; Kumo *k = [Kumo new]; k.prive = prive; [k batir]; [k extensions:^{ [k regler:^{ suite(k); if (@available(macOS 15.4, *)) if (ctl) [ctl didOpenWindow:(id)k]; for (Kumo *x in fenetres) [x.barre ranger:NO]; }]; }]; }
- (void)nouvelleFenetre { [self fenetre:NO puis:^(Kumo *k) { [k ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; }]; }
- (void)fenetrePrivee { [self fenetre:YES puis:^(Kumo *k) { [k ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; }]; }
- (void)fermerFenetre { [self.fenetre performClose:nil]; }
// Un onglet change de fenêtre sans se recharger. Lâché sur une autre barre, il y va ; dans le vide, il a la sienne. Le privé reste avec le privé.
- (void)detacher:(Onglet *)o x:(double)x y:(double)y {
    NSPoint p = NSMakePoint(x, NSScreen.screens[0].frame.size.height - y); Kumo *vers = nil; for (Kumo *k in fenetres) { NSRect f = k.fenetre.frame; if (k != self && k.prive == self.prive && NSPointInRect(p, NSMakeRect(f.origin.x, NSMaxY(f) - 80, f.size.width, 80))) vers = k; }
    if (!vers && self.onglets.count < 2) return [self.barre ranger:NO]; NSUInteger i = [self.onglets indexOfObject:o]; if (i == NSNotFound || o.conf) return;
    void (^aller)(Kumo *) = ^(Kumo *k) { [self.onglets removeObject:o]; [self ecouter:o.web pour:o oui:NO]; [o.web removeFromSuperview]; if (self.actuel == o) { self.actuel = nil; if (self.onglets.count) [self montrer:self.onglets[MIN(i, self.onglets.count - 1)]]; } [self.barre ranger:YES]; [k accueillir:o a:k.onglets.count]; if (!self.onglets.count) [self.fenetre close]; };
    if (vers) { aller(vers); return [vers.fenetre makeKeyAndOrderFront:nil]; } [self fenetre:self.prive puis:^(Kumo *k) { [k.fenetre setFrameTopLeftPoint:NSMakePoint(x - 200, NSScreen.screens[0].frame.size.height - y + 30)]; aller(k); }];
}
- (void)accueillir:(Onglet *)o a:(NSUInteger)i { o.epingle = NO; [self.onglets insertObject:o atIndex:MIN(i, self.onglets.count)]; if (o.web) { o.web.navigationDelegate = self; o.web.UIDelegate = self; [self ecouter:o.web pour:o oui:YES]; } [self montrer:o]; }
- (void)ecouter:(WKWebView *)w pour:(Onglet *)o oui:(BOOL)b { if (!w) return; for (NSString *k in @[ @"title", @"URL", @"loading", @"canGoBack", @"canGoForward" ]) b ? [w addObserver:self forKeyPath:k options:0 context:(__bridge void *)o] : [w removeObserver:self forKeyPath:k context:(__bridge void *)o]; if (o.ecoute) b ? [w addObserver:self forKeyPath:@"_isPlayingAudio" options:0 context:(__bridge void *)o] : [w removeObserver:self forKeyPath:@"_isPlayingAudio" context:(__bridge void *)o]; }
- (void)epingler:(Onglet *)o { o.epingle = !o.epingle; [self.onglets removeObject:o]; NSUInteger e = 0; while (e < self.onglets.count && self.onglets[e].epingle) e++; [self.onglets insertObject:o atIndex:e]; [self.barre ranger:YES]; [self garder]; }
#pragma mark Réglages, les mêmes des deux côtés
- (NSString *)ascenseur:(NSString *)k { // comme côté Firefox, selon macOS : toujours là avec une souris (15 points, curseur de 8), posée sur la page au pavé tactile (page.js la dessine)
    if (NSScroller.preferredScrollerStyle == NSScrollerStyleOverlay) return @":root{scrollbar-width:none}";
    return [NSString stringWithFormat:@"::-webkit-scrollbar{width:15px;height:15px;background:rgb(%@ / .1)}::-webkit-scrollbar-corner{background:rgb(%@ / .1)}::-webkit-scrollbar-thumb{background:rgb(%@ / .8) padding-box;border:solid transparent;border-width:2px 3px 2px 4px;border-radius:8px;min-height:30px;min-width:30px}::-webkit-scrollbar-thumb:horizontal{border-width:4px 2px 3px}::-webkit-scrollbar-thumb:hover{background-color:rgb(%@)}", k, k, k, k];
}
- (BOOL)feuille:(NSString *)css { // une vraie feuille « utilisateur » : les styles d'un site passent devant. Réglage interne, sans garantie.
    @try { Class C = NSClassFromString(@"_WKUserStyleSheet"); SEL i = NSSelectorFromString(@"initWithSource:forMainFrameOnly:"), v = NSSelectorFromString(@"_removeAllUserStyleSheets"), p = NSSelectorFromString(@"_addUserStyleSheet:"); WKUserContentController *u = self.conf.userContentController; if (![C instancesRespondToSelector:i] || ![u respondsToSelector:p] || ![u respondsToSelector:v]) return NO;
        id f = [C alloc]; f = ((id (*)(id, SEL, id, BOOL))[f methodForSelector:i])(f, i, css, NO); ((void (*)(id, SEL))[u methodForSelector:v])(u, v); ((void (*)(id, SEL, id))[u methodForSelector:p])(u, p, f);
        if (oui(@"transparence")) { id g = [C alloc]; g = ((id (*)(id, SEL, id, BOOL))[g methodForSelector:i])(g, i, @"@media screen{:root{padding-top:74px!important;scroll-padding-top:74px!important}}", YES); ((void (*)(id, SEL, id))[u methodForSelector:p])(u, p, g); } return YES;
    } @catch (NSException *e) { NSLog(@"kumo : feuille %@", e.reason); return NO; }
}
- (void)scripts { // refaits quand le thème change : la barre de défilement a sa couleur
    WKWebViewConfiguration *c = self.conf; [c.userContentController removeAllUserScripts];
    if (doigt || [self.bloqueur isEqual:@"integre"]) [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[[NSString alloc] initWithData:ressource(@"youtube.js") encoding:NSUTF8StringEncoding] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO]];
    if (NSProcessInfo.processInfo.physicalMemory < 3e9) [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[[NSString alloc] initWithData:ressource(@"leger.js") encoding:NSUTF8StringEncoding] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO inContentWorld:WKContentWorld.defaultClientWorld]];
    [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[[NSString alloc] initWithData:ressource(@"cle.js") encoding:NSUTF8StringEncoding] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO]];
    if (!doigt) { NSString *k = @{ @"ambre": @"226 150 88", @"sauge": @"104 170 134", @"violette": @"150 118 232", @"nuit": @"100 124 228" }[theme()], *css = [self ascenseur:k], *j = [NSString stringWithFormat:@"(()=>{const s=new CSSStyleSheet();s.replaceSync(%@);document.adoptedStyleSheets=[s,...document.adoptedStyleSheets]})()", json(css)]; if ([self feuille:css]) j = @"";
        if (NSClassFromString(@"Traducteur")) [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[[NSString alloc] initWithData:ressource(@"traduire.js") encoding:NSUTF8StringEncoding] injectionTime:WKUserScriptInjectionTimeAtDocumentEnd forMainFrameOnly:YES inContentWorld:WKContentWorld.defaultClientWorld]];
        [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[NSString stringWithFormat:@"globalThis.kumoAscenseur=%@;%@", NSScroller.preferredScrollerStyle == NSScrollerStyleOverlay ? json(k) : @"null", [[NSString alloc] initWithData:ressource(@"page.js") encoding:NSUTF8StringEncoding]] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO inContentWorld:WKContentWorld.defaultClientWorld]];
        [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:j injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES inContentWorld:WKContentWorld.defaultClientWorld]]; }
}
- (void)mode { NSString *m = [NSUserDefaults.standardUserDefaults stringForKey:@"mode"]; NSApp.appearance = [m isEqual:@"clair"] ? [NSAppearance appearanceNamed:NSAppearanceNameAqua] : [m isEqual:@"sombre"] ? [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua] : nil; }
- (void)icones { NSImage *i = portrait(); if (i) NSApp.applicationIconImage = i; }
- (BOOL)poser:(NSString *)k valeur:(id)v { // rien d'autre que ces réglages-là, et seulement avec des valeurs connues
    NSDictionary *T = @{ @"theme": THEMES.allKeys, @"mode": @[ @"auto", @"clair", @"sombre" ], @"chat": @[ @"auto", @"A1", @"A3", @"A4", @"B2", @"B3", @"B4" ], @"langue": @[ @"fr", @"ja", @"en" ] };
    if ([k isEqual:@"zoom"]) { if (![v isKindOfClass:NSNumber.class] || [v doubleValue] < .3 || [v doubleValue] > 5) return NO; [NSUserDefaults.standardUserDefaults setObject:v forKey:k]; return YES; }
    if (T[k] ? ![T[k] containsObject:v] : !([@[ @"minuscules", @"rangement", @"plusSuit", @"plume", @"transparence" ] containsObject:k] && [v isKindOfClass:NSNumber.class])) return NO; [NSUserDefaults.standardUserDefaults setObject:v forKey:k]; return YES;
}
- (NSDictionary *)choix { NSMutableDictionary *c = [NSMutableDictionary new]; NSDictionary *d = [NSUserDefaults.standardUserDefaults persistentDomainForName:NSBundle.mainBundle.bundleIdentifier]; for (NSString *k in @[ @"mode", @"chat", @"langue", @"minuscules", @"rangement", @"plusSuit", @"plume", @"transparence", @"zoom" ]) if (d[k]) c[k] = d[k]; return c; }
- (void)reglage:(NSString *)k valeur:(id)v {
    if ([k isEqual:@"theme"]) { if (THEMES[v]) [self theme:v]; return; } if (![self poser:k valeur:v]) return; for (Kumo *x in fenetres) [x applique:k]; }
- (void)applique:(NSString *)k { [self mode]; [self icones]; [self menus]; [self.barre habiller]; [self.barre grouper]; [self.barre ranger:YES]; if (!doigt) { if ([k isEqual:@"transparence"]) { [self scripts]; [self arrondir:!(self.fenetre.styleMask & NSWindowStyleMaskFullScreen)]; for (Onglet *o in self.onglets) if (o.hote && o.web) [o.web reload]; } return [self repandre]; }
    if ([@[ @"chat", @"langue", @"minuscules" ] containsObject:k]) for (Onglet *o in self.onglets) if ([o.url.scheme isEqual:@"kumo"]) [o.web reload];
}
// La toute première fois : reprend les réglages faits dans Kumo côté Firefox (ces lignes-là, et rien d'autre du profil).
- (void)premierChoix {
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; if ([u boolForKey:@"reglagesRepris"]) return; for (NSString *a in NSProcessInfo.processInfo.arguments) if ([a hasPrefix:@"--"]) return; [u setBool:YES forKey:@"reglagesRepris"];
    NSString *p = [NSString stringWithContentsOfFile:[[Carnet dossier].stringByDeletingLastPathComponent stringByAppendingPathComponent:@"prefs.js"] encoding:NSUTF8StringEncoding error:nil]; if (!p) return; NSDictionary *d = [u persistentDomainForName:NSBundle.mainBundle.bundleIdentifier];
    NSRegularExpression *e = [NSRegularExpression regularExpressionWithPattern:@"^user_pref\\(\"(?:kumo\\.(mode|chat|minuscules|rangement|plusSuit|plume|transparence)|(intl\\.locale\\.requested))\", (?:\"([A-Za-z0-9,-]*)\"|(true|false))\\);$" options:NSRegularExpressionAnchorsMatchLines error:nil];
    for (NSTextCheckingResult *x in [e matchesInString:p options:0 range:NSMakeRange(0, p.length)]) { NSString *(^g)(int) = ^NSString *(int i) { NSRange r = [x rangeAtIndex:i]; return r.location == NSNotFound ? nil : [p substringWithRange:r]; }; NSString *k = g(1) ?: @"langue"; id v = g(4) ? @([g(4) isEqual:@"true"]) : g(1) ? g(3) : g(3).length > 1 ? [g(3) substringToIndex:2] : @"fr"; if (!d[k]) [self poser:k valeur:v]; }
    [self mode]; [self icones];
}
- (NSDictionary *)etat { NSUserDefaults *u = NSUserDefaults.standardUserDefaults; NSString *(^t)(NSString *) = ^(NSString *k) { return [u stringForKey:k] ?: @"auto"; };
    return @{ @"theme": theme(), @"mode": t(@"mode"), @"chat": t(@"chat"), @"chatIci": chat(), @"langue": langue(), @"minuscules": oui(@"minuscules") ? @YES : @NO, @"rangement": oui(@"rangement") ? @YES : @NO, @"plusSuit": oui(@"plusSuit") ? @YES : @NO, @"plume": oui(@"plume") ? @YES : @NO, @"transparence": oui(@"transparence") ? @YES : @NO, @"pubs": oui(@"avecPubs") ? @NO : @YES, @"dixten": oui(@"dixten") ? @YES : @NO, @"aDixten": [self aExtension:@"10ten"] ? @YES : @NO, @"autre": [self autre] ? @YES : @NO, @"doigt": doigt ? @YES : @NO, @"defaut": [self parDefaut] ? @YES : @NO, @"outils": [self outils] ? @YES : @NO, @"bloqueur": self.bloqueur, @"traduit": !doigt && [NSClassFromString(@"Traducteur") possible] ? @YES : @NO, @"prive": self.prive ? @YES : @NO, @"aUblock": [self aExtension:@"ubol"] ? @YES : @NO, @"mots": mots() ?: @{} }; }
- (void)motsApple { NSURL *u = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:@"com.apple.Passwords"]; if (u) [NSWorkspace.sharedWorkspace openApplicationAtURL:u configuration:NSWorkspaceOpenConfiguration.configuration completionHandler:nil]; else [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.Passwords"]]; }
#pragma mark Onglets en paquet
- (void)pile:(Onglet *)chef {
    NSMenu *m = [NSMenu new]; for (Onglet *o in [[self.onglets filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(Onglet *o, id x) { return [o.hote isEqual:chef.hote]; }]] sortedArrayUsingComparator:^(Onglet *a, Onglet *b) { return [a.nomAffiche localizedStandardCompare:b.nomAffiche]; }]) { NSString *t = o.nomAffiche; NSMenuItem *i = [m addItemWithTitle:t.length > 60 ? [[t substringToIndex:59] stringByAppendingString:@"…"] : t action:@selector(choisirPile:) keyEquivalent:@""]; i.target = self; i.representedObject = o; i.state = o == self.actuel; NSImage *g = [o.icone copy]; g.size = NSMakeSize(16, 16); i.image = g; }
    NSRect b = [self.barre convertRect:NSRectFromCGRect(chef.boite.frame) toView:nil]; [m popUpMenuPositioningItem:nil atLocation:NSMakePoint(self.barre.layer.sublayers[2].frame.origin.x + chef.boite.frame.origin.x, M + HB + 4) inView:self.barre]; (void)b;
}
- (void)choisirPile:(NSMenuItem *)i { [self montrer:i.representedObject]; }
#pragma mark Téléchargements
- (void)attraper {
    if (BW) return [BW appeler:@"ouvrirAttraper"];
    if (self.carte) return [self finMenu]; self.neuf = NO; [self.barre activite]; NSMutableArray *l = [NSMutableArray new]; NSString *fleche = @"M12 5v10M8 11.500l4 4 4-4M6 19.500h12";
    if (self.actuel.hote && [self outils]) { [l addObject:@[ mot(@"mp4"), @"M5 7.500h9.500v9H5zM14.500 11l4.500-2.500v7L14.500 13", ^{ [self prendreVideo:@"mp4"]; } ]]; [l addObject:@[ mot(@"mp3"), @"M9 17.500V6.500l9-1.500v11M9 17.500a2 2 0 1 1-4 0 2 2 0 0 1 4 0M18 16a2 2 0 1 1-4 0 2 2 0 0 1 4 0", ^{ [self prendreVideo:@"mp3"]; } ]]; }
    for (NSDictionary *x in [self.prises subarrayWithRange:NSMakeRange(0, MIN(5, self.prises.count))]) [l addObject:@[ [x[@"etat"] length] ? [NSString stringWithFormat:@"%@  %@", x[@"etat"], x[@"nom"]] : x[@"nom"], @"M7.500 4.500h6l3.500 3.500v11.500h-9.500z", ^{ if (x[@"tache"]) [(NSTask *)x[@"tache"] terminate]; else if (x[@"fichier"]) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ [NSURL fileURLWithPath:x[@"fichier"]] ]]; } ]];
    if (!self.prises.count) [l addObject:@[ mot(@"vide"), @"M8 14.500a5 5 0 0 0 8 0M9 9.500h.01M15 9.500h.01", ^{} ]];
    [l addObject:@[ mot(@"tout"), fleche, @"dossier" ]]; [self carte:[[Carte alloc] initWithFrame:NSZeroRect] lignes:l droite:18];
}
- (NSString *)outils { NSString *o = [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"outils"]; return !doigt && [NSFileManager.defaultManager isExecutableFileAtPath:[o stringByAppendingPathComponent:@"yt-dlp/yt-dlp_macos"]] ? o : nil; }
// yt-dlp, kumo-js et ffmpeg, dans un environnement vide et un dossier à eux ; seul le fichier fini rejoint les téléchargements.
- (void)prendreVideo:(NSString *)format { [self prendreVideo:format numero:nil]; }
- (void)prendreVideo:(NSString *)format numero:(NSNumber *)numero {
    NSString *O = [self outils]; NSURL *a = self.actuel.url; if (!O || ![@[ @"http", @"https" ] containsObject:a.scheme ?: @""]) return; NSURLComponents *q = [NSURLComponents componentsWithURL:a resolvingAgainstBaseURL:NO]; q.user = q.password = nil;
    NSString *T = [NSTemporaryDirectory() stringByAppendingPathComponent:[@"kumo-" stringByAppendingString:NSUUID.UUID.UUIDString]]; NSFileManager *F = NSFileManager.defaultManager; [F createDirectoryAtPath:T withIntermediateDirectories:YES attributes:@{ NSFilePosixPermissions: @0700 } error:nil];
    NSArray *f = [format isEqual:@"mp4"] ? @[ @"-f", @"bv*[vcodec^=avc1]+ba[acodec^=mp4a]/b[vcodec^=?avc1][acodec^=?mp4a]/bv*+ba/b", @"-S", @"res,vcodec:h264,acodec:aac", @"--merge-output-format", @"mp4", @"--remux-video", @"mp4" ] : @[ @"-f", @"ba/b", @"-x", @"--audio-format", @"mp3", @"--audio-quality", @"0", @"--embed-metadata", @"--embed-thumbnail", @"--convert-thumbnails", @"jpg" ];
    NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath:[O stringByAppendingPathComponent:@"yt-dlp/yt-dlp_macos"]]; t.currentDirectoryURL = [NSURL fileURLWithPath:T]; t.environment = @{ @"PATH": @"/usr/bin:/bin", @"HOME": T, @"TMPDIR": T, @"LANG": @"en_US.UTF-8" };
    t.arguments = [[@[ @"--no-config", @"--no-plugin-dirs", @"--no-warnings", @"--no-playlist", @"--playlist-items", @"1", @"--no-cache-dir", @"--socket-timeout", @"15", @"--no-js-runtimes", @"--js-runtimes", [@"quickjs:" stringByAppendingString:[O stringByAppendingPathComponent:@"kumo-js"]], @"--ffmpeg-location", [O stringByAppendingPathComponent:@"ffmpeg"] ] arrayByAddingObjectsFromArray:f] arrayByAddingObjectsFromArray:@[ @"--no-simulate", @"--progress", @"--newline", @"--progress-delta", @"0.5", @"--no-mtime", @"-N", @"4", @"-o", @"%(title).180B.%(ext)s", @"--progress-template", @"download:KUMO PART %(info.format_id)s %(progress.downloaded_bytes)s %(progress.total_bytes,progress.total_bytes_estimate)s", @"--print", @"before_dl:KUMO INFOS %(.{title,is_live,requested_formats})j", @"--print", @"post_process:KUMO CONVERTIT 0", @"--print", @"after_move:KUMO FICHIER %(filepath)s", @"--", q.URL.absoluteString ]];
    NSMutableDictionary *x = @{ @"nom": self.actuel.titre ?: a.host, @"etat": @"…", @"tache": t }.mutableCopy; if (numero) x[@"numero"] = numero; [self.prises insertObject:x atIndex:0]; self.telecharge++; [self.barre activite];
    NSPipe *s = t.standardOutput = [NSPipe pipe]; NSPipe *plainte = t.standardError = [NSPipe pipe]; __block NSMutableData *dits = [NSMutableData new]; plainte.fileHandleForReading.readabilityHandler = ^(NSFileHandle *h) { NSData *d = h.availableData; if (!d.length) { h.readabilityHandler = nil; return; } @synchronized (dits) { if (dits.length < 200000) [dits appendData:d]; } }; __block NSMutableDictionary<NSString *, NSNumber *> *rang = [NSMutableDictionary new]; __block NSMutableArray<NSNumber *> *poids = [NSMutableArray new]; __block double dernier = 0; t.standardInput = NSFileHandle.fileHandleWithNullDevice; NSMutableString *reste = [NSMutableString new]; __block NSString *fini = nil;
    void (^lire)(NSData *) = ^(NSData *d) { [reste appendString:[[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: @""]; NSRange n; while ((n = [reste rangeOfString:@"\n"]).length) { NSString *g = [reste substringToIndex:n.location]; [reste deleteCharactersInRange:NSMakeRange(0, n.location + 1)]; if ([g hasPrefix:@"KUMO PART "]) { NSArray *p = [[g substringFromIndex:10] componentsSeparatedByString:@" "]; double tot = p.count > 2 ? [p[2] doubleValue] : 0; if (tot > 0) { NSUInteger i = rang[p[0]].unsignedIntegerValue; double part = MIN(1, [p[1] doubleValue] / tot); if (poids.count) { double b = 0; for (NSUInteger k = 0; k < i; k++) b += poids[k].doubleValue; part = b + part * poids[i].doubleValue; } dernier = MAX(dernier, part); x[@"etat"] = [NSString stringWithFormat:@"%.0f %%", dernier * 100]; [self raconter:x etat:@{ @"etape": @"telecharge", @"part": @(dernier), @"titre": x[@"nom"] }]; } }
        else if ([g hasPrefix:@"KUMO INFOS "]) { NSDictionary *i = [NSJSONSerialization JSONObjectWithData:[[g substringFromIndex:11] dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil]; if ([i isKindOfClass:NSDictionary.class]) { if ([i[@"title"] isKindOfClass:NSString.class]) x[@"nom"] = i[@"title"]; if ([i[@"is_live"] isEqual:@YES]) { x[@"raison"] = @"direct"; tuer(t.processIdentifier); } double som = 0; NSMutableArray *T = [NSMutableArray new]; for (NSDictionary *q in [i[@"requested_formats"] isKindOfClass:NSArray.class] ? i[@"requested_formats"] : @[]) { id z = [q[@"filesize"] isKindOfClass:NSNumber.class] ? q[@"filesize"] : q[@"filesize_approx"]; double v = [z isKindOfClass:NSNumber.class] ? [z doubleValue] : 0; som += v; if ([q[@"format_id"] isKindOfClass:NSString.class]) rang[q[@"format_id"]] = @(T.count); [T addObject:@(v)]; } for (NSNumber *v in T) [poids addObject:@(som ? v.doubleValue / som : 1. / T.count)]; } [self raconter:x etat:@{ @"etape": @"telecharge", @"part": @0, @"titre": x[@"nom"] }]; }
        else if ([g hasPrefix:@"KUMO CONVERTIT"]) [self raconter:x etat:@{ @"etape": @"convertit", @"titre": x[@"nom"] }]; else if ([g hasPrefix:@"KUMO FICHIER "]) fini = [g substringFromIndex:13]; } };
    s.fileHandleForReading.readabilityHandler = ^(NSFileHandle *h) { NSData *d = h.availableData; if (!d.length) { h.readabilityHandler = nil; return; } dispatch_async(dispatch_get_main_queue(), ^{ lire(d); }); };
    t.terminationHandler = ^(NSTask *t) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        [x removeObjectForKey:@"tache"]; self.telecharge--; NSString *ou = nil;
        if (!t.terminationStatus && fini) { NSString *D = [F URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask][0].path, *n = fini.lastPathComponent; ou = [D stringByAppendingPathComponent:n]; for (int i = 2; [F fileExistsAtPath:ou]; i++) ou = [D stringByAppendingPathComponent:[NSString stringWithFormat:@"%@ (%d).%@", n.stringByDeletingPathExtension, i, n.pathExtension]]; if (![F moveItemAtPath:fini.isAbsolutePath ? fini : [T stringByAppendingPathComponent:fini] toPath:ou error:nil]) ou = nil; }
        if (ou) { x[@"fichier"] = ou; x[@"nom"] = ou.lastPathComponent; x[@"etat"] = @""; self.neuf = YES; } else { x[@"etat"] = @"✕"; if (!x[@"raison"]) @synchronized (dits) { x[@"raison"] = x[@"annule"] ? @"annule" : t.terminationStatus ? raison([[NSString alloc] initWithData:dits encoding:NSUTF8StringEncoding] ?: @"") : @"rien"; } } [self raconter:x etat:ou ? @{ @"chemin": ou, @"titre": x[@"nom"] } : @{ @"rate": x[@"raison"] }]; if (x[@"annule"]) [self.prises removeObject:x]; [F removeItemAtPath:T error:nil]; [self.barre activite]; if (mesure) { printf("attrapé %s\n", ou.lastPathComponent.UTF8String ?: "raté"); fflush(stdout); } }); };
    NSError *e; if (![t launchAndReturnError:&e]) { [self raconter:x etat:@{ @"rate": @"absent" }]; x[@"etat"] = @"✕"; self.telecharge--; [self.barre activite]; }
}
#pragma mark 10ten, dans le moteur de Safari (macOS 15.4 et plus ; pas sur iPad)
- (void)suivreDixten:(Onglet *)avant { if (@available(macOS 15.4, *)) if (ctl && self.actuel) { WKWebExtensionController *c = ctl; WKWebExtensionContext *k = actives.allValues.firstObject; if (k && ![k.openTabs containsObject:(id)self.actuel]) [c didOpenTab:(id)self.actuel]; [c didActivateTab:(id)self.actuel previousActiveTab:(id)avant]; } }
// 10ten retient lui-même s'il est allumé : on compare à ce qui est voulu, et on n'appuie que si c'est différent. Une page déjà ouverte ne l'apprend pas : il faut la recharger.
- (void)accorderDixten { if (@available(macOS 15.4, *)) { WKWebExtensionContext *k = self.dixten; if (!k) return; [k loadBackgroundContentWithCompletionHandler:^(NSError *e) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ BOOL eteint = [[k actionForTab:(id)self.actuel].label isEqual:k.webExtension.displayActionLabel]; if (eteint && oui(@"dixten")) [k performActionForTab:(id)self.actuel]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 900 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ for (Kumo *x in fenetres) if (x.actuel.hote) [x.actuel.web reload]; }); }); }]; } }
- (NSArray *)tabsForWebExtensionContext:(id)c { return self.onglets.copy; } - (id)activeTabForWebExtensionContext:(id)c { return self.actuel; } - (CGRect)frameForWebExtensionContext:(id)c { return self.fenetre.frame; } - (BOOL)isPrivateForWebExtensionContext:(id)c { return self.prive; }
- (NSArray *)webExtensionController:(id)c openWindowsForExtensionContext:(id)k { return fenetres.copy; } - (id)webExtensionController:(id)c focusedWindowForExtensionContext:(id)k { return K; }
#pragma mark Fenêtre
// Plein écran : la page touche les bords, et seul le haut reste arrondi, sous la barre.
- (void)arrondir:(BOOL)o {
    BOOL film = self.actuel.web && [self.actuel.web respondsToSelector:@selector(fullscreenState)] && [[self.actuel.web valueForKey:@"fullscreenState"] intValue] != 0;
    if (doigt) { NSRect t = self.fenetre.contentView.bounds; self.page.frame = o ? NSMakeRect(M, M, t.size.width - 2 * M, t.size.height - HB - 3 * M) : NSMakeRect(0, 0, t.size.width, t.size.height - HB - 2 * M); self.cadre.coins = film ? 0 : o ? 15 : 3; self.cadre.frame = self.page.frame; return; }
    NSRect r = self.fenetre.contentView.bounds; [CATransaction begin]; [CATransaction setDisableActions:YES]; BOOL dessous = oui(@"transparence") && self.actuel.hote; self.page.frame = dessous ? NSMakeRect(0, self.bas, r.size.width, r.size.height - self.bas) : o ? NSMakeRect(M, M + self.bas, r.size.width - 2 * M, r.size.height - HB - 3 * M - self.bas) : NSMakeRect(0, self.bas, r.size.width, r.size.height - HB - 2 * M - self.bas);
    self.page.layer.cornerRadius = dessous ? 0 : o ? 18 : 14; self.page.layer.maskedCorners = 15; self.page.layer.cornerCurve = o ? kCACornerCurveContinuous : kCACornerCurveCircular;  self.page.layer.masksToBounds = YES; [CATransaction commit]; [BW placer]; [self encadrer];
}
// Les vrais boutons de la fenêtre, centrés dans la barre.
- (void)feux {
    if (doigt || self.fenetre.styleMask & NSWindowStyleMaskFullScreen) return; NSView *t = [self.fenetre standardWindowButton:NSWindowCloseButton].superview, *c = t.superview; if (!c) return; CGFloat h = HB + 2 * M; self.replace = YES; NSRect r = c.frame, n = NSMakeRect(0, self.fenetre.frame.size.height - h, self.fenetre.frame.size.width, h); if (!NSEqualRects(r, n)) c.frame = n;
    for (int b = 0; b < 3; b++) { NSButton *x = [self.fenetre standardWindowButton:b]; NSPoint p = NSMakePoint(M + 18 + 23 * b, round((h - x.frame.size.height) / 2)); if (!NSEqualPoints(x.frame.origin, p)) [x setFrameOrigin:p]; } self.replace = NO;
}
// macOS remet ses pastilles à leur place à lui après un plein écran : on les remet à la nôtre dès qu'elles bougent.
- (void)surveillerFeux { NSView *t = [self.fenetre standardWindowButton:NSWindowCloseButton].superview; for (NSView *v in @[ t, t.superview, [self.fenetre standardWindowButton:NSWindowCloseButton] ]) { v.postsFrameChangedNotifications = YES; [NSNotificationCenter.defaultCenter removeObserver:self name:NSViewFrameDidChangeNotification object:v]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(feuxBouges:) name:NSViewFrameDidChangeNotification object:v]; } }
- (void)feuxBouges:(NSNotification *)n { if (self.replace || self.transition) return; [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(feux) object:nil]; [self performSelector:@selector(feux) withObject:nil afterDelay:0]; }
- (void)windowWillEnterFullScreen:(NSNotification *)n { self.transition = YES; } - (void)windowWillExitFullScreen:(NSNotification *)n { self.transition = YES; }
- (void)windowDidResize:(NSNotification *)n { [self feux]; [self arrondir:!(self.fenetre.styleMask & NSWindowStyleMaskFullScreen)]; } - (void)windowDidBecomeKey:(NSNotification *)n { K = self; [self feux]; if (@available(macOS 15.4, *)) if (ctl) [ctl didFocusWindow:(id)self]; }
- (void)windowWillClose:(NSNotification *)n { if (doigt || fenetres.count < 2) return; self.fermee = YES; [fenetres removeObject:self]; if (@available(macOS 15.4, *)) [ctl didCloseWindow:(id)self]; for (Onglet *o in self.onglets) [self lacher:o]; [self.onglets removeAllObjects]; BarreWeb *b = (BarreWeb *)self.barre; [b.vue.configuration.userContentController removeAllScriptMessageHandlers]; [b removeFromSuperview]; if (K == self) K = fenetres.lastObject; [K garder]; for (Kumo *k in fenetres) [k.barre ranger:NO]; [reserve addObject:self]; /* l'app s'appuie encore sur la première */ }
- (void)windowDidEnterFullScreen:(NSNotification *)n { self.transition = NO; [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"plein"]; [self arrondir:NO]; if (!doigt) [self.barre ranger:NO]; } - (void)windowDidExitFullScreen:(NSNotification *)n { self.transition = NO; if (!doigt) { [self surveillerFeux]; [self feux]; [self performSelector:@selector(feux) withObject:nil afterDelay:.05]; [self performSelector:@selector(feux) withObject:nil afterDelay:.4]; } if (!_sort) [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"plein"]; if (doigt) for (int b = 0; b < 3; b++) [self.fenetre standardWindowButton:b].hidden = YES; else { [self arrondir:YES]; [self.barre ranger:NO]; } if (_sort) [NSApp replyToApplicationShouldTerminate:YES]; }
static BOOL _sort; static NSMutableArray *reserve;
// Sortir du plein écran avant de quitter : sinon macOS garde un bureau fantôme.
- (void)applicationWillTerminate:(NSNotification *)n { for (NSDictionary *x in self.prises) if (x[@"tache"]) [(NSTask *)x[@"tache"] terminate]; } // rien ne continue dans son dos
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)a { [self garder]; [historique poser]; [favoris poser]; Kumo *p = nil; for (Kumo *k in fenetres) if (k.fenetre.styleMask & NSWindowStyleMaskFullScreen) p = k; if (_sort || !p) return NSTerminateNow; _sort = YES; [p.fenetre toggleFullScreen:nil]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [a replyToApplicationShouldTerminate:YES]; }); return NSTerminateLater; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)a hasVisibleWindows:(BOOL)v { [K.fenetre makeKeyAndOrderFront:nil]; return YES; }
// Le navigateur par défaut : macOS pose lui-même la question, Kumo ne fait que la demander.
- (BOOL)parDefaut { NSURL *u = [NSWorkspace.sharedWorkspace URLForApplicationToOpenURL:[NSURL URLWithString:@"https://example.com/"]]; return [[NSBundle bundleWithURL:u].bundleIdentifier isEqual:NSBundle.mainBundle.bundleIdentifier]; }
- (void)mettreParDefaut {
    if (essai()) return; NSURL *moi = NSBundle.mainBundle.bundleURL; NSWorkspace *w = NSWorkspace.sharedWorkspace; void (^fin)(NSError *) = ^(NSError *e) { dispatch_async(dispatch_get_main_queue(), ^{ if (e) NSLog(@"kumo : par défaut, %@", e); if ([self parDefaut]) [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"parDefaut"]; [self direDefaut]; }); };
    if (@available(macOS 12.0, *)) [w setDefaultApplicationAtURL:moi toOpenURLsWithScheme:@"http" completionHandler:^(NSError *e) { if (e) return fin(e); [w setDefaultApplicationAtURL:moi toOpenURLsWithScheme:@"https" completionHandler:fin]; }];
}
- (void)direDefaut { NSString *j = [NSString stringWithFormat:@"globalThis.K&&(K.defaut=%@,dispatchEvent(new Event('kumo-defaut')))", [self parDefaut] ? @"true" : @"false"]; for (Kumo *k in fenetres) for (Onglet *o in k.onglets) if ([o.url.absoluteString hasPrefix:@"kumo://pages/reglages"]) [o.web evaluateJavaScript:j completionHandler:nil]; }
- (void)applicationDidBecomeActive:(NSNotification *)n { [self direDefaut]; }
// Choisi ici, puis perdu : on le dit une fois, avec la date dans le journal pour comprendre qui l'a changé.
- (void)surveillerDefaut {
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; if (essai() || ![u boolForKey:@"parDefaut"] || [self parDefaut]) return; NSLog(@"kumo : n'est plus le navigateur par défaut"); [u setBool:NO forKey:@"parDefaut"];
    NSAlert *a = [NSAlert new]; a.messageText = mot(@"defautPerdu"); a.informativeText = mot(@"defautPerduPhrase"); a.icon = portrait(); [a addButtonWithTitle:mot(@"defautMettre")]; [a addButtonWithTitle:mot(@"defautLaisser")]; [a beginSheetModalForWindow:self.fenetre completionHandler:^(NSModalResponse r) { if (r == NSAlertFirstButtonReturn) [self mettreParDefaut]; }];
}
- (void)application:(NSApplication *)a openURLs:(NSArray<NSURL *> *)l { for (NSURL *u in l) [K ouvrir:u actif:YES]; [K.fenetre makeKeyAndOrderFront:nil]; }
#pragma mark Les pubs sont-elles bloquées ? (--pubs)
- (void)essaiPubs {
    if (@available(macOS 15.4, *)) for (int q = 1; q < 30; q += 4) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, q * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WKWebExtensionContext *k = actives[@"ubol"]; if (k) NSLog(@"kumo : ubol %d s, règles %d, erreurs %@", q, k.hasContentModificationRules, [[k.errors valueForKey:@"localizedDescription"] componentsJoinedByString:@" ; "]); });
    [self ouvrir:[NSURL URLWithString:@"https://example.com/"] actif:YES]; Onglet *o = self.actuel;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (NSProcessInfo.processInfo.environment[@"KUMO_DURABLE"] ? 24 : 6) * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [o.web callAsyncJavaScript:@"const U={temoin:'https://cdn.jsdelivr.net/npm/jquery@3.7.1/dist/jquery.min.js',google:'https://securepubads.g.doubleclick.net/tag/js/gpt.js',adsense:'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',criteo:'https://static.criteo.net/js/ld/publishertag.js',taboola:'https://cdn.taboola.com/libtrc/loader.js',mesure:'https://www.google-analytics.com/analytics.js',amazon:'https://c.amazon-adsystem.com/aax2/apstag.js'};const r={};await Promise.all(Object.entries(U).map(([n,u])=>new Promise(f=>{const s=document.createElement('script');s.src=u;s.onload=()=>{r[n]='PASSE';f()};s.onerror=()=>{r[n]='bloqué';f()};document.head.append(s);setTimeout(()=>{r[n]??='délai';f()},6000)})));const d=document.createElement('div');d.className='adsbygoogle ad-banner';d.textContent='pub';document.body.append(d);await new Promise(f=>setTimeout(f,500));r.encart=getComputedStyle(d).display;return JSON.stringify(r)" arguments:@{} inFrame:nil inContentWorld:WKContentWorld.pageWorld completionHandler:^(id r, NSError *e) { printf("pubs %lu listes %s\n", self.regles.count, [[r ?: e description] UTF8String]); fflush(stdout); [NSApp terminate:nil]; }]; });
}
#pragma mark Vérifier l'interface (--interface) et 10ten (--dixten)
- (void)essaiDixten {
    self.fenetre.level = NSFloatingWindowLevel; // devant : une fenêtre recouverte met sa page en pause
    [self ouvrir:[NSURL URLWithString:@"https://ja.wikipedia.org/wiki/%E6%9C%88"] actif:YES]; __block int n = 0;
    [NSTimer scheduledTimerWithTimeInterval:3 repeats:YES block:^(NSTimer *t) { n++; if (n == 2) { if (!oui(@"dixten")) [self basculerDixten]; else [self accorderDixten]; if (@available(macOS 15.4, *)) { WKWebExtensionContext *k = self.dixten; printf("contenu injecté %d, autorisé %d, fond %s\n", [k hasInjectedContentForURL:self.actuel.url], [k hasAccessToURL:self.actuel.url], [k.currentPermissions.allObjects componentsJoinedByString:@" "].UTF8String); [k loadBackgroundContentWithCompletionHandler:^(NSError *e) { printf("fond %s\n", (e.description ?: @"ok").UTF8String); }]; } } if (n == 3) { @try { WKWebView *f = [(id)self.dixten valueForKey:@"_backgroundWebView"]; [f callAsyncJavaScript:@"const e=async u=>{try{const r=await fetch(u,{mode:'no-cors',cache:'no-store'});return 'PASSE '+r.type}catch(x){return 'bloqué'}};return ['notify.bugsnag.com','sessions.bugsnag.com','data.10ten.life'].map(async h=>h+' '+await e('https://'+h+'/')).reduce(async(a,b)=>await a+', '+await b,'')" arguments:nil inFrame:nil inContentWorld:WKContentWorld.pageWorld completionHandler:^(id r, NSError *e) { printf("garde : %s\n", [r ?: e description].UTF8String); fflush(stdout); }]; } @catch (NSException *x) { printf("garde : pas de fond (%s)\n", x.reason.UTF8String); } } if (n < 4) return;
        [self.actuel.web evaluateJavaScript:@"(()=>{const a=[...document.querySelectorAll('#mw-content-text p a')].find(a=>/^[\u4e00-\u9fff]{2,}/.test(a.textContent)&&a.getBoundingClientRect().width);if(!window.k){window.k=1;window.vus=0;addEventListener('pointermove',()=>vus++,true);a.scrollIntoView({block:'center'})}window.k++;const b=a.getBoundingClientRect(),o={bubbles:true,cancelable:true,composed:true,view:window,clientX:b.x+6,clientY:b.y+b.height/2};const w=document.querySelector('#tenten-ja-window,[id*=tenten]');for(let i=0;i<14;i++)setTimeout(()=>{const x=o.clientX+i%7,y=o.clientY;document.elementFromPoint(x,y)?.dispatchEvent(new PointerEvent('pointermove',{...o,pointerType:'mouse',pointerId:1,isPrimary:true,clientX:x,screenX:x,screenY:y}))},i*60);return document.visibilityState+' '+Math.round(b.x+8)+' '+Math.round(b.y+b.height/2)+' vus:'+vus+' caret:'+typeof document.caretPositionFromPoint+' '+a.textContent+' → '+(w?w.tagName+' '+(w.shadowRoot?.textContent??w.textContent).replace(/\\s+/g,' ').slice(-200):'rien')+' '+[...document.documentElement.children].map(e=>e.tagName+'#'+e.id).join(' ')})()" completionHandler:^(id r, NSError *e) { NSArray *z = [[r description] componentsSeparatedByString:@" "]; WKWebView *w = self.actuel.web; for (int i = 0; i < 6 && z.count > 99; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, i * 120 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ NSPoint p = [w convertPoint:NSMakePoint([z[0] intValue] + i % 3, [z[1] intValue]) toView:nil]; [w mouseMoved:[NSEvent mouseEventWithType:NSEventTypeMouseMoved location:p modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:self.fenetre.windowNumber context:nil eventNumber:0 clickCount:0 pressure:0]]; }); if (@available(macOS 15.4, *)) { WKWebExtensionAction *q = [self.dixten actionForTab:(id)self.actuel]; printf("[%s \"%s\" onglets %lu] ", q.enabled ? "actif" : "inactif", q.label.UTF8String, ((WKWebExtensionContext *)self.dixten).openTabs.count); } printf("10ten %d : %s\n", n, [[r ?: e description] UTF8String]); if (n > (NSProcessInfo.processInfo.environment[@"KUMO_DURABLE"] ? 7 : 14)) { printf("erreurs %s\n", [[self.dixten valueForKey:@"errors"] description].UTF8String); fflush(stdout); [self photoVers:@"dixten.png"]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ exit(0); }); [t invalidate]; } fflush(stdout); }]; }];
}
- (void)photoVers:(NSString *)n { NSString *D = NSProcessInfo.processInfo.environment[@"KUMO_IMAGES"]; if (!D) return; NSTask *t = [NSTask new]; t.launchPath = @"/usr/sbin/screencapture"; t.arguments = @[ @"-x", @"-o", [NSString stringWithFormat:@"-l%ld", self.fenetre.windowNumber], [D stringByAppendingPathComponent:n] ]; [t launch]; }
- (void)essaiInterface { // une visite en images, à comparer à la version Firefox ; KUMO_JS : des étapes « nom|code pour la barre » à la place
    [self.fenetre setContentSize:NSMakeSize(1180, 760)]; for (NSString *u in @[ ACCUEIL, NSProcessInfo.processInfo.environment[@"KUMO_PAGE"] ?: @"https://fr.wikipedia.org/wiki/Nuage", @"https://example.com/" ]) [self ouvrir:[NSURL URLWithString:u] actif:[u isEqual:ACCUEIL]];
    NSString *J = NSProcessInfo.processInfo.environment[@"KUMO_JS"] ?: @"accueil|1;;page|gBrowser.selectedTab=gBrowser.tabs[1];;champ|kumo.chercher();;ecrire|gURLBar.inputField.value='wiki',gURLBar.inputField.dispatchEvent(new InputEvent('input'));;ferme|gURLBar.inputField.blur();;menu|kumo.ouvrirMenu();;attraper|kumo.ouvrirAttraper();;reglages|kumo.ouvrirAttraper(),openPreferences();;biblio|kumo.ouvrirBiblio('historique');;trouver|gBrowser.selectedTab=gBrowser.tabs[1],pontTrouver()";
    NSArray<NSString *> *E = [J componentsSeparatedByString:@";;"]; __block NSUInteger n = 0; __block int attente = 0;
    [NSTimer scheduledTimerWithTimeInterval:.7 repeats:YES block:^(NSTimer *t) {
        if (attente++ < 7) return; NSUInteger k = attente - 8; if (k / 3 >= E.count) { [t invalidate]; fflush(stdout); [NSApp terminate:nil]; return; } NSArray *x = [E[k / 3] componentsSeparatedByString:@"|"]; (void)n;
        BOOL page = [x[0] hasPrefix:@"@"]; if (k % 3 == 0) [page ? self.actuel.web : BW.vue evaluateJavaScript:[NSString stringWithFormat:@"(()=>{try{const r=(%@);return String(r)}catch(e){return 'ERREUR '+e+' '+(e.stack||'').slice(0,300)}})()", [[x subarrayWithRange:NSMakeRange(1, x.count - 1)] componentsJoinedByString:@"|"]] completionHandler:^(id r, NSError *e) { printf("%s : %s\n", [x[0] UTF8String], [[r ?: e description] UTF8String]); }];
        if (k % 3 == 2) [self photoVers:[x[0] stringByAppendingString:@".png"]];
    }];
}
#pragma mark Vérifier les fenêtres (--fenetres)
- (void)essaiFenetres {
    void (^dis)(NSString *, BOOL) = ^(NSString *n, BOOL v) { printf("%s %s\n", v ? "ok  " : "RATÉ", n.UTF8String); fflush(stdout); }; __block Kumo *deux, *secret; __block Onglet *w; __block NSUInteger n = 0; NSUInteger H = historique.l.count; double debut = floor(NSDate.date.timeIntervalSince1970); mesure = NO; // l'historique compte aussi, dans un dossier d'essai
    [self ouvrir:[NSURL URLWithString:ACCUEIL] actif:YES]; [self ouvrir:[NSURL URLWithString:@"https://example.com/"] actif:YES]; w = self.actuel; void (^js)(Kumo *, NSString *, void (^)(id)) = ^(Kumo *k, NSString *s, void (^f)(id)) { [((BarreWeb *)k.barre).vue evaluateJavaScript:s completionHandler:^(id r, NSError *e) { f(r ?: e.description); }]; };
    void (^souris)(int) = ^(int b) { NSRect r = [w.web.window convertRectToScreen:[w.web convertRect:w.web.bounds toView:nil]]; CGPoint q = CGPointMake(NSMidX(r), NSScreen.screens[0].frame.size.height - NSMidY(r)); for (int t = 0; t < 2; t++) { CGEventRef c = CGEventCreateMouseEvent(NULL, t ? kCGEventOtherMouseUp : kCGEventOtherMouseDown, q, (CGMouseButton)b); CGEventSetIntegerValueField(c, kCGMouseEventButtonNumber, b); NSEvent *e = [NSEvent eventWithCGEvent:c]; NSEvent *x = [NSEvent mouseEventWithType:e.type location:[w.web convertPoint:NSMakePoint(50, 50) toView:nil] modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.web.window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1]; CGEventRef y = CGEventCreateCopy(x.CGEvent); CGEventSetIntegerValueField(y, kCGMouseEventButtonNumber, b); [NSApp sendEvent:[NSEvent eventWithCGEvent:y] ?: x]; CFRelease(c); CFRelease(y); } };
    NSArray *E = @[ ^{ NSArray *v = historique.l.firstObject; dis(@"la page visitée est notée", [v[0] isEqual:@"https://example.com/"] && [v[2] doubleValue] >= debut); [w.web evaluateJavaScript:@"window.temoin=42" completionHandler:nil]; [self nouvelleFenetre]; },
        ^{ deux = fenetres.lastObject; deux.fenetre.level = NSFloatingWindowLevel; dis(@"deuxième fenêtre", fenetres.count == 2 && deux != self && deux.onglets.count == 1); js(deux, @"gBrowser.tabs.length+' '+gBrowser.selectedTab.label", ^(id r) { dis([NSString stringWithFormat:@"sa barre à elle : %@", r], [r isEqual:@"1 kumo."]); }); js(self, @"gBrowser.tabs.length", ^(id r) { dis(@"la première garde les siens", [r intValue] == 2); }); },
        ^{ NSRect f = self.fenetre.frame; [self detacher:w x:NSMaxX(f) - 60 y:NSScreen.screens[0].frame.size.height - f.origin.y - 20]; },
        ^{ Kumo *t = chezQui(w); dis(@"onglet sorti dans sa fenêtre", fenetres.count == 3 && t != self && t != deux && self.onglets.count == 1); [w.web evaluateJavaScript:@"window.temoin" completionHandler:^(id r, NSError *e) { dis(@"sans se recharger", [r isEqual:@42]); }]; [w.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://example.org/"]]]; },
        ^{ Kumo *t = chezQui(w); js(t, @"gBrowser.selectedTab.querySelector('.k-domaine').textContent", ^(id r) { dis([NSString stringWithFormat:@"sa nouvelle barre le suit : %@", r], [r isEqual:@"example.org"]); }); NSRect f = deux.fenetre.frame; [t ouvrir:[NSURL URLWithString:ACCUEIL] actif:NO]; [t detacher:w x:NSMidX(f) y:NSScreen.screens[0].frame.size.height - NSMaxY(f) + 30]; },
        ^{ dis(@"lâché sur une autre barre, il y va", chezQui(w) == deux); [deux epingler:w]; },
        ^{ js(deux, @"[gBrowser.pinnedTabCount,gBrowser.tabs[0].pinned,Math.round(gBrowser.tabs[0].getBoundingClientRect().width),Math.round(document.querySelector('#k-lentille').getBoundingClientRect().left-gBrowser.tabs[0].getBoundingClientRect().left)].join()", ^(id r) { dis([NSString stringWithFormat:@"épinglé devant, 46 points : %@", r], [r isEqual:@"1,true,46,0"]); }); [deux photoVers:@"epingle.png"]; [deux epingler:w]; },
        ^{ js(deux, @"gBrowser.pinnedTabCount+' '+gBrowser.tabs.length", ^(id r) { dis(@"décroché", [r isEqual:@"0 2"]); }); [deux epingler:w]; [self fenetrePrivee]; },
        ^{ secret = fenetres.lastObject; dis(@"fenêtre privée", secret.prive && !secret.conf.websiteDataStore.persistent && secret.conf.websiteDataStore != self.conf.websiteDataStore); js(secret, @"gBrowser.selectedTab.label", ^(id r) { dis([NSString stringWithFormat:@"elle s'appelle « %@ »", r], [r isEqual:mot(@"prive")]); }); n = historique.l.count; [secret ouvrir:[NSURL URLWithString:@"https://www.iana.org/"] actif:YES]; },
        ^{ [secret photoVers:@"privee.png"]; dis(@"rien de noté en privé", historique.l.count == n); [secret garder]; NSArray *s = [NSUserDefaults.standardUserDefaults arrayForKey:@"autres"]; dis(@"session : les fenêtres normales, pas la privée", s.count == fenetres.count - 2 && ![[s description] containsString:@"iana"]); [secret.fenetre performClose:nil]; },
        ^{ dis(@"fermer la privée laisse les autres", ![fenetres containsObject:secret] && fenetres.count >= 2); dis(@"le premier onglet de l'autre est épinglé en mémoire", [[NSUserDefaults.standardUserDefaults arrayForKey:@"autres"].description containsString:@"example.org"]); [self reglage:@"theme" valeur:@"ambre"]; },
        ^{ js(deux, @"getComputedStyle(document.documentElement).getPropertyValue('--k-accent').trim()+K.theme", ^(id r) { dis([NSString stringWithFormat:@"le ciel change partout : %@", r], [r hasSuffix:@"ambre"]); }); [self reglage:@"theme" valeur:@"nuit"]; },
        ^{ souris(3); }, ^{ dis([NSString stringWithFormat:@"bouton retour de la souris : %@", w.web.URL.host], [w.web.URL.host isEqual:@"example.com"]); souris(4); }, ^{ dis([NSString stringWithFormat:@"bouton suivant de la souris : %@", w.web.URL.host], [w.web.URL.host isEqual:@"example.org"]); },
        ^{ exit(0); } ];
    __block NSUInteger k = 0; [NSTimer scheduledTimerWithTimeInterval:2.6 repeats:YES block:^(NSTimer *t) { if (k < E.count) ((void (^)(void))E[k++])(); }];
}
#pragma mark Aller-retour entre moteurs (--laisser adresses… / --reprendre)
- (void)essaiPassage:(NSArray<NSString *> *)a {
    if ([a containsObject:@"--laisser"]) { [self poser:@"chat" valeur:@"A3"]; [self poser:@"mode" valeur:@"clair"]; [self poser:@"minuscules" valeur:@NO]; [self poser:@"plusSuit" valeur:@YES]; for (NSString *u in a) if ([u hasPrefix:@"http"]) { Onglet *o = [Onglet new]; o.url = [NSURL URLWithString:u]; o.titre = u.lastPathComponent; [self.onglets addObject:o]; } self.actuel = self.onglets.firstObject; [favoris noter:@"https://favori.test/" titre:@"Favori"]; [historique noter:@"https://visite.test/" titre:@"Visite"];
        NSArray *k = [NSHTTPCookie cookiesWithResponseHeaderFields:@{ @"Set-Cookie": @"essai=v1; Path=/; Domain=.exemple.com; Secure; HttpOnly; SameSite=Lax; Expires=Fri, 01 Jan 2029 00:00:00 GMT" } forURL:[NSURL URLWithString:@"https://exemple.com/"]];
        return [self.conf.websiteDataStore.httpCookieStore setCookie:k[0] completionHandler:^{ [self laisser:^{ printf("laissé\n"); fflush(stdout); exit(0); }]; }]; }
    [self.conf.websiteDataStore.httpCookieStore getAllCookies:^(NSArray<NSHTTPCookie *> *l) { for (NSHTTPCookie *c in l) printf("cookie %s %s=%s http:%d sûr:%d %s\n", c.domain.UTF8String, c.name.UTF8String, c.value.UTF8String, c.HTTPOnly, c.secure, (c.sameSitePolicy ?: @"-").UTF8String); printf("session %s\nhistorique %lu favoris %lu thème %s réglages %s\n", [[[NSUserDefaults.standardUserDefaults arrayForKey:@"session"] description] stringByReplacingOccurrencesOfString:@"\n" withString:@""].UTF8String, historique.l.count, favoris.l.count, theme().UTF8String, [[[self choix] description] stringByReplacingOccurrencesOfString:@"\n" withString:@""].UTF8String); fflush(stdout); exit(0); }];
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
        ^{ self.actuel.occupe = NO; for (int i = 0; i < 6; i++) { Onglet *o = [Onglet new]; o.titre = [NSString stringWithFormat:@"Un onglet numéro %d", i]; o.url = [NSURL URLWithString:@"https://exemple.test/"]; [self.onglets addObject:o]; } [self.barre ranger:YES]; }, ^{ for (NSArray *x in @[ @[ @"https://ja.wikipedia.org/wiki/%E9%9B%B2", @"雲 - Wikipedia" ], @[ @"https://github.com/TaoEffects/kumo", @"Kumo" ], @[ @"https://fr.wikipedia.org/wiki/Chat", @"Chat — Wikipédia" ] ]) [historique noter:x[0] titre:x[1]]; historique.sale = NO; [self chercher]; self.champ.stringValue = @"wiki"; [self controlTextDidChange:nil]; }, ^{ [self finChamp]; [self voir:@"historique"]; }, ^{ [self menu:NSMakePoint(self.barre.bounds.size.width - 266, M + HB + 8)]; }, ^{ [self finMenu]; [self voirReglages]; } ];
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
        doigt = NSProcessInfo.processInfo.physicalMemory < 3e9 || NSProcessInfo.processInfo.environment[@"KUMO_DOIGT"]; if (!doigt) { HB = 58; HO = 46; LB = 42; }
        [NSUserDefaults.standardUserDefaults registerDefaults:@{ @"minuscules": @YES, @"rangement": @YES, @"plume": @YES, @"plein": @(doigt), @"AppleMenuBarVisibleInFullscreen": @NO, @"NSFullScreenMenuItemEverywhere": @NO }];
        [Carnet heriter]; [NSApplication sharedApplication]; NSApp.activationPolicy = essai() && !doigt ? NSApplicationActivationPolicyAccessory : NSApplicationActivationPolicyRegular; K = [Kumo new]; NSApp.delegate = K; [NSApp run];
    }
}
