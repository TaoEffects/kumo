// kumo-js : le moteur JavaScript de macOS, pour le petit calcul que YouTube impose à yt-dlp. Prend la place de deno (80 Mo).
// Il se présente comme QuickJS, que yt-dlp sait appeler : « kumo-js --script fichier ». Une fois le fichier lu, le programme s'enferme : ni fichier, ni réseau, ni autre programme.
#import <Foundation/Foundation.h>
#import <JavaScriptCore/JavaScriptCore.h>
extern int sandbox_init(const char *profil, uint64_t drapeaux, char **erreur);
int main(int c, const char **v) {
    @autoreleasepool {
        if (c < 3 || strcmp(v[1], "--script")) { puts("QuickJS version 2026-01-01\nkumo-js, sur JavaScriptCore"); return 1; }
        NSString *s = [NSString stringWithContentsOfFile:@(v[2]) encoding:NSUTF8StringEncoding error:nil]; if (!s) { fputs("illisible\n", stderr); return 2; }
        JSContext *j = [JSContext new]; __block int r = 0; void (^dire)(void) = ^{ NSMutableArray *l = [NSMutableArray new]; for (JSValue *x in JSContext.currentArguments) [l addObject:x.toString ?: @""]; NSString *t = [l componentsJoinedByString:@" "]; fputs(t.UTF8String, stdout); fputc('\n', stdout); };
        j[@"print"] = dire; j[@"console"] = @{ @"log": dire, @"info": ^{}, @"warn": ^{}, @"error": ^{}, @"debug": ^{} }; j.exceptionHandler = ^(JSContext *x, JSValue *e) { fprintf(stderr, "%s\n%s\n", e.toString.UTF8String, [e[@"stack"] toString].UTF8String); r = 1; };
        char *e = NULL; if (sandbox_init("(version 1)(deny default)(allow sysctl-read)(allow dynamic-code-generation)(allow file-read* (subpath \"/usr/share/icu\") (subpath \"/System/Library\"))", 0, &e)) { fputs("pas d'enclos\n", stderr); return 3; }
        [j evaluateScript:s]; fflush(stdout); return r;
    }
}
