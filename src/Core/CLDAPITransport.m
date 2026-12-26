// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import "CLDAPIRoute.h"
#import "CLDServerConfig.h"

#if defined(KYOTOK_API_RELAY)
#include "relay-public-build.h"
#import "CLDLogger.h"
#import "../Transport/Hysteria/KyoHy.h"
#import <Network/Network.h>
#import <UIKit/UIKit.h>
#include <dlfcn.h>
#include <objc/message.h>
#include <string.h>

#if !defined(KYOTOK_RELAY_SERVER_NAME) || \
    !defined(KYOTOK_RELAY_CERTIFICATE) || !defined(KYOTOK_RELAY_ACCESS)
#error The API relay requires a build-time public endpoint and TLS trust configuration.
#endif

typedef void (^CLDAPISelection)(NSURLSession *session);

@interface CLDAPIRelayDelegate : NSObject <NSURLSessionTaskDelegate>
@end

@implementation CLDAPIRelayDelegate
- (void)URLSession:(__unused NSURLSession *)session task:(__unused NSURLSessionTask *)task
    willPerformHTTPRedirection:(__unused NSHTTPURLResponse *)response newRequest:(__unused NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completionHandler {
    completionHandler(nil);
}
@end

static NSURLSession *gCLDRelaySession;
static NSURLSession *gCLDSelectedSession;
static NSTimeInterval gCLDSelectionExpiry;
static NSTimeInterval gCLDRelayRetryAfter;
static NSMutableArray<CLDAPISelection> *gCLDWaitingForRoute;
static NSUInteger gCLDRelayRequests;

static dispatch_queue_t CLDAPIRouteQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("online.yukihoshi.kyotok.api-route", DISPATCH_QUEUE_SERIAL);
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:nil usingBlock:^(__unused NSNotification *note) {
                dispatch_async(queue, ^{ gCLDSelectionExpiry = 0; });
            }];
    });
    return queue;
}

static BOOL CLDSessionProxy(NSURLSessionConfiguration *configuration, int port) {
    NSString *portString = [NSString stringWithFormat:@"%d", port];
    // Build with the project's iOS 16 SDK while using the public connection API where available.
    typedef void *(*CreateHTTPProxy)(nw_endpoint_t, nw_protocol_options_t);
    CreateHTTPProxy createProxy = (CreateHTTPProxy)dlsym(RTLD_DEFAULT, "nw_proxy_config_create_http_connect");
    SEL setProxy = NSSelectorFromString(@"setProxyConfigurations:");
    if (createProxy && [configuration respondsToSelector:setProxy]) {
        nw_endpoint_t endpoint = nw_endpoint_create_host("127.0.0.1", portString.UTF8String);
        id proxy = endpoint ? (__bridge_transfer id)createProxy(endpoint, nil) : nil;
        if (!proxy) return NO;
        ((void (*)(id, SEL, id))objc_msgSend)(configuration, setProxy, @[proxy]);
        return YES;
    }
    configuration.connectionProxyDictionary = @{
        @"HTTPEnable": @YES, @"HTTPProxy": @"127.0.0.1", @"HTTPPort": @(port),
        @"HTTPSEnable": @YES, @"HTTPSProxy": @"127.0.0.1", @"HTTPSPort": @(port),
    };
    return YES;
}

static NSURLSession *CLDStartRelaySession(void) {
    if (gCLDRelaySession) return gCLDRelaySession;
    int port = KyoHyStart(KYOTOK_RELAY_SERVER_NAME, KYOTOK_RELAY_CERTIFICATE,
                          KYOTOK_RELAY_ACCESS, "api.yukihoshi.online:60000", 18487);
    if (port <= 0 || port > 65535) return nil;
    NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    configuration.HTTPShouldSetCookies = NO;
    configuration.waitsForConnectivity = NO;
    if (!CLDSessionProxy(configuration, port)) { KyoHyStop(); return nil; }
    gCLDRelaySession = [NSURLSession sessionWithConfiguration:configuration delegate:[CLDAPIRelayDelegate new]
                                              delegateQueue:nil];
    return gCLDRelaySession;
}

static BOOL CLDNetworkFailure(NSURLResponse *response, NSError *error) {
    if (response || ![error.domain isEqualToString:NSURLErrorDomain]) return NO;
    switch (error.code) {
        case NSURLErrorTimedOut:
        case NSURLErrorCannotFindHost:
        case NSURLErrorCannotConnectToHost:
        case NSURLErrorDNSLookupFailed:
        case NSURLErrorNetworkConnectionLost:
        case NSURLErrorNotConnectedToInternet:
            return YES;
        default:
            return NO;
    }
}

