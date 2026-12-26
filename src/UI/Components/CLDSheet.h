// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CLDSheet : UIViewController

@property (nonatomic, readonly, getter=isClosing) BOOL closing;

+ (void)showOptionsFrom:(UIViewController *)host
                  title:(NSString *)title
                options:(NSArray<NSString *> *)options
               swatches:(nullable NSArray<UIColor *> *)swatches
               selected:(NSInteger)selected
                 onPick:(void (^)(NSInteger index))onPick;

+ (void)showOptionsFrom:(UIViewController *)host
                  title:(NSString *)title
                options:(NSArray<NSString *> *)options
                 images:(nullable NSArray<UIImage *> *)images
               selected:(NSInteger)selected
                 onPick:(void (^)(NSInteger index))onPick;

+ (void)showSliderFrom:(UIViewController *)host
                 title:(NSString *)title
                   min:(float)min
                   max:(float)max
                  step:(float)step
                 value:(float)value
                format:(NSString *(^)(float v))format
              onChange:(void (^)(float v))onChange;

+ (void)showSwitchListFrom:(UIViewController *)host
                     title:(NSString *)title
                  subtitle:(nullable NSString *)subtitle
                     items:(NSArray<NSString *> *)items
                     leads:(nullable NSArray<UIView *> *)leads
                    states:(NSArray<NSNumber *> *)states
                 emptyText:(nullable NSString *)emptyText
                  onToggle:(void (^)(NSInteger index, BOOL on))onToggle;

+ (void)showSwitchListFrom:(UIViewController *)host
                     title:(NSString *)title
                  subtitle:(nullable NSString *)subtitle
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
                     items:(NSArray<NSString *> *)items
                    states:(NSArray<NSNumber *> *)states
                 emptyText:(nullable NSString *)emptyText
                  onToggle:(void (^)(NSInteger index, BOOL on))onToggle;

+ (void)showSwitchListFrom:(UIViewController *)host
                     title:(NSString *)title
                  subtitle:(nullable NSString *)subtitle
                     items:(NSArray<NSString *> *)items
                    states:(NSArray<NSNumber *> *)states
                 doneTitle:(NSString *)doneTitle
                    onDone:(void (^)(NSArray<NSNumber *> *states))onDone;

+ (void)showTextFieldFrom:(UIViewController *)host
                    title:(NSString *)title
              placeholder:(nullable NSString *)placeholder
                     text:(nullable NSString *)text
                   onDone:(void (^)(NSString *text))onDone;

+ (void)showPhotoPickerFrom:(UIViewController *)host
                      title:(NSString *)title
                   subtitle:(nullable NSString *)subtitle
                  thumbURLs:(NSArray<NSString *> *)thumbURLs
                  doneTitle:(NSString *)doneTitle
                     onDone:(void (^)(NSIndexSet *picked))onDone;

+ (void)showConfirmFrom:(UIViewController *)host
                  title:(NSString *)title
                message:(nullable NSString *)message
           confirmTitle:(NSString *)confirmTitle
            cancelTitle:(NSString *)cancelTitle
              onConfirm:(void (^)(void))onConfirm;

+ (void)showActionsFrom:(UIViewController *)host
                  title:(NSString *)title
               subtitle:(nullable NSString *)subtitle
                actions:(NSArray<NSString *> *)actions
                symbols:(nullable NSArray<NSString *> *)symbols
            destructive:(NSInteger)destructive
                 onPick:(void (^)(NSInteger index))onPick;

@end

NS_ASSUME_NONNULL_END
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
