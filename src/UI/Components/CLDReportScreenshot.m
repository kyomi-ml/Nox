// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDReportScreenshot.h"
#import "CLDAppearanceEditors.h"
#import "CLDFontHook.h"
#import "CLDLoc.h"
#import "CLDTheme.h"
#import <CoreImage/CoreImage.h>

static const NSUInteger kReportMaxEdits = 64;

typedef NS_ENUM(NSInteger, CLDReportTool) {
    CLDReportCover = 0,
    CLDReportBlurTool,
    CLDReportCrop,
};

static UIImage *CLDReportResize(UIImage *image, CGFloat limit) {
    CGSize size = image.size;
    CGFloat factor = MIN(1, limit / MAX(size.width, size.height));
    CGRect area = CGRectMake(0, 0, MAX(1, floor(size.width * factor)), MAX(1, floor(size.height * factor)));
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1;
    format.opaque = YES;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:area.size format:format]
        imageWithActions:^(__unused UIGraphicsImageRendererContext *context) { [image drawInRect:area]; }];
}

NSData *CLDReportScreenshotJPEG(UIImage *image) {
    if (!image) return nil;
    for (NSNumber *width in @[@1280, @980, @720, @560, @440]) {
        UIImage *scaled = CLDReportResize(image, width.doubleValue);
        for (NSNumber *quality in @[@0.76, @0.57, @0.40]) {
            NSData *jpeg = UIImageJPEGRepresentation(scaled, quality.doubleValue);
            if (jpeg.length && jpeg.length <= 150 * 1024) return jpeg;
        }
    }
    return nil;
}

static UIImage *CLDReportBlur(UIImage *image) {
    CIImage *input = [CIImage imageWithCGImage:image.CGImage];
    CIImage *blurred = [[input imageByClampingToExtent] imageByApplyingFilter:@"CIGaussianBlur"
        withInputParameters:@{kCIInputRadiusKey: @(MAX(28, MAX(image.size.width, image.size.height) * 0.022))}];
    static CIContext *renderer;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ renderer = [CIContext contextWithOptions:nil]; });
    CGImageRef result = [renderer createCGImage:blurred fromRect:input.extent];
    if (!result) return nil;
    UIImage *output = [UIImage imageWithCGImage:result];
    CGImageRelease(result);
    return output;
}

@interface CLDReportEdit : NSObject
@property(nonatomic) CGRect rect;
@property(nonatomic) CLDReportTool tool;
@end

@implementation CLDReportEdit
@end

@interface CLDReportScreenshotCanvas : UIView
@property(nonatomic, strong) UIImage *image;
@property(nonatomic, strong) UIImage *blurred;
@property(nonatomic) CGRect blurredRegion;
@property(nonatomic, strong) NSMutableArray<CLDReportEdit *> *edits;
@property(nonatomic, copy) void (^selectionChanged)(void);
@property(nonatomic) CGPoint dragStart;
@property(nonatomic) CGRect draft;
@property(nonatomic) BOOL trackingMask;
@property(nonatomic) CLDReportTool tool;
- (CGRect)visibleRegion;
- (void)renderImageInRect:(CGRect)imageRect;
@end

@implementation CLDReportScreenshotCanvas

- (CGRect)visibleRegion {
    for (CLDReportEdit *edit in self.edits.reverseObjectEnumerator)
        if (edit.tool == CLDReportCrop) return edit.rect;
    return CGRectMake(0, 0, 1, 1);
}

- (CGRect)imageRect {
    CGRect region = [self visibleRegion];
    CGSize content = CGSizeMake(self.image.size.width * region.size.width, self.image.size.height * region.size.height);
    if (content.width <= 0 || content.height <= 0) return CGRectZero;
    CGFloat scale = MIN(self.bounds.size.width / content.width, self.bounds.size.height / content.height);
    CGSize size = CGSizeMake(content.width * scale, content.height * scale);
    return CGRectMake(CGRectGetMidX(self.bounds) - size.width / 2, CGRectGetMidY(self.bounds) - size.height / 2,
                      size.width, size.height);
}