static void CLDStopUnusedRelay(void) {
    if (!gCLDRelaySession || gCLDSelectedSession == gCLDRelaySession || gCLDRelayRequests) return;
    [gCLDRelaySession finishTasksAndInvalidate];
    gCLDRelaySession = nil;
    KyoHyStop();
}

static void CLDRunRequest(NSURLSession *session, NSURLRequest *request, CLDAPICompletion done) {
    BOOL relay = session == gCLDRelaySession;
    if (relay) gCLDRelayRequests++;
    [[session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (relay) dispatch_async(CLDAPIRouteQueue(), ^{ gCLDRelayRequests--; CLDStopUnusedRelay(); });
        done(data, response, error);
    }] resume];
}

static void CLDFinishSelection(NSURLSession *session, NSTimeInterval lifetime) {
    if (gCLDSelectedSession != session)
        CLDLog(@"API route: %@", session == NSURLSession.sharedSession ? @"system" : @"KyoTok relay");
    gCLDSelectedSession = session;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    gCLDSelectionExpiry = NSProcessInfo.processInfo.systemUptime + lifetime;
    NSArray<CLDAPISelection> *waiting = gCLDWaitingForRoute;
    gCLDWaitingForRoute = nil;
    for (CLDAPISelection done in waiting) done(session);
    CLDStopUnusedRelay();
}

static void CLDProbeRelay(NSURLRequest *probe) {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (gCLDRelayRetryAfter > now) { CLDFinishSelection(NSURLSession.sharedSession, 8); return; }
    NSURLSession *relay = CLDStartRelaySession();
    if (!relay) {
        gCLDRelayRetryAfter = now + 15;
        CLDFinishSelection(NSURLSession.sharedSession, 8);
        return;
    }
    gCLDRelayRequests++;
    [[relay dataTaskWithRequest:probe completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BOOL healthy = !error && data.length && [response isKindOfClass:NSHTTPURLResponse.class] &&
            ((NSHTTPURLResponse *)response).statusCode == 200;
        dispatch_async(CLDAPIRouteQueue(), ^{
            gCLDRelayRequests--;
            gCLDRelayRetryAfter = healthy ? 0 : NSProcessInfo.processInfo.systemUptime + 15;
            CLDFinishSelection(healthy ? relay : NSURLSession.sharedSession, healthy ? 75 : 8);
        });
    }] resume];
}

static void CLDSelectTransport(BOOL directFailed, CLDAPISelection done) {
    NSURLSession *direct = NSURLSession.sharedSession;
    if (gCLDSelectionExpiry > NSProcessInfo.processInfo.systemUptime &&
        (!directFailed || gCLDSelectedSession != direct)) {
        done(gCLDSelectedSession);
        return;
    }
    if (gCLDWaitingForRoute) { [gCLDWaitingForRoute addObject:done]; return; }
    gCLDWaitingForRoute = [NSMutableArray arrayWithObject:done];
    NSURLRequest *probe = [NSURLRequest requestWithURL:[NSURL URLWithString:KYOTOK_DEFAULT_SERVER @"/release"]
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:4];
    if (directFailed) { CLDProbeRelay(probe); return; }
    [[direct dataTaskWithRequest:probe completionHandler:^(__unused NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(CLDAPIRouteQueue(), ^{
            if (CLDNetworkFailure(response, error)) CLDProbeRelay(probe);
            else CLDFinishSelection(direct, 75);
        });
    }] resume];
}

static BOOL CLDAllowedRelayQuery(NSURLComponents *parts) {
    NSString *query = parts.percentEncodedQuery;
    if (!query.length) return YES;
    NSString *path = parts.percentEncodedPath;
    BOOL chat = [path isEqualToString:@"/chat/messages"];
    BOOL timedFeed = [@[@"/badges.json", @"/me.json", @"/rec.json", @"/tg.json", @"/profile-extras.json"] containsObject:path];
    NSString *prefix = chat ? @"after=" : @"t=";
    if ((!chat && !timedFeed) || ![query hasPrefix:prefix]) return NO;
    const char *value = [query substringFromIndex:prefix.length].UTF8String;
    size_t digits = strspn(value, "0123456789");
    return digits > 0 && digits <= (chat ? 16 : 15) && value[digits] == '\0';
}

