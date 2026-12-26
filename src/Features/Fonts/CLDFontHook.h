// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

void CLDFontHookInit(void);
void CLDFontHookRefresh(void);
UIFont *CLDModFont(CGFloat size, UIFontWeight weight);
void CLDSetPreviewFont(UILabel *label, NSInteger family, CGFontRef graphicsFont, CGFloat size, UIFontWeight weight);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
void CLDSetTypefacePreview(UILabel *label, NSInteger family, CGFontRef regular, CGFontRef bold,
                           CGFloat size, UIFontWeight weight, NSString *language);

NSArray<NSString *> *CLDBundledFontNames(void);
NSURL *CLDFontURLForFile(NSString *file, BOOL bold);
NSString *CLDFontDisplayName(NSString *file);
BOOL CLDApplyFontSelection(NSInteger family, NSString *file, NSInteger percent);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
