// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>

@interface SKTSafariHandler : NSObject <NSExtensionRequestHandling>
@end

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@implementation SKTSafariHandler
- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    [context completeRequestReturningItems:@[] completionHandler:nil];
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