static CLDAPIRoute CLDRouteForRequest(NSURLRequest *request) {
    NSURLComponents *parts = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    CLDAPIRoute route = CLDAPIRouteClassify(parts.scheme.UTF8String, parts.percentEncodedHost.UTF8String,
        parts.port.unsignedIntValue, parts.percentEncodedPath.UTF8String,
        (request.HTTPMethod ?: @"GET").UTF8String, parts.user != nil || parts.password != nil);
    if (route == CLDAPIRouteDirect || request.HTTPBodyStream ||
        [[request valueForHTTPHeaderField:@"Authorization"] length] ||
        [[request valueForHTTPHeaderField:@"Proxy-Authorization"] length] ||
        [[request valueForHTTPHeaderField:@"Content-Encoding"] length]) return CLDAPIRouteDirect;
    NSData *body = request.HTTPBody;
    if (route == CLDAPIRouteRead)
        return !body.length && CLDAllowedRelayQuery(parts) ? route : CLDAPIRouteDirect;

    NSUInteger maxBody = [parts.percentEncodedPath isEqualToString:@"/account/backup"] ? 65664 : 8192;
    NSString *contentType = [[[request valueForHTTPHeaderField:@"Content-Type"] lowercaseString] componentsSeparatedByString:@";"].firstObject;
    contentType = [contentType stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (parts.percentEncodedQuery.length || !body.length || body.length > maxBody ||
        ![contentType isEqualToString:@"application/json"]) return CLDAPIRouteDirect;
    id json = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
    if (![json isKindOfClass:NSDictionary.class]) return CLDAPIRouteDirect;
    NSString *path = parts.percentEncodedPath;
    if (([path isEqualToString:@"/reports"] && json[@"screenshot"]) ||
        (([path isEqualToString:@"/account/login/confirm"] || [path isEqualToString:@"/account/refresh"]) && json[@"avatar"]) ||
        ([path isEqualToString:@"/community/themes"] && [json[@"action"] isEqual:@"moderate"]))
        return CLDAPIRouteDirect;
    if ([path hasPrefix:@"/me/"]) {
        const char *proof = [request valueForHTTPHeaderField:@"x-kyotok-verify"].UTF8String;
        if (!proof || strlen(proof) != 64 || strspn(proof, "0123456789abcdef") != 64) return CLDAPIRouteDirect;
        NSDictionary *icons = [json[@"custom"] isKindOfClass:NSDictionary.class] ? json[@"custom"] : nil;
        for (id icon in icons.allValues)
            if ([icon isKindOfClass:NSDictionary.class] && icon[@"png"]) return CLDAPIRouteDirect;
    }
    return route;
}
#endif

#if !defined(KYOTOK_API_RELAY)
// Probe only the public catalog. Never race an authenticated request or retry a mutation.
@interface CLDNoxDirectDelegate : NSObject <NSURLSessionTaskDelegate>
@end
@implementation CLDNoxDirectDelegate
- (void)URLSession:(__unused NSURLSession *)session task:(__unused NSURLSessionTask *)task
    willPerformHTTPRedirection:(__unused NSHTTPURLResponse *)response newRequest:(__unused NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completionHandler {
    completionHandler(nil);
}
@end

static dispatch_queue_t CLDDirectQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("online.yukihoshi.nox.direct", DISPATCH_QUEUE_SERIAL); });
    return queue;
}
static NSURLSession *CLDDirectSession(void) {
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        cfg.waitsForConnectivity = NO;
        cfg.HTTPCookieStorage = nil;
        cfg.HTTPShouldSetCookies = NO;
        cfg.URLCredentialStorage = nil;
        cfg.URLCache = nil;
        cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        cfg.HTTPMaximumConnectionsPerHost = 6;
        session = [NSURLSession sessionWithConfiguration:cfg delegate:[CLDNoxDirectDelegate new] delegateQueue:nil];
    });
    return session;
}
static NSTimeInterval gDirectExpires;
static NSUInteger gDirectPort;
// A route identifier is internal. Each URL is always one of the same operator's TLS origins.
enum { CLDEdgeDirect = 3 };
static void CLDUseOrigin(NSURLComponents *parts, NSUInteger route) {
    parts.host = route == CLDEdgeDirect ? @"edge.yukihoshi.online" : @"api.yukihoshi.online";
    parts.port = route == 443 ? @443 : @60000;
}
static NSMutableArray *gDirectQueue;
typedef void (^CLDPortChoice)(NSUInteger port);
static void CLDChooseDirect(CLDPortChoice completion) {
    if (gDirectPort && NSProcessInfo.processInfo.systemUptime < gDirectExpires) {
        completion(gDirectPort);
        return;
    }
    if (gDirectQueue) {
        if (gDirectQueue.count < 64) [gDirectQueue addObject:[completion copy]];
        else completion(60000);
        return;
    }
    gDirectQueue = [NSMutableArray arrayWithObject:[completion copy]];
    __block BOOL resolved = NO;
    __block NSUInteger pending = 3;
    for (NSNumber *port in @[@60000, @443, @(CLDEdgeDirect)]) {
        NSURLComponents *url = [NSURLComponents componentsWithString:KYOTOK_DEFAULT_SERVER];
        CLDUseOrigin(url, port.unsignedIntegerValue);
        url.path = @"/release";
        NSURLRequest *probe = [NSURLRequest requestWithURL:url.URL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:4];
        [[CLDDirectSession() dataTaskWithRequest:probe completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            BOOL success = !error && [response isKindOfClass:NSHTTPURLResponse.class] &&
                [(NSHTTPURLResponse *)response statusCode] == 200 && data.length && data.length < 1024 * 1024;
            id body = success ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            BOOL valid = [body isKindOfClass:NSDictionary.class] && [body[@"releases"] isKindOfClass:NSArray.class];
            dispatch_async(CLDDirectQueue(), ^{
                if (resolved) return;
                pending--;
                if (!valid && pending) return;
                resolved = YES;
                gDirectPort = valid ? port.unsignedIntegerValue : 60000;
                gDirectExpires = NSProcessInfo.processInfo.systemUptime + (valid ? 120 : 8);
                NSArray *waiting = gDirectQueue;
                gDirectQueue = nil;
                for (CLDPortChoice callback in waiting) callback(gDirectPort);
            });
        }] resume];
    }
}
static void CLDRequestDirect(NSURLRequest *request, NSUInteger port, BOOL mayRetry, CLDAPICompletion done) {
    NSURLComponents *parts = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    CLDUseOrigin(parts, port);
    NSMutableURLRequest *direct = [request mutableCopy];
    direct.URL = parts.URL;
    [[CLDDirectSession() dataTaskWithRequest:direct completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BOOL unavailable = !response && [error.domain isEqualToString:NSURLErrorDomain] &&
            (error.code == NSURLErrorTimedOut || error.code == NSURLErrorCannotConnectToHost ||
             error.code == NSURLErrorNetworkConnectionLost || error.code == NSURLErrorCannotFindHost);
        if (unavailable) {
            dispatch_async(CLDDirectQueue(), ^{ if (gDirectPort == port) gDirectExpires = 0; });
            if (mayRetry && !request.HTTPBody && !request.HTTPBodyStream && [request.HTTPMethod isEqual:@"GET"]) {
                CLDRequestDirect(request, port == 60000 ? 443 : 60000, NO, done);
                return;
            }
        }
        done(data, response, error);
    }] resume];
}
#endif

