// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDPanel : NSObject
+ (instancetype)withTitle:(NSString *)title;
- (instancetype)subtitle:(NSString *)text;
- (instancetype)text:(NSString *)text;
- (instancetype)option:(NSString *)title chosen:(BOOL)chosen stay:(BOOL)stay tap:(void (^)(void))tap;
- (instancetype)item:(NSString *)symbol title:(NSString *)title detail:(NSString *)detail tap:(void (^)(void))tap;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (instancetype)danger:(NSString *)symbol title:(NSString *)title detail:(NSString *)detail tap:(void (^)(void))tap;
- (UITextField *)field:(NSString *)placeholder text:(NSString *)text;
- (instancetype)primary:(NSString *)title keepOpen:(BOOL)keep tap:(void (^)(void))tap;
- (instancetype)quiet:(NSString *)title tap:(void (^)(void))tap;
- (void)setError:(NSString *)error;
- (void)show;
- (void)close;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
