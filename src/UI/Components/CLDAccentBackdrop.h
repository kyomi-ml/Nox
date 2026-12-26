// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT BOOL CLDMultiAccentEnabled(void);
FOUNDATION_EXPORT BOOL CLDHubAccentEnabled(void);
FOUNDATION_EXPORT int32_t CLDConfiguredCornerRGB(void);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
FOUNDATION_EXPORT NSString *CLDAccentModeTitle(void);
FOUNDATION_EXPORT void CLDResetAccentMode(void);
FOUNDATION_EXPORT void CLDInstallAccentBackdrop(UIView * _Nullable host);
FOUNDATION_EXPORT void CLDUpdateNativeAccentBackdrop(UIView * _Nullable host, BOOL visible);
FOUNDATION_EXPORT void CLDPresentAccentEditor(UIViewController *presenter, dispatch_block_t _Nullable applied);

NS_ASSUME_NONNULL_END
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
