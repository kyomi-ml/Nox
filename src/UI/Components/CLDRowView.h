// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, CLDRowTrailing) {
    CLDTrailingNone = 0,
    CLDTrailingChevron,
    CLDTrailingValueChevron,
    CLDTrailingToggle,
};

@interface CLDRowView : UIControl
- (instancetype)initWithSymbol:(NSString *)symbol
                         title:(NSString *)title
                      subtitle:(NSString *)subtitle
                      trailing:(CLDRowTrailing)trailing;
@property (nonatomic, copy)   NSString *value;
@property (nonatomic, assign, getter=isOn) BOOL on;
@property (nonatomic, assign) BOOL showSeparator;
@property (nonatomic, copy)   void (^onToggle)(BOOL);
@property (nonatomic, copy)   void (^onTap)(void);
@property (nonatomic, copy)   NSString *detail;
@property (nonatomic, copy)   NSString *settingsIdentifier;
@property (nonatomic, readonly) NSString *titleText, *subtitleText;
@property (nonatomic, readonly) NSString *symbolName;
@property (nonatomic, readonly) CLDRowTrailing trailingKind;
@property (nonatomic, copy)   void (^onInfo)(void);
@property (nonatomic, strong) UIView *preview;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (void)updateSubtitle:(NSString *)subtitle;
- (void)applyTheme;
- (void)setControlPinAction:(UIAccessibilityCustomAction *)action;
@property (nonatomic, strong) UIColor *tileFill;
@property (nonatomic) CGFloat tileTop, tileBottom;
@property (nonatomic, strong) UIView *below;
@property (nonatomic) BOOL keepsIcon;
- (void)setIconImage:(UIImage *)image;
- (CGFloat)preferredHeight;
@end

@interface CLDSegments : UIControl
- (instancetype)initWithLabels:(NSArray<NSString *> *)labels chosen:(NSInteger)chosen;
@property (nonatomic) NSInteger chosen;
@property (nonatomic, copy) void (^onPick)(NSInteger i);
@end

@interface CLDMiniPreview : UIView
@property (nonatomic, copy) void (^draw)(CGContextRef ctx, CGRect rect);
+ (instancetype)previewWithDraw:(void (^)(CGContextRef ctx, CGRect rect))draw;
@end

@interface CLDTileChoice : UIScrollView
- (instancetype)initWithImages:(NSArray<UIImage *> *)images labels:(NSArray<NSString *> *)labels chosen:(NSInteger)chosen tile:(CGSize)tile;
@property (nonatomic) BOOL dots;
@property (nonatomic, copy) void (^onPick)(NSInteger i);
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
