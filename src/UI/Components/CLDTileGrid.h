// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDTileGrid : UIView
@property (nonatomic, copy) UIView *(^makeTile)(NSString *key, NSInteger size);
@property (nonatomic, copy) void (^onEditing)(BOOL editing);
@property (nonatomic, readonly) BOOL editing;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (instancetype)initWithKeys:(NSArray<NSString *> *)keys;
- (void)setEditing:(BOOL)editing animated:(BOOL)animated;
- (NSInteger)sizeOfKey:(NSString *)key;
+ (NSArray<NSString *> *)orderedKeys:(NSArray<NSString *> *)keys;
+ (BOOL)editingNow;
+ (void)resetEditing;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