static CGRect CLDReportMapRegion(CGRect region, CGRect imageRect) {
    return CGRectMake(imageRect.origin.x + region.origin.x * imageRect.size.width,
                      imageRect.origin.y + region.origin.y * imageRect.size.height,
                      region.size.width * imageRect.size.width, region.size.height * imageRect.size.height);
}

static CGRect CLDReportFullImageRect(CGRect visible, CGRect output) {
    CGFloat width = output.size.width / visible.size.width;
    CGFloat height = output.size.height / visible.size.height;
    return CGRectMake(output.origin.x - visible.origin.x * width, output.origin.y - visible.origin.y * height, width, height);
}

static CGRect CLDReportAlignCrop(CGRect selection, CGSize pixels) {
    CGFloat left = ceil(selection.origin.x * pixels.width - 0.000001);
    CGFloat top = ceil(selection.origin.y * pixels.height - 0.000001);
    CGFloat right = floor(CGRectGetMaxX(selection) * pixels.width + 0.000001);
    CGFloat bottom = floor(CGRectGetMaxY(selection) * pixels.height + 0.000001);
    return CGRectMake(left / pixels.width, top / pixels.height, MAX(0, right - left) / pixels.width,
                      MAX(0, bottom - top) / pixels.height);
}

- (UIImage *)blurForRegion:(CGRect)region {
    if (CGRectEqualToRect(region, self.blurredRegion)) return self.blurred;
    self.blurredRegion = region;
    UIImage *source = self.image;
    if (!CGRectEqualToRect(region, CGRectMake(0, 0, 1, 1))) {
        CGSize size = source.size;
        CGRect crop = CGRectMake(round(region.origin.x * size.width), round(region.origin.y * size.height),
                                 round(region.size.width * size.width), round(region.size.height * size.height));
        CGImageRef ref = source.CGImage ? CGImageCreateWithImageInRect(source.CGImage, crop) : NULL;
        source = ref ? [UIImage imageWithCGImage:ref] : nil;
        if (ref) CGImageRelease(ref);
    }
    self.blurred = source.CGImage ? CLDReportBlur(source) : nil;
    return self.blurred;
}

- (void)renderImageInRect:(CGRect)imageRect {
    if (CGRectIsEmpty(imageRect)) return;
    CGRect region = [self visibleRegion];
    CGRect full = CLDReportFullImageRect(region, imageRect);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, imageRect);
    [self.image drawInRect:full];
    UIImage *blur = nil;
    for (CLDReportEdit *edit in self.edits) {
        if (edit.tool != CLDReportBlurTool) continue;
        CGRect area = CGRectIntersection(CLDReportMapRegion(edit.rect, full), imageRect);
        if (CGRectIsEmpty(area)) continue;
        if (!blur) blur = [self blurForRegion:region];
        if (!blur) continue;
        CGContextSaveGState(ctx);
        CGContextClipToRect(ctx, area);
        [blur drawInRect:imageRect];
        CGContextRestoreGState(ctx);
    }
    CGContextSetBlendMode(ctx, kCGBlendModeCopy);
    CGContextSetRGBFillColor(ctx, 0, 0, 0, 1);
    for (CLDReportEdit *edit in self.edits)
        if (edit.tool == CLDReportCover || (edit.tool == CLDReportBlurTool && !blur))
            CGContextFillRect(ctx, CGRectIntegral(CLDReportMapRegion(edit.rect, full)));
    CGContextRestoreGState(ctx);
}

- (void)drawRect:(__unused CGRect)dirty {
    CGRect imageRect = [self imageRect];
    [self renderImageInRect:imageRect];
    if (!self.trackingMask || CGRectIsEmpty(self.draft)) return;
    CGRect outline = CLDReportMapRegion(self.draft, imageRect);
    UIColor *marker = self.tool == CLDReportCrop ? [UIColor colorWithWhite:1 alpha:0.12] :
        [CLDTheme.shared.accentBright colorWithAlphaComponent:0.45];
    [marker setFill];
    UIRectFillUsingBlendMode(outline, kCGBlendModeNormal);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(context, UIColor.whiteColor.CGColor);
    CGContextStrokeRectWithWidth(context, outline, 2);
}

