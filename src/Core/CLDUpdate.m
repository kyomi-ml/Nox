// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import "CLDUpdate.h"
#import "CLDVersion.h"
#import "CLDServerConfig.h"

static NSString *gAvailableRelease;
static NSTimeInterval gLastCheck;
static BOOL gChecking;
static NSMutableArray *gCallbacks;

static BOOL CLDReadReleaseOffer(id document, NSString **offer) {
    if (![document isKindOfClass:NSDictionary.class] || ![document[@"releases"] isKindOfClass:NSArray.class]) return NO;
    id current = document[@"current"];
    if (current == NSNull.null) return YES;
    if (![current isKindOfClass:NSString.class] || ![current length]) return NO;
    for (id row in document[@"releases"]) {
        if (![row isKindOfClass:NSDictionary.class] || ![row[@"release_id"] isEqual:current]) continue;
        id qa = row[@"qa_only"], draft = row[@"draft"], prerelease = row[@"prerelease"];
        if (([qa respondsToSelector:@selector(boolValue)] && [qa boolValue]) ||
            ([draft respondsToSelector:@selector(boolValue)] && [draft boolValue]) ||
            ([prerelease respondsToSelector:@selector(boolValue)] && [prerelease boolValue])) return YES;
        id version = row[@"version"], build = row[@"build"];
        if (![version isKindOfClass:NSString.class] || ![version length] || [version length] > 24 ||
            [version rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound ||
            ![build isKindOfClass:NSNumber.class]) return NO;
        long long number = [build longLongValue];
        if (number < 1 || number > 999999999 || [build doubleValue] != number ||
            ![current isEqualToString:[NSString stringWithFormat:@"cc-%lld", number]]) return NO;
        if (number > CLD_BUILD) *offer = [NSString stringWithFormat:@"%@ · %@", version, current];
        return YES;
    }
    return NO;
}

static void CLDRequestUpdate(BOOL force, void (^finished)(BOOL, NSString *)) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDRequestUpdate(force, finished); });
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        return;
    }
    if (finished) {
        if (!gCallbacks) gCallbacks = [NSMutableArray array];
        [gCallbacks addObject:[finished copy]];
    }
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (gChecking || (!force && gLastCheck > 0 && now - gLastCheck < 900)) return;
    gLastCheck = now;
    gChecking = YES;
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(@"/release")]
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:8];
    CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *reply, __unused NSError *error) {
        id doc = nil;
        if ([reply isKindOfClass:NSHTTPURLResponse.class] && ((NSHTTPURLResponse *)reply).statusCode == 200 && data.length)
            doc = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSString *offer = nil;
        BOOL success = CLDReadReleaseOffer(doc, &offer);
        dispatch_async(dispatch_get_main_queue(), ^{
            NSArray *callbacks = [gCallbacks copy];
            gCallbacks = nil;
            gChecking = NO;
            if (success && gAvailableRelease != offer && ![gAvailableRelease isEqualToString:offer]) {
                gAvailableRelease = offer;
                [NSNotificationCenter.defaultCenter postNotificationName:@"CLDReleaseChanged" object:nil];
            }
            for (void (^callback)(BOOL, NSString *) in callbacks) callback(success, gAvailableRelease);
        });
    });
}

NSString *CLDUpdateAvailable(void) {
    CLDRequestUpdate(NO, nil);
    return NSThread.isMainThread ? gAvailableRelease : nil;
}

void CLDCheckForUpdate(void (^finished)(BOOL, NSString *)) {
    CLDRequestUpdate(YES, finished);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