void CLDAPITransportRequest(NSURLRequest *request, CLDAPICompletion completion) {
#if defined(KYOTOK_API_RELAY)
    CLDAPIRoute route = CLDRouteForRequest(request);
    if (route != CLDAPIRouteDirect) {
        NSURLRequest *stable = [request copy];
        dispatch_async(CLDAPIRouteQueue(), ^{
            CLDSelectTransport(NO, ^(NSURLSession *session) {
                CLDRunRequest(session, stable, ^(NSData *data, NSURLResponse *response, NSError *error) {
                    BOOL retry = route == CLDAPIRouteRead && session == NSURLSession.sharedSession &&
                        CLDNetworkFailure(response, error);
                    if (!retry) { completion(data, response, error); return; }
                    dispatch_async(CLDAPIRouteQueue(), ^{
                        CLDSelectTransport(YES, ^(NSURLSession *alternate) {
                            if (alternate != session) CLDRunRequest(alternate, stable, completion);
                            else completion(data, response, error);
                        });
                    });
                });
            });
        });
        return;
    }
#else
    NSURL *url = request.URL;
    if ([url.scheme.lowercaseString isEqual:@"https"] && [url.host.lowercaseString isEqual:@"api.yukihoshi.online"] &&
        url.port.integerValue == 60000 && !url.user && !url.password && ![request valueForHTTPHeaderField:@"Host"]) {
        NSURLRequest *snapshot = [request copy];
        dispatch_async(CLDDirectQueue(), ^{
            CLDChooseDirect(^(NSUInteger port) { CLDRequestDirect(snapshot, port, YES, completion); });
        });
        return;
    }
#endif
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:completion] resume];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