- (void)track:(UIPanGestureRecognizer *)gesture {
    CGRect imageRect = [self imageRect];
    if (CGRectIsEmpty(imageRect)) return;
    CGPoint point = [gesture locationInView:self];
    if (gesture.state == UIGestureRecognizerStateBegan) {
        CGPoint translation = [gesture translationInView:self];
        self.dragStart = CGPointMake(point.x - translation.x, point.y - translation.y);
        self.trackingMask = CGRectContainsPoint(imageRect, self.dragStart);
    }
    if (!self.trackingMask) return;
    CGRect box = CGRectMake(MIN(self.dragStart.x, point.x), MIN(self.dragStart.y, point.y),
                            fabs(point.x - self.dragStart.x), fabs(point.y - self.dragStart.y));
    CGRect clipped = CGRectIntersection(imageRect, box);
    self.draft = CGRectIsNull(clipped) ? CGRectZero :
        CGRectMake((clipped.origin.x - imageRect.origin.x) / imageRect.size.width,
                   (clipped.origin.y - imageRect.origin.y) / imageRect.size.height,
                   clipped.size.width / imageRect.size.width, clipped.size.height / imageRect.size.height);
    if (gesture.state == UIGestureRecognizerStateEnded) {
        if (!CGRectIsEmpty(clipped) && clipped.size.width >= 4 && clipped.size.height >= 4 && self.edits.count < kReportMaxEdits) {
            CGRect selection = CLDReportMapRegion(self.draft, [self visibleRegion]);
            if (self.tool == CLDReportCrop) selection = CLDReportAlignCrop(selection, self.image.size);
            if (!CGRectIsEmpty(selection) && (self.tool != CLDReportCrop || !CGRectEqualToRect(selection, [self visibleRegion]))) {
                CLDReportEdit *edit = [CLDReportEdit new];
                edit.rect = selection;
                edit.tool = self.tool;
                [self.edits addObject:edit];
                if (self.selectionChanged) self.selectionChanged();
            }
        }
        self.trackingMask = NO;
    } else if (gesture.state == UIGestureRecognizerStateCancelled || gesture.state == UIGestureRecognizerStateFailed) {
        self.trackingMask = NO;
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [self setNeedsDisplay];
}
@end

@interface CLDReportScreenshotEditor : UIViewController
@property(nonatomic, strong) UIImage *image;
@property(nonatomic, copy) void (^done)(UIImage *);
@end

@implementation CLDReportScreenshotEditor {
    CLDReportScreenshotCanvas *_canvas;
    UIControl *_undo;
    UIButton *_quickCover, *_redo;
    NSMutableArray<CLDReportEdit *> *_redoEdits;
    UILabel *_hint, *_status;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *theme = CLDTheme.shared;
    self.title = CLDLocalized(@"Screenshot editor", @"Редактор снимка", @"スクリーンショット編集");
    NSArray<UIControl *> *controls = nil;
    UILayoutGuide *content = CLDEditorChrome(self, self.title,
        @[CLDLocalized(@"Cancel", @"Отмена", @"キャンセル"), CLDLocalized(@"Undo", @"Отменить правку", @"取り消す"), CLDLocalized(@"Attach", @"Приложить", @"添付")], @[@"cancel", @"undo", @"attach"], &controls);
    _undo = controls[1];
    _redoEdits = [NSMutableArray array];
    _canvas = [CLDReportScreenshotCanvas new];
    _canvas.image = CLDReportResize(self.image, 2048);
    self.image = nil;
    _canvas.edits = [NSMutableArray array];
    _canvas.backgroundColor = theme.surface;
    _canvas.contentMode = UIViewContentModeRedraw;
    _canvas.layer.cornerRadius = 16;
    _canvas.layer.cornerCurve = kCACornerCurveContinuous;
    _canvas.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    _canvas.layer.borderColor = theme.hairline.CGColor;
    _canvas.clipsToBounds = YES;
    _canvas.isAccessibilityElement = YES;
    _canvas.accessibilityLabel = CLDLocalized(@"Report screenshot", @"Снимок для отчёта", @"レポート用の画像");
    _canvas.accessibilityCustomActions = @[[[UIAccessibilityCustomAction alloc]
        initWithName:CLDLocalized(@"Cover the entire screenshot", @"Закрыть весь снимок", @"画面全体を隠す") target:self selector:@selector(hideWholeImage)]];
    [_canvas addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:_canvas action:@selector(track:)]];
    __weak typeof(self) owner = self;
    _canvas.selectionChanged = ^{ [owner maskAdded]; };

    UISegmentedControl *mode = [[UISegmentedControl alloc] initWithItems:@[
        CLDLocalized(@"Cover", @"Залить", @"塗りつぶし"), CLDLocalized(@"Blur", @"Размыть", @"ぼかし"),
        CLDLocalized(@"Crop", @"Обрезать", @"切り抜き")]];
    mode.selectedSegmentIndex = CLDReportCover;
    mode.selectedSegmentTintColor = theme.accentBright;
    [mode setTitleTextAttributes:@{NSForegroundColorAttributeName: theme.bg} forState:UIControlStateSelected];
    [mode setTitleTextAttributes:@{NSForegroundColorAttributeName: theme.textPrimary} forState:UIControlStateNormal];
    [mode addTarget:self action:@selector(modeChanged:) forControlEvents:UIControlEventValueChanged];
    _hint = [UILabel new];
    _hint.textColor = theme.textPrimary;
    CLDSetPreviewFont(_hint, 0, NULL, 14, UIFontWeightRegular);
    _hint.numberOfLines = 0;

    UIButtonConfiguration *preset = UIButtonConfiguration.tintedButtonConfiguration;
    preset.baseForegroundColor = theme.accentBright;
    preset.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    preset.title = CLDLocalized(@"Quick cover", @"Быстрое скрытие", @"範囲を隠す");
    _quickCover = [UIButton buttonWithConfiguration:preset primaryAction:nil];
    _quickCover.showsMenuAsPrimaryAction = YES;
    _quickCover.menu = [UIMenu menuWithChildren:@[
        [UIAction actionWithTitle:CLDLocalized(@"Cover top", @"Скрыть верх", @"上部を隠す")
            image:[UIImage systemImageNamed:@"rectangle.topthird.inset.filled"] identifier:nil
            handler:^(__unused UIAction *action) { [owner coverEdge:NO]; }],
        [UIAction actionWithTitle:CLDLocalized(@"Cover bottom", @"Скрыть низ", @"下部を隠す")
            image:[UIImage systemImageNamed:@"rectangle.bottomthird.inset.filled"] identifier:nil
            handler:^(__unused UIAction *action) { [owner coverEdge:YES]; }],
        [UIAction actionWithTitle:CLDLocalized(@"Cover the entire screenshot", @"Закрыть весь снимок", @"画面全体を隠す")
            image:[UIImage systemImageNamed:@"rectangle.fill"] identifier:nil
            handler:^(__unused UIAction *action) { [owner hideWholeImage]; }]
    ]];

    UIButtonConfiguration *redo = UIButtonConfiguration.tintedButtonConfiguration;
    redo.baseForegroundColor = theme.textPrimary;
    redo.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    redo.title = CLDLocalized(@"Redo", @"Повторить", @"やり直す");
    _redo = [UIButton buttonWithConfiguration:redo primaryAction:nil];
    [_redo addTarget:self action:@selector(redo) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *quick = [[UIStackView alloc] initWithArrangedSubviews:@[_quickCover, _redo]];
    quick.distribution = UIStackViewDistributionFillEqually;
    quick.spacing = 8;

    _status = [UILabel new];
    _status.textColor = theme.textMuted;
    CLDSetPreviewFont(_status, 0, NULL, 12, UIFontWeightMedium);
    _status.adjustsFontSizeToFitWidth = YES;
    _status.minimumScaleFactor = 0.8;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_hint, mode, quick, _canvas, _status]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    [_hint setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    [_status setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    [_canvas setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisVertical];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [mode.heightAnchor constraintGreaterThanOrEqualToConstant:36],
        [quick.heightAnchor constraintGreaterThanOrEqualToConstant:44],
    ]];
    [self modeChanged:mode];
    [self selectionChanged];
}
- (void)selectionChanged {
    _undo.enabled = _canvas.edits.count > 0;
    _undo.alpha = _undo.enabled ? 1 : 0.55;
    _undo.accessibilityTraits = UIAccessibilityTraitButton | (_undo.enabled ? 0 : UIAccessibilityTraitNotEnabled);
    _redo.enabled = _redoEdits.count > 0;
    _quickCover.enabled = _canvas.edits.count < kReportMaxEdits;
    _status.text = [NSString stringWithFormat:CLDLocalized(@"Edits: %lu", @"Правок: %lu", @"編集：%lu 件"), (unsigned long)_canvas.edits.count];
    _canvas.accessibilityValue = _status.text;
}
- (void)modeChanged:(UISegmentedControl *)sender {
    _canvas.tool = (CLDReportTool)sender.selectedSegmentIndex;
    switch (_canvas.tool) {
        case CLDReportCrop:
            _hint.text = CLDLocalized(@"Drag around the part to keep.", @"Выдели часть снимка, которую хочешь оставить.", @"残す範囲をドラッグしてください。");
            break;
        case CLDReportBlurTool:
            _hint.text = CLDLocalized(@"Drag to soften details. Use Cover for private text.", @"Размой фон. Личные данные лучше закрыть заливкой.",
                                      @"背景をぼかせます。個人情報は塗りつぶしてください。");
            break;
        default:
            _hint.text = CLDLocalized(@"Drag over private details to cover them.", @"Проведи по личным данным, чтобы закрыть их.",
                                      @"個人情報を隠す範囲をドラッグしてください。");
            break;
    }
}
- (void)maskAdded {
    [_redoEdits removeAllObjects];
    [self selectionChanged];
}

