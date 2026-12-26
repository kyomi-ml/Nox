// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

void CLDAvatarInit(void);
void CLDAvatarRefresh(void);
void CLDAvatarShapeHost(UIView *host, UIViewController *profile);
BOOL CLDAvatarProfileChanged(UIViewController *profile);
void CLDAvatarClearFramesIn(UIView *container);
void CLDRingNoteColors(UIView *border, NSArray *colors);
void CLDRingNoteOriginal(UIView *border, NSArray *colors);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
void CLDStoryNoteWatched(id uid);

NSInteger CLDAvatarFrameKind(NSString *frameID);
NSArray<NSString *> *CLDAvatarExclusiveFrameIDs(void);
NSString *CLDAvatarFrameName(NSString *frameID);
UIImage *CLDAvatarFramePreview(NSInteger kind);
UIImage *CLDAvatarFrameArtwork(NSInteger kind, NSInteger shape, BOOL spin);
CGRect CLDAvatarFrameRect(CGRect avatarRect);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
