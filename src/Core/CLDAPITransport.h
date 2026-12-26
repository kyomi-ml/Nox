// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
typedef void (^CLDAPICompletion)(NSData *data, NSURLResponse *response, NSError *error);

void CLDAPITransportRequest(NSURLRequest *request, CLDAPICompletion completion);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
