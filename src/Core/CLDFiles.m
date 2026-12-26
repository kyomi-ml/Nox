// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDFiles.h"
#import "CLDLogger.h"

static NSURL *CLDDocs(void) {
    return [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
}

static NSUInteger CLDMoveAll(NSURL *from, NSURL *to, NSSet<NSString *> *skip) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray *items = [fm contentsOfDirectoryAtPath:from.path error:nil];
    if (!items.count) return 0;
    [fm createDirectoryAtURL:to withIntermediateDirectories:YES attributes:nil error:nil];
    NSUInteger n = 0;
    for (NSString *name in items) {
        if ([skip containsObject:name.lowercaseString]) continue;
        NSURL *dst = [to URLByAppendingPathComponent:name];
        if ([fm fileExistsAtPath:dst.path]) continue;
        if ([fm moveItemAtURL:[from URLByAppendingPathComponent:name] toURL:dst error:nil]) n++;
    }
    return n;
}

static void CLDRemoveIfEmpty(NSURL *dir) {
    NSArray *left = [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir.path error:nil];
    if (left && !left.count) [NSFileManager.defaultManager removeItemAtURL:dir error:nil];
}

static void CLDMigrateOnce(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *docs = CLDDocs();
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    NSURL *root = [docs URLByAppendingPathComponent:@"kyotok" isDirectory:YES];
    [fm createDirectoryAtURL:root withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *marker = [root URLByAppendingPathComponent:@".layout2"];
    if ([fm fileExistsAtPath:marker.path]) return;
    NSUInteger moved = 0;
    NSURL *oldFonts = [docs URLByAppendingPathComponent:@"CLDFonts" isDirectory:YES];
    moved += CLDMoveAll(oldFonts, [root URLByAppendingPathComponent:@"fonts" isDirectory:YES], nil);
    CLDRemoveIfEmpty(oldFonts);
    for (NSString *old in @[@"kyotok-report.txt", @"kyotok-log.txt", @"kyotok-ui.txt"])
        [fm removeItemAtURL:[root URLByAppendingPathComponent:old] error:nil];
    NSSet *keep = [NSSet setWithArray:@[@"fonts", @"import", @".layout2"]];
    moved += CLDMoveAll(root, [root URLByAppendingPathComponent:@"import" isDirectory:YES], keep);
    [@"2" writeToURL:marker atomically:YES encoding:NSUTF8StringEncoding error:nil];
    CLDLog(@"files: tidied Documents/kyotok (moved %lu item(s))", (unsigned long)moved);
}

NSURL *CLDFilesDir(NSString *sub) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURL *documents = CLDDocs();
        for (NSString *path in @[@"CLDKonata", @"kyotok/konata"])
            [NSFileManager.defaultManager removeItemAtURL:[documents URLByAppendingPathComponent:path isDirectory:YES] error:nil];
        @try { CLDMigrateOnce(); } @catch (__unused NSException *e) {}
        [NSFileManager.defaultManager removeItemAtURL:[CLDDocs() URLByAppendingPathComponent:@"kyotok/hangs" isDirectory:YES] error:nil];
    });
    NSURL *root = [CLDDocs() URLByAppendingPathComponent:@"kyotok" isDirectory:YES];
    NSURL *dir = sub.length ? [root URLByAppendingPathComponent:sub isDirectory:YES] : root;
    [NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