- (BOOL)coverRect:(CGRect)area {
    if (_canvas.edits.count >= kReportMaxEdits) return NO;
    CLDReportEdit *edit = [CLDReportEdit new];
    edit.rect = CLDReportMapRegion(area, [_canvas visibleRegion]);
    edit.tool = CLDReportCover;
    [_canvas.edits addObject:edit];
    [_canvas setNeedsDisplay];
    [self maskAdded];
    return YES;
}

- (BOOL)hideWholeImage { return [self coverRect:CGRectMake(0, 0, 1, 1)]; }

- (void)coverEdge:(BOOL)bottom {
    CGRect region = [_canvas visibleRegion];
    BOOL portrait = region.size.height * _canvas.image.size.height >= region.size.width * _canvas.image.size.width;
    CGFloat fraction = portrait ? 0.10 : 0.06;
    [self coverRect:CGRectMake(0, bottom ? 1 - fraction : 0, 1, fraction)];
}

- (void)undo {
    CLDReportEdit *latest = _canvas.edits.lastObject;
    if (!latest) return;
    [_redoEdits addObject:latest];
    [_canvas.edits removeLastObject];
    [_canvas setNeedsDisplay];
    [self selectionChanged];
}

- (void)redo {
    CLDReportEdit *latest = _redoEdits.lastObject;
    if (!latest || _canvas.edits.count >= kReportMaxEdits) return;
    [_canvas.edits addObject:latest];
    [_redoEdits removeLastObject];
    [_canvas setNeedsDisplay];
    [self selectionChanged];
}

- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)accessibilityPerformEscape { [self cancel]; return YES; }
- (void)attach {
    CGRect region = [_canvas visibleRegion];
    CGRect area = CGRectMake(0, 0, round(_canvas.image.size.width * region.size.width),
                                  round(_canvas.image.size.height * region.size.height));
    if (CGRectIsEmpty(area)) return;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1;
    format.opaque = YES;
    UIImage *edited = [[[UIGraphicsImageRenderer alloc] initWithSize:area.size format:format]
        imageWithActions:^(__unused UIGraphicsImageRendererContext *context) { [self->_canvas renderImageInRect:area]; }];
    void (^done)(UIImage *) = self.done;
    [self dismissViewControllerAnimated:YES completion:^{ if (done) done(edited); }];
}
@end

void CLDEditReportScreenshot(UIViewController *host, UIImage *image, void (^done)(UIImage *)) {
    if (!host || !image || image.size.width <= 0 || image.size.height <= 0) return;
    CLDReportScreenshotEditor *editor = [CLDReportScreenshotEditor new];
    editor.image = image;
    editor.done = done;
    CLDPresentEditor(editor, host);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
