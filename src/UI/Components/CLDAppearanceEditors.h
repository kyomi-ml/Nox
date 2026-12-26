// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

FOUNDATION_EXPORT NSString *const CLDTabBarLayoutKey;
FOUNDATION_EXPORT NSArray<NSString *> *CLDTabBarRoleIdentifiers(void);
FOUNDATION_EXPORT void CLDRememberTabBarRoles(NSArray<NSString *> *roles);
FOUNDATION_EXPORT NSArray<NSNumber *> *CLDTabBarOrderedIndexes(NSArray<NSString *> *roles, NSArray<NSString *> *order);
FOUNDATION_EXPORT NSDictionary *CLDValidatedTabBarLayout(id stored);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
FOUNDATION_EXPORT void CLDPresentTabBarEditor(UIViewController *from, void (^applied)(BOOL restart));
FOUNDATION_EXPORT BOOL CLDPresentFontPreview(UIViewController *from, NSString *name, NSInteger family, NSURL *file, NSURL *boldFile,
                                            NSInteger percent, BOOL (^apply)(NSInteger percent), dispatch_block_t applied);
FOUNDATION_EXPORT UILayoutGuide *CLDEditorChrome(UIViewController *editor, NSString *title, NSArray<NSString *> *titles,
                                               NSArray<NSString *> *actions, NSArray<UIControl *> **controls);
FOUNDATION_EXPORT void CLDPresentEditor(UIViewController *editor, UIViewController *from);

FOUNDATION_EXPORT NSArray<NSString *> *CLDVisibleTabSymbols(void);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
