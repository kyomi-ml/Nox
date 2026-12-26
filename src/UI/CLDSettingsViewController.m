// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import <CoreImage/CoreImage.h>
#import "CLDFiles.h"
#import "CLDSettingsViewController.h"
#import "CLDColorPicker.h"
#import "CLDLoc.h"
#import "CLDSettingsSearch.h"
#import "CLDVersion.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDTheme.h"
#import "CLDGlassTabLens.h"
#import "CLDAccentBackdrop.h"
#import "CLDAvatarHook.h"
#import "CLDProfileWardrobe.h"
#import "CLDProfileBannerPreview.h"
#import "Features/Links/CLDShareLinkCleaner.h"
#import "CLDFontHook.h"
#import <CommonCrypto/CommonDigest.h>
#import "CLDAppearanceEditors.h"
#import "CLDSurfaceView.h"
#import "CLDRowView.h"
#import "CLDSheet.h"
#import "CLDControlSheets.h"
#import "CLDAdminViewController.h"
#import "CLDTileGrid.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#import "CLDRegistry.h"
#import "CLDNoxStyle.h"
#import "CLDRegionHook.h"
#import "CLDStreak.h"
#import "CLDRuntimeScanner.h"
#import "CLDUpdate.h"
#import "CLDShapes.h"
#import "CLDDownloader.h"
#import "CLDDownloadHUD.h"
#import "CLDKyoTok.h"
#import "CLDServerConfig.h"
#import "CLDGlobalChatVC.h"
#import "CLDUISounds.h"
#import "CLDPickerHost.h"
#import "CLDReportScreenshot.h"
#import "CLDReleaseReport.h"
#import "CLDSharedThemes.h"
#import "CLDBadgeView.h"
#import "CLDSparkChip.h"
#import "CLDCatAsset.h"
#import "CLDPreviewArt.h"
#import "CLDPreviewAvatar.h"
#import "CLDProfileExtras.h"
#import <AVFoundation/AVFoundation.h>
#import <PhotosUI/PhotosUI.h>
#import <objc/runtime.h>
UIImage *CLDAvatarFramePreview(NSInteger kind);
NSString *CLDCrashReportText(NSUInteger maxFiles);
BOOL CLDStabilityEnabled(void);
void CLDSetStabilityEnabled(BOOL enabled);
BOOL CLDStreakClosed(void);
NSData *CLDEmojiFixSpacing(NSData *font);
NSDictionary *CLDSocialMe(NSString *uid);
UIImage *CLDLiftSubject(UIImage *img);
NSDictionary *CLDSocialRec(NSString *uid);
NSArray<NSString *> *CLDSocialRecUIDs(void);
void CLDSocialPublishMe(NSDictionary *fields, void (^done)(BOOL ok, NSString *msg));
BOOL CLDSocialNeedsVerify(void);
NSString *CLDVerifyToken(NSString *uid);
BOOL CLDVerifyIsVerified(void);
void CLDVerifyProbe(void (^done)(BOOL available));
BOOL CLDVerifyAvailable(void);
void CLDVerifyPresent(UIViewController *from, void (^done)(BOOL verified));
void CLDVerifyPresentForAccount(UIViewController *from, BOOL renew, void (^done)(BOOL verified));
BOOL CLDSocialLastWasOtherDevice(void);
void CLDSocialRequestRebind(void (^done)(BOOL ok, NSString *msg));
void CLDSocialSetRec(NSString *uid, BOOL on, NSString *reason, void (^done)(BOOL ok, NSString *msg));
#import "CLDPhotoPicker.h"
void CLDShowBadgeOrder(UIViewController *host, NSArray<CLDBadgeDef *> *defs, void (^done)(NSArray<NSString *> *order));
NSURL *CLDEmojiDir(void);
NSURL *CLDEmojiFileFor(NSString *name);
BOOL CLDEmojiFileUsable(NSURL *url);
UIImage *CLDEmojiPreview(NSURL *url);
NSArray<NSString *> *CLDTopTabsKnown(void);
NSString *CLDTopTabTitle(NSString *identifier);
BOOL CLDTopTabHidden(NSString *identifier);
void CLDSetTopTabHidden(NSString *identifier, BOOL hidden);
UIView *CLDTopTabsPreview(void);
void CLDFeedStartFocus(void);
void CLDShowDiagnostics(UIViewController *host);
UIView *CLDTakoPreview(void);
NSString *CLDCommentBGSet(NSURL *src);
NSArray<NSString *> *CLDSponsorIDs(void);
BOOL CLDSponsorSpeechPossible(NSArray<NSString *> *phrases);
NSString *CLDSponsorName(NSString *sid);
void CLDShowFlagsEditor(UIViewController *from);
BOOL CLDSafariExtensionInstalled(void);
void CLDWithInstalledBundleIdentity(dispatch_block_t operation);
NSString *CLDSocialTransferCode(void);
BOOL CLDSocialAdoptCode(NSString *code);
void CLDShowSafariGuide(UIViewController *from);
BOOL CLDLockIsSet(void);
void CLDLockSet(NSString *password, NSString *codeWord);
void CLDLockPrompt(void (^unlocked)(void));
NSString *CLDMoodName(NSInteger v);
void CLDMoodPick(UIViewController *from);
void CLDMoodSearch(UIViewController *from);
UIView *CLDMotionFXPreview(NSInteger kind);
void CLDChatFolderManage(UIViewController *host);
void CLDBeatPreview(void);
UIImage *CLDEmojiSystemPreview(void);
BOOL CLDFontIsCBDT(NSData *font);
NSData *CLDConvertCBDTToSbix(NSData *font);
void CLDOfflineApply(long long n);
void CLDDeleteAllReposts(UIViewController *host);
#import <CoreText/CoreText.h>
#import <objc/message.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString * const kFlagDownloads  = @"feature.downloads";
static NSString * const kFlagHideAds    = @"feature.hideAds";
static NSString * const kFlagOLED       = @"feature.oledShift";
static NSString * const kFlagGlobalFont = @"feature.globalFont";
static NSString * const kFlagAvatarShape = @"feature.avatarShape";

static UIImage *CLDGradSwatch(uint32_t a, uint32_t b) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(26, 26)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGContextAddEllipseInRect(c, CGRectMake(1, 1, 24, 24));
        CGContextClip(c);
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        NSArray *cols = @[ (id)[CLDTheme colorFromHex:a].CGColor, (id)[CLDTheme colorFromHex:b].CGColor ];
        CGGradientRef g = CGGradientCreateWithColors(sp, (__bridge CFArrayRef)cols, NULL);
        CGContextDrawLinearGradient(c, g, CGPointMake(0, 0), CGPointMake(26, 26), 0);
        CGGradientRelease(g); CGColorSpaceRelease(sp);
    }];
}

static const NSInteger kGrantedPage = 25;

BOOL CLDDeviceHas120Hz(void);
@interface CLDSettingsViewController () <UIDocumentPickerDelegate, UIColorPickerViewControllerDelegate, PHPickerViewControllerDelegate, UIGestureRecognizerDelegate, UIScrollViewDelegate>
@property (nonatomic) BOOL telegramBusy;
@property (nonatomic, copy) NSString *pickingColorKey;
@property (nonatomic, strong) UIColor *pickedColor;
@property (nonatomic, copy) NSArray<NSString *> *pickingBadge;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) CAGradientLayer *glow;
@property (nonatomic, strong) UISearchTextField *search;
@property (nonatomic, copy) NSString *page;
@property (nonatomic, copy) NSString *subpage;
@property (nonatomic, strong) UIButton *floatBack;
@property (nonatomic, strong) CLDBadgeDef *gradBadge;
@property (nonatomic) BOOL badgeCatalogOwnedOnly;
@property (nonatomic, copy) NSString *gradFirst;
@end

static const NSInteger kSectionTag = 0x5EC7;
static NSString *CLDFold(NSString *s);

typedef NS_ENUM(NSInteger, CLDControlTab) {
    CLDControlTabDeck,
    CLDControlTabSections,
    CLDControlTabCommunity,
};

static BOOL CLDMenuMotionEnabled(void) {
    return !CLDTheme.shared.reduceMotion;
}

static NSArray<NSString *> *CLDControlTabs(void) {
    return @[CLDLocalized(@"Controls", @"Пульт", @"コントロール"),
             CLDLocalized(@"Sections", @"Разделы", @"設定一覧"),
             CLDL(@"Сообщество")];
}

static NSString *const CLDTrackControlID = @"setting:feature.seekWave";
static NSString *const CLDPartyControlID = @"action:Сообщество|Совместный просмотр";
static NSString *const CLDReleaseControlID = @"action:release-check";

static NSArray<NSString *> *CLDTrackOptions(void) {
    return @[CLDLocalized(@"Flowing wave", @"Бегущая волна", @"流れる波"),
             CLDLocalized(@"Still wave", @"Статичная волна", @"静かな波"),
             CLDLocalized(@"Jade line", @"Нефритовая линия", @"翡翠の線")];
}

@interface CLDMenuTile : UIControl
@property (nonatomic, copy) NSString *section;
@property (nonatomic, strong) UIView *card;
@end
void CLDTelegramSetHidden(BOOL hidden, void (^done)(BOOL ok, NSString *msg));

@implementation CLDMenuTile
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    if (!CLDMenuMotionEnabled()) {
        self.transform = CGAffineTransformIdentity;
        self.alpha = h ? 0.8 : 1;
        return;
    }
    self.alpha = 1;
    [UIView animateWithDuration:h ? 0.12 : 0.35 delay:0 usingSpringWithDamping:0.7 initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ self.transform = h ? CGAffineTransformMakeScale(0.96, 0.96) : CGAffineTransformIdentity; }
                     completion:nil];
}
@end

@interface CLDDeckCover : UIView
@end
@implementation CLDDeckCover
+ (Class)layerClass { return CAGradientLayer.class; }
@end

// A single accessible target. The indicator mirrors the underlying setting and never receives its own tap.
@interface CLDControlButton : CLDMenuTile
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic) NSUInteger slot;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UIImageView *arrow;
@property (nonatomic, strong) UILabel *name;
@property (nonatomic, strong) UILabel *caption;
@property (nonatomic, strong) UIView *track;
@property (nonatomic, strong) UIView *knob;
@property (nonatomic, strong) CAGradientLayer *fill;
@property (nonatomic, strong) CAShapeLayer *waves;
@property (nonatomic) BOOL editingDeck;
- (void)paintSwitch:(BOOL)toggle on:(BOOL)on;
@end

@implementation CLDControlButton
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        CLDTheme *t = CLDTheme.shared;
        self.isAccessibilityElement = YES;
        self.layer.cornerRadius = 20;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.borderWidth = 1;
        self.clipsToBounds = YES;
        _fill = [CAGradientLayer layer];
        _fill.startPoint = CGPointZero;
        _fill.endPoint = CGPointMake(1, .7);
        [self.layer addSublayer:_fill];
        _waves = [CAShapeLayer layer];
        _waves.fillColor = nil;
        _waves.lineWidth = .75;
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (NSInteger n = 0; n < 16; n++) {
            [path moveToPoint:CGPointMake(5 * n - 4, 76)];
            [path addCurveToPoint:CGPointMake(54 + 3*n, 40 + 2*n)
                    controlPoint1:CGPointMake(14 + 3*n, 27 + 2*n)
                    controlPoint2:CGPointMake(38 + 3*n, 66 + 1.5*n)];
            [path addCurveToPoint:CGPointMake(112, 2 + 3.5*n)
                    controlPoint1:CGPointMake(70 + 3*n, 14 + 2.5*n)
                    controlPoint2:CGPointMake(67 + 3.5*n, -2 + 2*n)];
        }
        _waves.path = path.CGPath;
        [self.layer addSublayer:_waves];
        _icon = [UIImageView new];
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        _arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.right"]];
        _arrow.contentMode = UIViewContentModeScaleAspectFit;
        _track = [UIView new];
        _track.layer.cornerRadius = 11;
        _knob = [UIView new];
        _knob.layer.cornerRadius = 8;
        [_track addSubview:_knob];
        _name = [UILabel new];
        _name.font = [t bodyFontOfSize:17 weight:UIFontWeightSemibold];
        _name.numberOfLines = 2;
        _name.adjustsFontSizeToFitWidth = YES;
        _name.minimumScaleFactor = 0.79;
        _caption = [UILabel new];
        _caption.font = [t bodyFontOfSize:12.5 weight:UIFontWeightMedium];
        _caption.adjustsFontSizeToFitWidth = YES;
        _caption.minimumScaleFactor = 0.85;
        for (UIView *part in @[_icon, _arrow, _name, _caption, _track]) {
            part.userInteractionEnabled = NO;
            [self addSubview:part];
        }
        NSInteger tileSize = [CLDSettings.shared integerForKey:@"ui.tileSize"];
        _caption.hidden = tileSize == 1;
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:tileSize == 1 ? 84 : tileSize == 2 ? 144 : 110].active = YES;
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds), h = CGRectGetHeight(self.bounds);
    CGFloat pad = w < 160 ? 12 : 15;
    CLDTheme *theme = CLDTheme.shared;
    UIColor *tint = self.selected ? [theme.accentBright colorWithAlphaComponent:.20] :
                                  [theme.surface2 colorWithAlphaComponent:.36];
    _fill.hidden = CLDApplyGlassBackdrop(self, self.bounds, 20, tint) != nil;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _fill.frame = self.bounds;
    _waves.frame = CGRectMake(w - 105, h - 70, 105, 70);
    [CATransaction commit];
    _icon.frame = CGRectMake(pad, 15, 24, 24);
    CGFloat side = self.editingDeck ? 21 : 16;
    _arrow.frame = CGRectMake(w - pad - side, 16, side, side);
    _track.frame = CGRectMake(w - pad - 36, 16, 36, 22);
    _knob.frame = CGRectMake(self.selected ? 17 : 3, 3, 16, 16);
    CGFloat available = MAX(1, w - pad * 2);
    CGFloat captionHeight = _caption.hidden ? 0 : ceil(_caption.font.lineHeight);
    _caption.frame = CGRectMake(pad, h - 14 - captionHeight, available, captionHeight);
    CGFloat baseline = CGRectGetMinY(_caption.frame) - 2;
    CGFloat titleHeight = MIN(MAX(1, baseline - 41), ceil([_name sizeThatFits:CGSizeMake(available, CGFLOAT_MAX)].height));
    _name.frame = CGRectMake(pad, baseline - titleHeight, available, titleHeight);
}
- (CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric, _caption.hidden ? 90 : MAX(110, 56 + ceil(_caption.font.lineHeight + 2 * _name.font.lineHeight)));
}
- (void)paintSwitch:(BOOL)toggle on:(BOOL)on {
    CLDTheme *t = CLDTheme.shared;
    BOOL active = toggle && on;
    self.selected = active;
    _track.hidden = !toggle || _editingDeck;
    _arrow.hidden = !self.identifier.length || (toggle && !_editingDeck);
    if (_editingDeck) _arrow.image = [UIImage systemImageNamed:@"minus.circle.fill"];
    _arrow.tintColor = _editingDeck ? t.accentBright : t.textMuted;
    UIColor *a = active ? t.surface2 : t.surface;
    UIColor *b = active ? t.surface : t.bg;
    _fill.colors = @[(id)a.CGColor, (id)b.CGColor];
    _waves.hidden = !active;
    _waves.strokeColor = [t.accentBright colorWithAlphaComponent:.22].CGColor;
    self.layer.borderColor = (active ? [t.accentBright colorWithAlphaComponent:.56] : t.hairline).CGColor;
    _name.textColor = t.textPrimary;
    _icon.tintColor = t.accentBright;
    _caption.textColor = t.textMuted;
    _track.backgroundColor = active ? t.accentBright : [t.textMuted colorWithAlphaComponent:0.38];
    _knob.backgroundColor = active ? [CLDTheme foregroundForFill:t.accentBright] : t.textPrimary;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    self.accessibilityValue = toggle && !_editingDeck ? (active ? CLDL(@"включено") : CLDL(@"выключено")) : nil;
    [self setNeedsLayout];
}
@end

static UIView *CLDPlank(CGFloat angle) {
    UIView *p = [UIView new];
    p.userInteractionEnabled = NO;
    p.translatesAutoresizingMaskIntoConstraints = NO;
    CAGradientLayer *g = [CAGradientLayer layer];
    g.colors = @[(id)[CLDTheme colorFromHex:0xB07A45].CGColor, (id)[CLDTheme colorFromHex:0x8A5A2E].CGColor];
    g.startPoint = CGPointMake(0, 0); g.endPoint = CGPointMake(0, 1);
    g.cornerRadius = 5;
    g.borderWidth = 1;
    g.borderColor = [CLDTheme colorFromHex:0x5E3B1C].CGColor;
    g.name = @"wood";
    [p.layer addSublayer:g];
    for (int i = 0; i < 2; i++) {
        CALayer *line = [CALayer layer];
        line.backgroundColor = [CLDTheme colorFromHex:0x6E4724 alpha:0.45].CGColor;
        line.name = i ? @"grain1" : @"grain0";
        [p.layer addSublayer:line];
    }
    for (int i = 0; i < 2; i++) {
        CALayer *n = [CALayer layer];
        n.backgroundColor = [CLDTheme colorFromHex:0xD8D8DC].CGColor;
        n.borderColor = [CLDTheme colorFromHex:0x6B6B70].CGColor;
        n.borderWidth = 1;
        n.cornerRadius = 3;
        n.name = i ? @"nail1" : @"nail0";
        [p.layer addSublayer:n];
    }
    p.transform = CGAffineTransformMakeRotation(angle);
    p.layer.shadowColor = UIColor.blackColor.CGColor;
    p.layer.shadowOpacity = 0.35;
    p.layer.shadowRadius = 3;
    p.layer.shadowOffset = CGSizeMake(0, 2);
    return p;
}

@interface CLDPatternBand : UIView
@property (nonatomic) NSInteger pattern;
@end

@implementation CLDPatternBand
- (void)drawRect:(CGRect)dirtyRect {
    (void)dirtyRect;
    CGRect bounds = self.bounds;
    UIBezierPath *path = [UIBezierPath bezierPath];
    if (self.pattern == 1) {
        for (NSInteger row = 0; row * 10 < CGRectGetHeight(bounds) + 10; row++) {
            for (CGFloat x = (row % 2) * 13; x < CGRectGetWidth(bounds) + 13; x += 26) {
                for (CGFloat radius = 4; radius <= 12; radius += 4) {
                    CGPoint center = CGPointMake(x, 10 * row + 8);
                    [path moveToPoint:CGPointMake(x - radius, center.y)];
                    [path addArcWithCenter:center radius:radius startAngle:M_PI endAngle:2 * M_PI clockwise:YES];
                }
            }
        }
    } else {
        for (NSInteger row = -1; row * 18 < CGRectGetHeight(bounds) + 18; row++) {
            for (CGFloat x = (row % 2) * 12; x < CGRectGetWidth(bounds) + 24; x += 24) {
                CGPoint hub = CGPointMake(x, 18 * row + 9);
                for (NSInteger spoke = 0; spoke < 6; spoke++) {
                    CGFloat angle = spoke * M_PI / 3;
                    CGFloat nextAngle = (spoke + 1) * M_PI / 3;
                    CGPoint tip = CGPointMake(hub.x + 12 * cos(angle), hub.y + 12 * sin(angle));
                    CGPoint nextTip = CGPointMake(hub.x + 12 * cos(nextAngle), hub.y + 12 * sin(nextAngle));
                    CGPoint notch = CGPointMake(hub.x + 6 * cos(angle + M_PI / 6), hub.y + 6 * sin(angle + M_PI / 6));
                    [path moveToPoint:hub];
                    [path addLineToPoint:tip];
                    [path addLineToPoint:notch];
                    [path addLineToPoint:nextTip];
                }
            }
        }
    }
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (!context) return;
    CGContextAddPath(context, path.CGPath);
    CGContextSetLineWidth(context, 0.72);
    CGContextReplacePathWithStrokedPath(context);
    CGContextClip(context);
    UIColor *accent = CLDTheme.shared.accentBright;
    NSArray *stops = @[(id)[accent colorWithAlphaComponent:0.015].CGColor, (id)[accent colorWithAlphaComponent:0.26].CGColor];
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGGradientRef palette = CGGradientCreateWithColors(space, (__bridge CFArrayRef)stops, NULL);
    CGContextDrawLinearGradient(context, palette, CGPointZero, CGPointMake(CGRectGetWidth(bounds), 0), 0);
    CGGradientRelease(palette);
    CGColorSpaceRelease(space);
}
@end

static CLDPatternBand *CLDMakePatternBand(void) {
    NSInteger pattern = [CLDSettings.shared integerForKey:@"ui.pattern"];
    if (pattern < 1 || pattern > 2) return nil;
    CLDPatternBand *band = [CLDPatternBand new];
    band.pattern = pattern;
    band.backgroundColor = UIColor.clearColor;
    band.contentMode = UIViewContentModeRedraw;
    band.userInteractionEnabled = NO;
    band.accessibilityElementsHidden = YES;
    band.translatesAutoresizingMaskIntoConstraints = NO;
    return band;
}

@interface CLDPlankHost : UIView
@end
@implementation CLDPlankHost
- (void)layoutSubviews {
    [super layoutSubviews];
    for (UIView *p in self.subviews) {
        CGRect b = p.bounds;
        for (CALayer *l in p.layer.sublayers) {
            if ([l.name isEqualToString:@"wood"]) l.frame = b;
            else if ([l.name isEqualToString:@"grain0"]) l.frame = CGRectMake(10, b.size.height * 0.35, b.size.width - 20, 1);
            else if ([l.name isEqualToString:@"grain1"]) l.frame = CGRectMake(18, b.size.height * 0.68, b.size.width - 40, 1);
            else if ([l.name isEqualToString:@"nail0"]) l.frame = CGRectMake(8, b.size.height / 2 - 3, 6, 6);
            else if ([l.name isEqualToString:@"nail1"]) l.frame = CGRectMake(b.size.width - 14, b.size.height / 2 - 3, 6, 6);
        }
    }
}
@end



@interface CLDTimeWheel : UIViewController
@property (nonatomic, copy) void (^done)(void);
@property (nonatomic, strong) UIDatePicker *picker;
@property (nonatomic, strong) UISwitch *any;
+ (void)showFrom:(UIViewController *)from done:(void (^)(void))done;
@end

@implementation CLDTimeWheel
+ (void)showFrom:(UIViewController *)from done:(void (^)(void))done {
    CLDTimeWheel *w = [CLDTimeWheel new];
    w.done = done;
    w.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sp = w.sheetPresentationController;
        sp.detents = @[UISheetPresentationControllerDetent.mediumDetent];
        sp.prefersGrabberVisible = YES;
        sp.preferredCornerRadius = 28;
    }
    [from presentViewController:w animated:YES completion:nil];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *t = CLDTheme.shared;
    CLDStreak *st = CLDStreak.shared;
    self.view.backgroundColor = t.surface ?: UIColor.systemBackgroundColor;
    UILabel *title = [UILabel new];
    title.text = CLDL(@"Время продления");
    title.font = [t displayFontOfSize:22 weight:UIFontWeightBold];
    title.textColor = t.textPrimary;
    UILabel *anyL = [UILabel new];
    anyL.text = CLDL(@"Любое время — сразу, как серия ждёт сообщения");
    anyL.numberOfLines = 2;
    anyL.font = [t bodyFontOfSize:15 weight:UIFontWeightMedium];
    anyL.textColor = t.textPrimary;
    self.any = [UISwitch new];
    self.any.onTintColor = t.accentBright;
    self.any.on = st.anyTime;
    [self.any addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    self.picker = [UIDatePicker new];
    self.picker.datePickerMode = UIDatePickerModeTime;
    self.picker.preferredDatePickerStyle = UIDatePickerStyleWheels;
    self.picker.locale = [NSLocale localeWithLocaleIdentifier:CLDLang()];
    self.picker.minuteInterval = 5;
    NSDateComponents *c = [NSDateComponents new];
    c.hour = st.scheduledHour; c.minute = st.scheduledMinute;
    self.picker.date = [[NSCalendar currentCalendar] dateFromComponents:c] ?: NSDate.date;
    self.picker.tintColor = t.accentBright;
    UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem];
    [ok setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
    ok.titleLabel.font = [t bodyFontOfSize:17 weight:UIFontWeightSemibold];
    [ok setTitleColor:t.controlOnFg ?: UIColor.whiteColor forState:UIControlStateNormal];
    ok.backgroundColor = t.controlOn ?: t.accentBright;
    ok.layer.cornerRadius = 24;
    ok.layer.cornerCurve = kCACornerCurveContinuous;
    [ok addTarget:self action:@selector(okTapped) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[title, anyL, self.any, self.picker, ok]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; }
    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:g.topAnchor constant:22],
        [title.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22],
        [anyL.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:14],
        [anyL.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22],
        [anyL.trailingAnchor constraintEqualToAnchor:self.any.leadingAnchor constant:-12],
        [self.any.centerYAnchor constraintEqualToAnchor:anyL.centerYAnchor],
        [self.any.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-22],
        [self.picker.topAnchor constraintEqualToAnchor:anyL.bottomAnchor constant:6],
        [self.picker.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [ok.topAnchor constraintGreaterThanOrEqualToAnchor:self.picker.bottomAnchor constant:6],
        [ok.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-14],
        [ok.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22],
        [ok.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-22],
        [ok.heightAnchor constraintEqualToConstant:50],
    ]];
    [self anyChanged];
}
- (void)anyChanged {
    [UIView animateWithDuration:0.25 animations:^{ self.picker.alpha = self.any.on ? 0.3 : 1; }];
    self.picker.userInteractionEnabled = !self.any.on;
    [[UISelectionFeedbackGenerator new] selectionChanged];
}
- (void)okTapped {
    CLDStreak *st = CLDStreak.shared;
    NSDateComponents *c = [[NSCalendar currentCalendar] components:NSCalendarUnitHour | NSCalendarUnitMinute fromDate:self.picker.date];
    if (!self.any.on) [st setScheduledHour:c.hour minute:c.minute];
    st.anyTime = self.any.on;
    void (^d)(void) = self.done;
    [self dismissViewControllerAnimated:YES completion:^{ if (d) d(); }];
}
@end

static CGFloat CLDScreenCornerRadius(void) {
    CGFloat r = -1;
    @try { id v = [UIScreen.mainScreen valueForKey:@"_displayCornerRadius"]; if ([v respondsToSelector:@selector(doubleValue)]) r = [v doubleValue]; }
    @catch (__unused NSException *e) {}
    if (r >= 0) return r;
    UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
    return w.safeAreaInsets.bottom > 0 ? 39 : 0;
}

@implementation CLDSettingsViewController {
    BOOL _didAnimateEntrance;
    BOOL _askedVerify;
    CFTimeInterval _entranceAt;
    BOOL _rebuildPending;
    NSMutableArray<NSString *> *_tiles;
    NSMutableDictionary<NSString *, CLDRowView *> *_pinRows;
    NSMutableDictionary<NSString *, NSString *> *_pinSections;
    NSMutableDictionary<NSString *, NSString *> *_legacyPinKeys;
    CLDControlTab _controlTab;
    UIStackView *_controlBar;
    NSLayoutConstraint *_controlBarHeight;
    UIView *_controlBarGlass;
    CLDGlassTabLens *_controlLens;
    UIPanGestureRecognizer *_controlLensDrag;
    BOOL _animateControlLens;
    UIStackView *_headingSlot;
    NSLayoutConstraint *_headingHeight;
    UILabel *_editHint;
    UIBarButtonItem *_defaultLeftItem;
    BOOL _editingDeck;
    NSArray<CLDControlButton *> *_deckButtons;
    UIView *_dragPreview;
    __weak CLDControlButton *_dragSource;
    __weak CLDControlButton *_dragDestination;
    CGPoint _dragOffset;
    NSMutableArray<CLDRowView *> *_searchRows;
    BOOL _noxAppearancePending;
    UIStackView *_searchList;
    NSArray<CLDRowView *> *_videoActions;
    NSArray<CLDRowView *> *_communityActions;
    BOOL _wasSearching;
    BOOL _animateRebuilds;
    BOOL _checkingForUpdate;
    BOOL _pickingSettings;
    BOOL _pickingEmoji;
    CLDTileGrid *_grid;
    UILabel *_searchStatus;
    NSMapTable<CLDRowView *, NSString *> *_searchIndex;
    NSMapTable<CLDRowView *, NSString *> *_searchPaths;
    UIBarButtonItem *_rightBeforeEditing;
    BOOL _menuPressAdded;
    BOOL _iconChangePending;
    NSOperationQueue *_sizeQueue;
    UIButton *_activityButton;
    UIButton *_cancelActivity;
    NSLayoutConstraint *_activityHeight;
    UIProgressView *_activityProgress;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(releaseChanged:) name:@"CLDReleaseChanged" object:nil];
    if (!self.page) [CLDTileGrid resetEditing];
    self.view.layer.name = @"cld.settings";
    self.title = self.page ? @"" : @"Nox";
    self.navigationController.view.backgroundColor = CLDTheme.shared.bg;
    __weak typeof(self) wself = self;
    objc_setAssociatedObject(self, @selector(viewDidLoad), [CLDSocialMe([CLDRegistry.shared currentUID]) description] ?: @"", OBJC_ASSOCIATION_COPY_NONATOMIC);
    [NSNotificationCenter.defaultCenter addObserverForName:@"CLDSocialChanged" object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) {
        typeof(self) me = wself;
        if (!me || !me.view.window) return;
        NSString *sig = [CLDSocialMe([CLDRegistry.shared currentUID]) description] ?: @"";
        if ([sig isEqualToString:objc_getAssociatedObject(me, @selector(viewDidLoad)) ?: @""]) return;
        objc_setAssociatedObject(me, @selector(viewDidLoad), sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
        [me rebuildAfterEntrance];
    }];

    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.leftBarButtonItem =
            [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                          target:self action:@selector(cldClose)];
    }

    self.glow = [CAGradientLayer layer];
    self.glow.startPoint = CGPointMake(0.5, 0);
    self.glow.endPoint = CGPointMake(0.5, 0.55);
    [self.view.layer addSublayer:self.glow];

    self.search = [UISearchTextField new];
    self.search.placeholder = CLDL(@"Поиск по настройкам");
    self.search.translatesAutoresizingMaskIntoConstraints = NO;
    self.search.returnKeyType = UIReturnKeySearch;
    self.search.borderStyle = UITextBorderStyleNone;
    self.search.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.search.autocorrectionType = UITextAutocorrectionTypeNo;
    self.search.clearButtonMode = UITextFieldViewModeWhileEditing;
    [self.search addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged];
    [self.search addTarget:self action:@selector(searchDone) forControlEvents:UIControlEventEditingDidEndOnExit];
    [self.view addSubview:self.search];
    self.search.hidden = self.page != nil;

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.scroll.delegate = self;
    self.scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.scroll];

    NSLayoutYAxisAnchor *bottom = self.view.safeAreaLayoutGuide.bottomAnchor;
    NSLayoutYAxisAnchor *top = self.view.safeAreaLayoutGuide.topAnchor;
    if (!self.page) {
        _defaultLeftItem = self.navigationItem.leftBarButtonItem;
        // Reserve the same trailing space as the leading close/back button.
        UIBarButtonItem *space = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFixedSpace target:nil action:nil];
        space.width = 44;
        self.navigationItem.rightBarButtonItems = @[space];
        _headingSlot = [UIStackView new];
        _headingSlot.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:_headingSlot];
        _headingHeight = [_headingSlot.heightAnchor constraintEqualToConstant:61];
        _editHint = [UILabel new];
        _editHint.translatesAutoresizingMaskIntoConstraints = NO;
        _editHint.numberOfLines = 2;
        _editHint.adjustsFontSizeToFitWidth = YES;
        _editHint.minimumScaleFactor = .85;
        _editHint.hidden = YES;
        [self.view addSubview:_editHint];
        [NSLayoutConstraint activateConstraints:@[
            [_headingSlot.topAnchor constraintEqualToAnchor:top],
            [_headingSlot.leadingAnchor constraintEqualToAnchor:self.search.leadingAnchor],
            [_headingSlot.trailingAnchor constraintEqualToAnchor:self.search.trailingAnchor],
            _headingHeight,
            [_editHint.topAnchor constraintEqualToAnchor:self.search.topAnchor],
            [_editHint.leadingAnchor constraintEqualToAnchor:self.search.leadingAnchor],
            [_editHint.trailingAnchor constraintEqualToAnchor:self.search.trailingAnchor],
            [_editHint.bottomAnchor constraintEqualToAnchor:self.search.bottomAnchor],
        ]];
        top = _headingSlot.bottomAnchor;
        _controlBar = [UIStackView new];
        _controlBar.translatesAutoresizingMaskIntoConstraints = NO;
        _controlBar.distribution = UIStackViewDistributionFillEqually;
        _controlBar.spacing = 0;
        _controlBar.layoutMargins = UIEdgeInsetsMake(5, 5, 5, 5);
        _controlBar.layoutMarginsRelativeArrangement = YES;
        _controlBar.layer.cornerRadius = 25;
        _controlBar.layer.cornerCurve = kCACornerCurveContinuous;
        _controlBar.layer.borderWidth = 1;
        _controlLensDrag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragControlLens:)];
        _controlLensDrag.maximumNumberOfTouches = 1;
        _controlLensDrag.enabled = NO;
        [_controlBar addGestureRecognizer:_controlLensDrag];
        [self.view addSubview:_controlBar];
        _controlBarGlass = [UIView new];
        _controlBarGlass.userInteractionEnabled = NO;
        _controlBarGlass.accessibilityElementsHidden = YES;
        _controlBarGlass.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view insertSubview:_controlBarGlass belowSubview:_controlBar];
        _controlBarHeight = [_controlBar.heightAnchor constraintEqualToConstant:67];
        [NSLayoutConstraint activateConstraints:@[
            [_controlBarGlass.leadingAnchor constraintEqualToAnchor:_controlBar.leadingAnchor],
            [_controlBarGlass.trailingAnchor constraintEqualToAnchor:_controlBar.trailingAnchor],
            [_controlBarGlass.topAnchor constraintEqualToAnchor:_controlBar.topAnchor],
            [_controlBarGlass.bottomAnchor constraintEqualToAnchor:_controlBar.bottomAnchor],
            [_controlBar.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:15],
            [_controlBar.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-15],
            [_controlBar.bottomAnchor constraintEqualToAnchor:bottom constant:-2],
            _controlBarHeight,
        ]];
        [self installActivityStrip];
        bottom = _activityButton.topAnchor;
    }

    self.stack = [[UIStackView alloc] init];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = 24;
    self.stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.stack];

    UILayoutGuide *cg = self.scroll.contentLayoutGuide, *fg = self.scroll.frameLayoutGuide;
    NSLayoutConstraint *restingBottom = [self.scroll.bottomAnchor constraintEqualToAnchor:bottom constant:self.page ? 0 : -6];
    restingBottom.priority = UILayoutPriorityRequired - 1;
    [NSLayoutConstraint activateConstraints:@[
        [self.search.topAnchor constraintEqualToAnchor:top],
        [self.search.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:19],
        [self.search.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-19],
        [self.search.heightAnchor constraintEqualToConstant:self.page ? 0 : 44],
        [self.scroll.topAnchor constraintEqualToAnchor:self.page ? self.view.safeAreaLayoutGuide.topAnchor : self.search.bottomAnchor constant:self.page ? 0 : 6],
        restingBottom,
        [self.scroll.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],

        [self.stack.topAnchor constraintEqualToAnchor:cg.topAnchor constant:self.page ? 18 : 11],
        [self.stack.bottomAnchor constraintEqualToAnchor:cg.bottomAnchor constant:self.page ? -40 : -16],
        [self.stack.leadingAnchor constraintEqualToAnchor:fg.leadingAnchor constant:self.page ? 16 : 19],
        [self.stack.trailingAnchor constraintEqualToAnchor:fg.trailingAnchor constant:self.page ? -16 : -19],
    ]];

    [self rebuild];
    [self applyChrome];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingsLanguageChanged:)
                                               name:CLDLanguageDidChangeNotification object:nil];
}

- (void)settingsLanguageChanged:(__unused NSNotification *)note {
    if (!self.viewIfLoaded.window || self.navigationController.topViewController != self) return;
    [self rebuild];
    [self applyChrome];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.glow.frame = self.view.bounds;
    [self layoutControlLens];
    [self scrollViewDidScroll:self.scroll];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (scrollView != self.scroll || !self.page) return;
    UIView *header = self.stack.arrangedSubviews.firstObject;
    BOOL compact = header && CLDTheme.shared.design != CLDDesignMaterial &&
        CGRectGetMaxY([header convertRect:header.bounds toView:scrollView]) < CGRectGetMinY(scrollView.bounds) + 12;
    NSString *title = compact ? (self.subpage ? CLDL(self.subpage) : [self tileNameFor:self.page]) : @"";
    if (![self.title isEqualToString:title]) self.title = title;
}

- (void)rebuildAfterEntrance {
    if (!CLDMenuMotionEnabled()) {
        [self rebuild];
        return;
    }
    CFTimeInterval left = _didAnimateEntrance ? 0.9 - (CACurrentMediaTime() - _entranceAt) : 0.9;
    if (left <= 0) { [self rebuild]; return; }
    if (_rebuildPending) return;
    _rebuildPending = YES;
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(left * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        typeof(self) me = ws;
        if (!me) return;
        me->_rebuildPending = NO;
        if (me.view.window) [me rebuild];
    });
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (_didAnimateEntrance) {
        if (!self.isMovingToParentViewController) { [self applyChrome]; [self rebuild]; }
        return;
    }
    if (!CLDMenuMotionEnabled() || CLDTheme.shared.design == CLDDesignGlass) return;
    for (UIView *v in self.stack.arrangedSubviews) {
        v.alpha = 0;
        v.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(0, 26), 0.94, 0.94);
    }
    UIView *nv = self.navigationController.view;
    if (self.navigationController.viewControllers.firstObject == self && self.navigationController.isBeingPresented) {
        nv.alpha = 0;
        nv.transform = CGAffineTransformMakeScale(0.86, 0.86);
        CGFloat screenR = CLDScreenCornerRadius();
        nv.layer.cornerRadius = screenR;
        nv.layer.cornerCurve = kCACornerCurveContinuous;
        nv.layer.masksToBounds = YES;
        CABasicAnimation *corner = [CABasicAnimation animationWithKeyPath:@"cornerRadius"];
        corner.fromValue = @(MAX(screenR, 34));
        corner.toValue = @(screenR);
        corner.duration = 0.32;
        corner.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [nv.layer addAnimation:corner forKey:@"cld.corner"];
        [UIView animateWithDuration:0.55 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0.5 options:0 animations:^{
            nv.alpha = 1;
            nv.transform = CGAffineTransformIdentity;
        } completion:^(__unused BOOL f) { nv.layer.cornerRadius = 0; nv.layer.masksToBounds = NO; }];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self cancelDeckDrag];
    if (_grid.editing) [_grid setEditing:NO animated:NO];
    else if (!self.page && [CLDTileGrid editingNow]) [CLDTileGrid resetEditing];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self layoutControlLens];
    if ([self.page isEqualToString:@"Мои бейджи"] && !_askedVerify && !CLDVerifyIsVerified() && [CLDRegistry.shared currentUID]) {
        _askedVerify = YES;
        __weak typeof(self) ws = self;
        CLDVerifyProbe(^(BOOL available) {
            CLDSettingsViewController *s = ws;
            if (!available || !s.view.window || s.presentedViewController) return;
            CLDVerifyPresent(s, ^(__unused BOOL v) { [ws rebuild]; });
        });
    }
    if (_didAnimateEntrance) return;
    _didAnimateEntrance = YES;
    _entranceAt = CACurrentMediaTime();
    if (!CLDMenuMotionEnabled() || CLDTheme.shared.design == CLDDesignGlass) {
        for (UIView *v in self.stack.arrangedSubviews) { v.alpha = 1; v.transform = CGAffineTransformIdentity; }
        _animateRebuilds = YES;
        return;
    }
    [self.stack.arrangedSubviews enumerateObjectsUsingBlock:^(UIView *v, NSUInteger i, __unused BOOL *stop) {
        [UIView animateWithDuration:0.5 delay:MIN(i * 0.04, 0.5)
             usingSpringWithDamping:0.86 initialSpringVelocity:0.3
                            options:UIViewAnimationOptionCurveEaseOut animations:^{
            v.alpha = 1;
            v.transform = CGAffineTransformIdentity;
        } completion:nil];
    }];
    _animateRebuilds = YES;
}

static NSArray<NSString *> *CLDDownloadChoices(NSString *key) {
    if ([key isEqualToString:@"download.res"]) return @[CLDL(@"Максимальное"), @"1080p", @"720p", @"540p"];
    if ([key isEqualToString:@"download.fps"]) return @[CLDL(@"Как в видео"), CLDL(@"60 кадров, если есть"), CLDL(@"30 кадров")];
    return @[CLDL(@"Максимальный"), CLDL(@"Средний"), CLDL(@"Экономный")];
}
__attribute__((unused)) static NSString *CLDDownloadChoiceName(NSString *key, NSInteger i) {
    NSArray *c = CLDDownloadChoices(key);
    return c[(NSUInteger)MAX(0, MIN((NSInteger)c.count - 1, i))];
}

#pragma mark - Naming

static const CLDAccent kAccentOrder[] = { CLDAccentBeni, CLDAccentGreen, CLDAccentPurple, CLDAccentBlue, CLDAccentAmber, CLDAccentCloud, CLDAccentGraphite, CLDAccentSakura, CLDAccentCustom };
static NSInteger CLDAccentRow(CLDAccent a) {
    for (NSInteger i = 0; i < (NSInteger)(sizeof kAccentOrder / sizeof kAccentOrder[0]); i++) if (kAccentOrder[i] == a) return i;
    return -1;
}
- (NSArray<NSString *> *)accentNames {
    return @[CLDLocalized(@"Beni", @"Бэни", @"紅"), CLDL(@"Зелёный"), CLDL(@"Лаванда OLED"), CLDL(@"Синий"), CLDL(@"Янтарный"), CLDL(@"Облако"), CLDL(@"Графит"), CLDL(@"Сакура (KyoTok)"), CLDL(@"Свой цвет…")];
}
- (NSArray<UIColor *> *)accentSwatches {
    UIColor *custom = [self colorForKey:@"accent.custom"] ?: [CLDTheme colorFromHex:0xFFFFFF];
    return @[[CLDTheme colorFromHex:0xE65269], [CLDTheme colorFromHex:0x47A76A], [CLDTheme colorFromHex:0xC4A7FF], [CLDTheme colorFromHex:0xA9D7F0],
             [CLDTheme colorFromHex:0xE8CE9A], [CLDTheme colorFromHex:0x6F9FF4], [CLDTheme colorFromHex:0x5E6168],
             [CLDTheme colorFromHex:0xFF7EB6], custom];
}
- (UIColor *)colorForKey:(NSString *)key {
    id v = [CLDSettings.shared objectForKey:key];
    unsigned hex = 0;
    if (![v isKindOfClass:NSString.class] || [(NSString *)v length] != 6 || ![[NSScanner scannerWithString:v] scanHexInt:&hex]) return nil;
    return [CLDTheme colorFromHex:hex];
}
- (NSArray<NSString *> *)borderColorNames { return @[CLDL(@"Чёрный"), CLDL(@"Белый"), CLDL(@"Акцент"), CLDL(@"Свой цвет…")]; }
- (NSString *)borderColorName {
    NSString *h = [CLDSettings.shared objectForKey:@"avatar.borderColor"];
    if (![h isKindOfClass:NSString.class] || [h isEqualToString:@"000000"]) return @"Чёрный";
    if ([h isEqualToString:@"FFFFFF"]) return @"Белый";
    return CLDL(@"Свой");
}

- (void)pickColorForKey:(NSString *)key title:(NSString *)title {
    self.pickingColorKey = key;
    self.pickedColor = nil;
    __weak typeof(self) ws = self;
    [CLDColorPicker showWithTitle:title initial:[self colorForKey:key] ?: CLDTheme.shared.accentBright onPick:^(UIColor *c) {
        typeof(self) me = ws;
        if (!me) return;
        me.pickedColor = nil;
        [me savePickedColor:c];
    } onCancel:^{ ws.pickingColorKey = nil; }];
}
- (void)systemPickColorForKey:(NSString *)key title:(NSString *)title {
    UIColorPickerViewController *p = [UIColorPickerViewController new];
    p.delegate = self;
    p.title = title;
    p.supportsAlpha = NO;
    p.selectedColor = [self colorForKey:key] ?: CLDTheme.shared.accentBright;
    self.pickingColorKey = key;
    self.pickedColor = nil;
    [self presentWhenFree:p tries:0];
    p.presentationController.delegate = (id<UIAdaptivePresentationControllerDelegate>)self;
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)pc {
    if ([pc.presentedViewController isKindOfClass:UIColorPickerViewController.class])
        [self colorPickerViewControllerDidFinish:(UIColorPickerViewController *)pc.presentedViewController];
}
- (void)colorPickerViewController:(UIColorPickerViewController *)vc didSelectColor:(UIColor *)color continuously:(BOOL)continuously API_AVAILABLE(ios(15.0)) {
    if (!continuously) self.pickedColor = color;
}
static NSString *CLDHexOfColor(UIColor *c) {
    if (!c) return nil;
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorRef m = srgb ? CGColorCreateCopyByMatchingToColorSpace(srgb, kCGRenderingIntentDefault, c.CGColor, NULL) : NULL;
    if (srgb) CGColorSpaceRelease(srgb);
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (m) {
        const CGFloat *p = CGColorGetComponents(m);
        size_t n = CGColorGetNumberOfComponents(m);
        r = p[0]; g = n >= 3 ? p[1] : p[0]; b = n >= 3 ? p[2] : p[0];
        CGColorRelease(m);
    } else if (![c getRed:&r green:&g blue:&b alpha:&a]) return nil;
    return [NSString stringWithFormat:@"%02lX%02lX%02lX", lround(MIN(MAX(r, 0), 1) * 255), lround(MIN(MAX(g, 0), 1) * 255), lround(MIN(MAX(b, 0), 1) * 255)];
}

- (void)presentWhenFree:(UIViewController *)vc tries:(int)n {
    [CLDPickerHost present:vc from:self];
}
- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)vc {
    [self savePickedColor:self.pickedColor ?: vc.selectedColor];
}
- (void)savePickedColor:(UIColor *)picked {
    NSString *key = self.pickingColorKey;
    self.pickingColorKey = nil;
    NSString *hex = key ? CLDHexOfColor(picked) : nil;
    self.pickedColor = nil;
    if (!hex) return;
    if ([key isEqualToString:@"_ownerGrad"]) {
        if (!self.gradFirst) {
            self.gradFirst = [@"#" stringByAppendingString:hex];
            __weak typeof(self) ws = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [ws pickColorForKey:@"_ownerGrad" title:CLDL(@"Второй цвет градиента")];
            });
            return;
        }
        NSArray *grad = @[self.gradFirst, [@"#" stringByAppendingString:hex]];
        self.gradFirst = nil;
        __weak typeof(self) ws = self;
        CLDSocialPublishMe(@{@"ownerGrad": grad}, ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
        return;
    }
    if ([key isEqualToString:@"_badgeGrad"] && self.gradBadge) {
        if (!self.gradFirst) {
            self.gradFirst = [@"#" stringByAppendingString:hex];
            __weak typeof(self) ws = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [ws pickColorForKey:@"_badgeGrad" title:CLDL(@"Второй цвет градиента")];
            });
            return;
        }
        CLDBadgeDef *d = self.gradBadge;
        NSArray *grad = @[self.gradFirst, [@"#" stringByAppendingString:hex]];
        self.gradBadge = nil; self.gradFirst = nil;
        __weak typeof(self) ws = self;
        CLDSocialPublishMe(@{@"custom": @{d.bid: @{@"title": d.title ?: @"", @"desc": d.desc ?: @"", @"grad": grad}}},
                           ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
        return;
    }
    [CLDSettings.shared setObject:hex forKey:key];
    if ([key isEqualToString:@"accent.custom"]) {
        CLDResetAccentMode();
        CLDSettings.shared.accent = CLDAccentCustom;
    }
    [CLDSettings.shared flush];
    CLDLog(@"colour %@ = %@", key, hex);
    [self rebuild];
    [self applyChrome];
}
- (NSArray<NSString *> *)fontFamilyNames {
    NSMutableArray *a = [@[CLDL(@"Системный"), CLDL(@"Скруглённый"), CLDL(@"С засечками"), CLDL(@"Моноширинный")] mutableCopy];
    NSString *custom = [self customFontName];
    if (custom) {
        [a addObject:[CLDL(@"Свой: ") stringByAppendingString:CLDFontDisplayName(custom)]];
    }
    return a;
}
- (NSArray<NSString *> *)avatarShapeNames { return @[CLDL(@"Круг"), CLDL(@"Сквиркл"), CLDL(@"Печенье"), CLDL(@"Соты"), CLDL(@"Скруглённый квадрат"), CLDL(@"Цветок"), CLDL(@"Сердце"), CLDL(@"Звезда"), CLDL(@"Клевер"), CLDL(@"Ромб")]; }

- (NSString *)modeName   { return CLDSettings.shared.mode == CLDModeBlur ? @"Liquid Glass" : @"Material You"; }
- (NSString *)accentName { return CLDMultiAccentEnabled() ? CLDAccentModeTitle() : [self nameIn:[self accentNames] at:CLDAccentRow(CLDSettings.shared.accent)]; }
- (NSString *)nameIn:(NSArray<NSString *> *)names at:(NSInteger)i {
    return (i >= 0 && i < (NSInteger)names.count) ? names[i] : names.firstObject;
}
- (NSInteger)fontScalePct {
    NSInteger pct = [CLDSettings.shared integerForKey:@"font.scalePct"];
    return (pct < 50 || pct > 200) ? 100 : pct;
}
- (NSInteger)oledLevel {
    NSInteger i = [CLDSettings.shared integerForKey:@"oled.intensity"];
    return (i < 1 || i > 4) ? 2 : i;
}
void CLDShowScrollAnimPicker(UIViewController *host, NSInteger mode, void (^onPick)(NSInteger));
NSString *CLDScrollAnimName(NSInteger mode);
- (NSArray<NSString *> *)avatarSideNames { return @[CLDL(@"Как в TikTok"), CLDL(@"Слева"), CLDL(@"Справа")]; }
- (NSInteger)avatarSide {
    NSInteger i = [CLDSettings.shared integerForKey:@"profile.avatarSide"];
    return i >= 0 && i <= 2 ? i : 0;
}
- (NSArray<NSString *> *)typingDeleteNames {
    return @[CLDLocalized(@"Reverse animation", @"Обратная анимация", @"逆再生"),
             CLDLocalized(@"Jade dust", @"Нефритовая пыль", @"翡翠の粒"),
             CLDLocalized(@"No animation", @"Без анимации", @"アニメーションなし")];
}
- (NSInteger)typingDeleteMode {
    id v = [CLDSettings.shared objectForKey:@"typing.delete"];
    NSInteger mode = [v isKindOfClass:NSNumber.class] ? [v integerValue] : 1;
    return mode >= 0 && mode <= 2 ? mode : 1;
}
- (NSArray<NSString *> *)typingNames {
    return @[CLDL(@"Выкл"), CLDL(@"Подъём снизу"), CLDL(@"Размытие"), CLDL(@"Пружина"), CLDL(@"Падение"), CLDL(@"Вращение"),
             CLDL(@"Печатная машинка"), CLDLocalized(@"Soft fade", @"Мягкое появление", @"やわらかいフェード")];
}
- (float)typingSpeed {
    id stored = [CLDSettings.shared objectForKey:@"typing.speed"];
    float speed = [stored isKindOfClass:NSNumber.class] ? [stored floatValue] : 1.0f;
    return isfinite(speed) ? MIN(2.0f, MAX(0.5f, speed)) : 1.0f;
}

- (NSString *)customFontName {
    id n = [CLDSettings.shared objectForKey:@"font.custom"];
    return ([n isKindOfClass:NSString.class] && [(NSString *)n length]) ? n : nil;
}
- (NSString *)regionName {
    return CLDRegionNameAt((int)[CLDSettings.shared integerForKey:@"region.index"]);
}

#pragma mark - Build

- (UIView *)sectionLabel:(NSString *)text {
    CLDTheme *t = CLDTheme.shared;
    UIView *wrap = [UIView new];
    wrap.tag = kSectionTag;
    wrap.accessibilityLabel = text;
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = [t bodyFontOfSize:13.5 weight:UIFontWeightSemibold];
    l.textColor = t.textMuted;
    if (t.design == CLDDesignNothing) {
        l.text = text.uppercaseString;
        l.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightMedium];
        l.attributedText = [[NSAttributedString alloc] initWithString:text.uppercaseString attributes:@{
            NSKernAttributeName: @1.4, NSFontAttributeName: l.font, NSForegroundColorAttributeName: t.textMuted }];
    }
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:l];
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:6],
        [l.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [l.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
    ]];
    return wrap;
}

- (void)releaseChanged:(__unused NSNotification *)note {
    if (self.isViewLoaded && self.view.window) [self rebuild];
}

- (void)openPublicRelease {
    [UIApplication.sharedApplication openURL:[NSURL URLWithString:KYOTOK_RELEASE_PAGE] options:@{} completionHandler:nil];
}

- (void)checkPublicRelease {
    if (_checkingForUpdate) return;
    _checkingForUpdate = YES;
    __weak typeof(self) weakSelf = self;
    CLDCheckForUpdate(^(BOOL success, NSString *available) {
        typeof(self) page = weakSelf;
        if (!page) return;
        page->_checkingForUpdate = NO;
        if (!page.viewIfLoaded.window) return;
        NSString *done = CLDLocalized(@"Done", @"Готово", @"完了");
        NSString *installed = [NSString stringWithFormat:CLDLocalized(@"Installed %@", @"Установлена %@", @"インストール済み %@"), CLDCurrentReleaseLabel()];
        if (!success || !available) {
            NSString *title = success ? CLDLocalized(@"No newer public build", @"Более новой публичной сборки нет", @"新しい一般公開ビルドはありません")
                                      : CLDLocalized(@"Could not check for updates", @"Не удалось проверить обновления", @"アップデートを確認できませんでした");
            [CLDSheet showActionsFrom:page title:title subtitle:installed actions:@[done]
                              symbols:@[success ? @"checkmark" : @"wifi.slash"] destructive:-1 onPick:^(__unused NSInteger index) {}];
            return;
        }
        NSString *title = [NSString stringWithFormat:CLDLocalized(@"Build %@ is available", @"Доступна сборка %@", @"ビルド %@ が利用できます"), available];
        NSString *catalog = CLDLocalized(@"Open IPA catalog", @"Открыть каталог IPA", @"IPA一覧を開く");
        [CLDSheet showActionsFrom:page title:title subtitle:installed actions:@[catalog, done]
                          symbols:@[@"arrow.down.circle", @"checkmark"] destructive:-1 onPick:^(NSInteger index) {
            if (index == 0) [weakSelf openPublicRelease];
        }];
    });
}

static BOOL CLDQAArchiveMatches(const char *archive, const char *sha256) {
    if (!archive || !sha256) return NO;
    FILE *file = fopen(archive, "rb");
    if (!file) return NO;

    CC_SHA256_CTX context;
    BOOL valid = CC_SHA256_Init(&context) == 1;
    unsigned char chunk[64 * 1024];
    size_t count;
    while (valid && (count = fread(chunk, 1, sizeof(chunk), file)) > 0) {
        valid = CC_SHA256_Update(&context, chunk, (CC_LONG)count) == 1;
    }
    valid = valid && !ferror(file);
    fclose(file);
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    if (!valid || CC_SHA256_Final(digest, &context) != 1) return NO;

    const char hex[] = "0123456789abcdef";
    char actual[2 * CC_SHA256_DIGEST_LENGTH + 1] = {0};
    for (size_t i = 0; i < sizeof(digest); i++) {
        actual[2 * i] = hex[digest[i] >> 4];
        actual[2 * i + 1] = hex[digest[i] & 15];
    }
    return strcmp(actual, sha256) == 0;
}

- (NSString *)qaErrorForStatus:(NSInteger)status {
    return status == 403 ? CLDL(@"Приглашение или доступ к тестовой группе недействительны")
                         : CLDL(@"Сервер не ответил. Проверь интернет и попробуй снова.");
}

- (void)qaDownload:(NSDictionary *)release {
    NSString *idString = release[@"releaseId"];
    NSString *version = release[@"version"];
    NSString *expectedDigest = release[@"sha256"];
    NSNumber *size = [release[@"size"] isKindOfClass:NSNumber.class] ? release[@"size"] : nil;
    unsigned long long expectedBytes = size.unsignedLongLongValue;
    if (![idString isKindOfClass:NSString.class] || ![version isKindOfClass:NSString.class] ||
        !expectedBytes || size.longLongValue < 0 ||
        [idString rangeOfString:@"^cc-[1-9][0-9]{0,8}$" options:NSRegularExpressionSearch].location == NSNotFound ||
        [version rangeOfString:@"^[0-9]+\\.[0-9]+\\.[0-9]+$" options:NSRegularExpressionSearch].location == NSNotFound) return;
    NSString *verificationError = CLDLocalized(@"Test build failed verification", @"Тестовая сборка не прошла проверку",
                                               @"テストビルドを検証できませんでした");
    if (![expectedDigest isKindOfClass:NSString.class] || expectedDigest.length != 64 ||
        [expectedDigest rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location == NSNotFound) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:verificationError];
        return;
    }
    NSString *uid = CLDRegistry.shared.currentUID;
    NSString *proof = CLDVerifyToken(uid);
    if (!uid.length || !proof.length) return;
    NSString *archive = [NSString stringWithFormat:@"KyoTok_%@_%@.ipa", version, idString];
    NSURL *url = [NSURL URLWithString:CLDServerURL([@"/release/qa/download/" stringByAppendingString:idString])];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:60];
    [request setValue:uid forHTTPHeaderField:@"x-kyotok-uid"];
    [request setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
    CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
    [hud setTitle:CLDL(@"Загрузка тестовой сборки") subtitle:archive];
    __weak typeof(self) ws = self;
    [[NSURLSession.sharedSession downloadTaskWithRequest:request completionHandler:^(NSURL *temporary, NSURLResponse *response, NSError *error) {
        NSInteger http = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSURL *saved = nil;
        NSFileManager *manager = NSFileManager.defaultManager;
        NSDictionary *attributes = temporary ? [manager attributesOfItemAtPath:temporary.path error:nil] : nil;
        BOOL received = !error && http == 200 && temporary;
        BOOL verified = received && [attributes[NSFileSize] unsignedLongLongValue] == expectedBytes &&
            CLDQAArchiveMatches(temporary.fileSystemRepresentation, expectedDigest.UTF8String);
        if (verified) {
            NSURL *destination = [CLDFilesDir(@"qa") URLByAppendingPathComponent:archive];
            if ([manager fileExistsAtPath:destination.path]) {
                if ([manager replaceItemAtURL:destination withItemAtURL:temporary backupItemName:nil
                                       options:NSFileManagerItemReplacementUsingNewMetadataOnly resultingItemURL:nil error:nil]) saved = destination;
            } else if ([manager moveItemAtURL:temporary toURL:destination error:nil]) saved = destination;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!saved) {
                [hud failWithTitle:received && !verified ? verificationError : [ws qaErrorForStatus:http == 404 ? 403 : http]];
                return;
            }
            [hud finishWithTitle:CLDL(@"Тестовая сборка загружена") subtitle:archive];
            if (!ws.view.window) return;
            UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[saved] applicationActivities:nil];
            [CLDPickerHost present:sheet from:ws];
        });
    }] resume];
}

- (void)qaChecklistFor:(NSDictionary *)release checks:(NSArray *)checklist {
    NSDictionary *names = @{@"install":CLDL(@"Установка IPA"), @"launch":CLDL(@"Запуск TikTok"),
                           @"telegram":CLDL(@"Вход через Telegram"), @"feed":CLDL(@"Проверка ленты"),
                           @"party":@"Watch Party", @"report":CLDL(@"Отчёт для разработчика")};
    NSDictionary *progress = [release[@"checks"] isKindOfClass:NSDictionary.class] ? release[@"checks"] : @{};
    NSMutableArray *keys = [NSMutableArray array], *titles = [NSMutableArray array], *states = [NSMutableArray array];
    for (id key in checklist) if ([key isKindOfClass:NSString.class] && names[key]) {
        [keys addObject:key];
        [titles addObject:names[key]];
        [states addObject:@([progress[key] isKindOfClass:NSNumber.class] && [progress[key] boolValue])];
    }
    if (!keys.count) return;
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDL(@"Проверки тестовой сборки") subtitle:release[@"releaseId"]
                           items:titles states:states doneTitle:CLDL(@"Сохранить") onDone:^(NSArray<NSNumber *> *values) {
        if (values.count != keys.count) return;
        NSDictionary *results = [NSDictionary dictionaryWithObjects:values forKeys:keys];
        CLDProfileRequest(@"/release/qa", @{@"action":@"check", @"releaseId":release[@"releaseId"], @"checks":results},
            ^(NSInteger status, __unused NSDictionary *payload) {
                CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
                if (status == 200) [hud finishWithTitle:CLDL(@"Проверки сохранены") subtitle:nil];
                else [hud failWithTitle:[ws qaErrorForStatus:status]];
            });
    }];
}

- (void)qaShowRelease:(NSDictionary *)release checklist:(NSArray *)checklist {
    NSString *title = [NSString stringWithFormat:@"Nox %@ · %@", release[@"version"], release[@"releaseId"]];
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:title subtitle:release[@"group"]
                       actions:@[CLDL(@"Скачать тестовую IPA"), CLDL(@"Проверки тестовой сборки")]
                       symbols:@[@"square.and.arrow.down", @"checklist"] destructive:-1 onPick:^(NSInteger index) {
        if (index == 0) [ws qaDownload:release];
        if (index == 1) [ws qaChecklistFor:release checks:checklist];
    }];
}

- (void)qaRedeemInvite {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Ввести приглашение") placeholder:CLDL(@"Личный код тестировщика") text:nil onDone:^(NSString *code) {
        NSString *clean = [code stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!clean.length) return;
        CLDProfileRequest(@"/release/qa", @{@"action":@"join", @"code":clean}, ^(NSInteger status, NSDictionary *data) {
            NSDictionary *release = [data[@"release"] isKindOfClass:NSDictionary.class] ? data[@"release"] : nil;
            NSArray *checklist = [data[@"checklist"] isKindOfClass:NSArray.class] ? data[@"checklist"] : @[];
            if ((status == 200 || status == 201) && release) [ws qaShowRelease:release checklist:checklist];
            else [[CLDDownloadHUD showInKeyWindow] failWithTitle:[ws qaErrorForStatus:status]];
        });
    }];
}

- (void)showTestGroups {
    if (!CLDRegistry.shared.currentUID.length) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Войдите в аккаунт TikTok")];
        return;
    }
    __weak typeof(self) ws = self;
    CLDVerifyPresent(self, ^(BOOL verified) {
        if (!verified) return;
        CLDProfileRequest(@"/release/qa", @{@"action":@"status"}, ^(NSInteger status, NSDictionary *data) {
            if (status != 200) {
                [[CLDDownloadHUD showInKeyWindow] failWithTitle:[ws qaErrorForStatus:status]];
                return;
            }
            NSArray *releases = [data[@"releases"] isKindOfClass:NSArray.class] ? data[@"releases"] : @[];
            NSArray *checklist = [data[@"checklist"] isKindOfClass:NSArray.class] ? data[@"checklist"] : @[];
            NSMutableArray *entries = [NSMutableArray array], *titles = [NSMutableArray arrayWithObject:CLDL(@"Ввести приглашение")];
            NSMutableArray *symbols = [NSMutableArray arrayWithObject:@"key"];
            for (id release in releases) {
                if (![release isKindOfClass:NSDictionary.class] || ![release[@"releaseId"] isKindOfClass:NSString.class]) continue;
                NSDictionary *progress = [release[@"checks"] isKindOfClass:NSDictionary.class] ? release[@"checks"] : @{};
                NSUInteger passed = 0;
                for (id key in checklist) if ([key isKindOfClass:NSString.class] &&
                    [progress[key] isKindOfClass:NSNumber.class] && [progress[key] boolValue]) passed++;
                [entries addObject:release];
                [titles addObject:[NSString stringWithFormat:@"%@ · %@ · %lu/%lu", release[@"group"] ?: @"QA",
                                   release[@"releaseId"], (unsigned long)passed, (unsigned long)checklist.count]];
                [symbols addObject:@"checkmark.seal"];
            }
            [CLDSheet showActionsFrom:ws title:CLDL(@"Тестовые группы") subtitle:entries.count ? nil : CLDL(@"Тестовые сборки доступны по личному приглашению")
                               actions:titles symbols:symbols destructive:-1 onPick:^(NSInteger index) {
                if (index == 0) [ws qaRedeemInvite];
                else if (index > 0 && (NSUInteger)(index - 1) < entries.count) [ws qaShowRelease:entries[(NSUInteger)(index - 1)] checklist:checklist];
            }];
        });
    });
}

- (CLDRowView *)stabilityConsentRow {
    CLDRowView *row = [[CLDRowView alloc] initWithSymbol:@"waveform.path.ecg" title:CLDL(@"Анонимная статистика стабильности")
        subtitle:CLDL(@"Только запуски и вылеты по версиям KyoTok, TikTok и iOS. Без профиля и логов.") trailing:CLDTrailingToggle];
    row.on = CLDStabilityEnabled();
    row.onToggle = ^(BOOL on) { CLDSetStabilityEnabled(on); };
    return row;
}

static NSString *CLDCloudDate(id value) {
    if (![value isKindOfClass:NSString.class]) return CLDL(@"Дата неизвестна");
    NSISO8601DateFormatter *reader = [NSISO8601DateFormatter new];
    reader.formatOptions = NSISO8601DateFormatWithInternetDateTime | NSISO8601DateFormatWithFractionalSeconds;
    NSDate *date = [reader dateFromString:value];
    if (!date) {
        reader.formatOptions = NSISO8601DateFormatWithInternetDateTime;
        date = [reader dateFromString:value];
    }
    if (!date) return CLDL(@"Дата неизвестна");
    NSDateFormatter *display = [NSDateFormatter new];
    display.locale = [NSLocale localeWithLocaleIdentifier:CLDLang()];
    display.dateStyle = NSDateFormatterMediumStyle;
    display.timeStyle = NSDateFormatterShortStyle;
    return [display stringFromDate:date];
}

static NSString *CLDCloudGiftStatus(id raw) {
    if (![raw isKindOfClass:NSDictionary.class]) return nil;
    NSDictionary *status = raw;
    NSString *state = [status[@"state"] isKindOfClass:NSString.class] ? status[@"state"] : nil;
    NSString *summary = [state isEqualToString:@"syncing"] ? CLDL(@"Подарки обновляются") :
        [state isEqualToString:@"failed"] ? CLDL(@"Импорт подарков не завершился") :
        [state isEqualToString:@"ready"] ? CLDL(@"Подарки синхронизированы") : CLDL(@"Подарки ещё не импортированы");
    NSMutableArray *lines = [NSMutableArray arrayWithObjects:summary,
        [NSString stringWithFormat:CLDL(@"Подарков в профиле: %@"), status[@"count"] ?: @0], nil];
    if ([status[@"lastAttemptAt"] isKindOfClass:NSString.class])
        [lines addObject:[NSString stringWithFormat:CLDL(@"Последняя попытка: %@"), CLDCloudDate(status[@"lastAttemptAt"])]];
    if ([status[@"lastSuccessAt"] isKindOfClass:NSString.class] && ![status[@"lastSuccessAt"] isEqual:status[@"lastAttemptAt"]])
        [lines addObject:[NSString stringWithFormat:CLDL(@"Обновлено: %@"), CLDCloudDate(status[@"lastSuccessAt"])]];
    return [lines componentsJoinedByString:@"\n"];
}

static void CLDCloudBackupRequest(NSString *route, NSString *proof, NSDictionary *payload, void (^done)(NSInteger, NSDictionary *)) {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(route)]];
    request.timeoutInterval = 15;
    [request setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
    if (payload) {
        request.HTTPMethod = @"POST";
        [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        request.HTTPBody = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    }
    CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *response, __unused NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        id raw = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ done(status, [raw isKindOfClass:NSDictionary.class] ? raw : nil); });
    });
}

static NSString *CLDCloudBackupError(NSInteger status) {
    if (status == 422) return CLDL(@"Облачная копия повреждена");
    return status == 404 ? CLDL(@"Бэкап не найден") : CLDL(@"Не удалось загрузить облачную копию");
}

- (void)previewCloudBackup:(NSString *)route uid:(NSString *)uid proof:(NSString *)proof {
    __weak typeof(self) ws = self;
    CLDCloudBackupRequest(route, proof, nil, ^(NSInteger status, NSDictionary *result) {
        if (![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
        NSDictionary *settings = [result[@"settings"] isKindOfClass:NSDictionary.class] ? result[@"settings"] : nil;
        if (status != 200 || !settings.count) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDCloudBackupError(status)];
            return;
        }
        NSDictionary *changes = [CLDSettings.shared importableChanges:settings];
        if (!changes.count) {
            [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDL(@"Настройки совпадают") subtitle:nil];
            return;
        }
        NSDictionary *current = [CLDSettings.shared exportAll];
        NSMutableDictionary *names = [@{@"profile.bannerFit":CLDLocalized(@"Banner fit", @"Кадрирование баннера", @"バナーの表示範囲"),
            @"profile.bannerShade":CLDLocalized(@"Banner shading", @"Затемнение баннера", @"バナーの暗さ"),
            @"profile.avatarSide":CLDL(@"Сторона аватарки"), @"appearance.mediaAccent":CLDL(@"Адаптивный акцент"),
            @"fx.press":CLDL(@"Желейные кнопки")} mutableCopy];
        typeof(self) owner = ws;
        if (!owner) return;
        for (NSString *identifier in owner->_pinRows) {
            CLDRowView *row = owner->_pinRows[identifier];
            if ([identifier hasPrefix:@"setting:"] && row.titleText.length) names[[identifier substringFromIndex:8]] = row.titleText;
        }
        NSMutableDictionary *groups = [NSMutableDictionary dictionary];
        for (NSString *key in [changes.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)]) {
            NSString *group = [key componentsSeparatedByString:@"."].firstObject;
            if (!groups[group]) groups[group] = [NSMutableArray array];
            NSString *(^summary)(id) = ^NSString *(id v) {
                if (!v) return @"—";
                if ([v isKindOfClass:NSNumber.class]) {
                    if (CFGetTypeID((__bridge CFTypeRef)v) == CFBooleanGetTypeID()) return [v boolValue] ? CLDL(@"Включено") : CLDL(@"Выключено");
                    return [v stringValue];
                }
                // Do not display stored paths, free text or nested personal values.
                return CLDLocalized(@"Custom", @"Своё", @"カスタム");
            };
            [groups[group] addObject:[NSString stringWithFormat:@"%@  ·  %@ → %@", names[key] ?: key, summary(current[key]), summary(changes[key])]];
        }
        NSMutableString *message = [NSMutableString stringWithFormat:CLDL(@"Дата копии: %@\nИзменится настроек: %lu"), CLDCloudDate(result[@"at"]), (unsigned long)changes.count];
        NSDictionary *labels = @{@"profile":CLDL(@"Профиль"), @"download":CLDL(@"Загрузки"), @"privacy":CLDL(@"Приватность"),
            @"appearance":CLDL(@"Оформление"), @"theme":CLDL(@"Оформление"), @"feed":CLDL(@"Лента и видео")};
        for (NSString *group in [groups.allKeys sortedArrayUsingSelector:@selector(compare:)])
            [message appendFormat:@"\n\n%@ · %lu\n%@", labels[group] ?: group, (unsigned long)[groups[group] count], [groups[group] componentsJoinedByString:@"\n"]];
        [ws whenNoSheet:^{
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:CLDL(@"Предпросмотр восстановления") message:message preferredStyle:UIAlertControllerStyleAlert];
            [sheet addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
            [sheet addAction:[UIAlertAction actionWithTitle:CLDL(@"Восстановить из облака") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *item) {
                if (![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
                NSUInteger imported = [CLDSettings.shared restoreChanges:changes scope:uid];
                [[CLDDownloadHUD showInKeyWindow] finishWithTitle:[NSString stringWithFormat:CLDL(@"Восстановлено %lu настроек"), (unsigned long)imported] subtitle:nil];
                [ws rebuild]; [ws applyChrome];
            }]];
            [ws presentViewController:sheet animated:YES completion:nil];
        } tries:0];
    });
}

- (void)showCloudBackupHistory:(NSString *)uid proof:(NSString *)proof {
    NSString *latest = [NSString stringWithFormat:@"/account/backup/%@", uid];
    NSString *route = [latest stringByAppendingString:@"/history"];
    __weak typeof(self) ws = self;
    CLDCloudBackupRequest(route, proof, nil, ^(NSInteger status, NSDictionary *result) {
        if (![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
        if (status == 404) {
            [ws previewCloudBackup:latest uid:uid proof:proof];
            return;
        }
        NSArray *versions = [result[@"versions"] isKindOfClass:NSArray.class] ? result[@"versions"] : nil;
        if (status != 200 || !versions.count) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDCloudBackupError(status)];
            return;
        }
        NSMutableArray *labels = [NSMutableArray array], *revisions = [NSMutableArray array];
        for (NSDictionary *version in versions) {
            if (![version isKindOfClass:NSDictionary.class]) continue;
            NSString *identifier = [version[@"id"] isKindOfClass:NSString.class] ? version[@"id"] : nil;
            if (identifier.length != 32 || [identifier rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location != NSNotFound) continue;
            NSString *label = [NSString stringWithFormat:CLDL(@"%@ · настроек: %@"), CLDCloudDate(version[@"at"]), version[@"count"] ?: @0];
            [labels addObject:label];
            [revisions addObject:identifier];
        }
        if (!labels.count) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDCloudBackupError(422)];
            return;
        }
        [ws whenNoSheet:^{
            [CLDSheet showActionsFrom:ws title:CLDL(@"История облачных копий") subtitle:CLDL(@"Выбери копию для предпросмотра изменений.")
                              actions:labels symbols:nil destructive:-1 onPick:^(NSInteger index) {
                if (index < 0 || (NSUInteger)index >= revisions.count) return;
                [ws previewCloudBackup:[route stringByAppendingFormat:@"/%@", revisions[index]] uid:uid proof:proof];
            }];
        } tries:0];
    });
}

- (void)telegramIssue:(NSString *)message uid:(NSString *)uid renew:(BOOL)renew {
    __weak typeof(self) ws = self;
    [self whenNoSheet:^{
        if (![uid isEqual:CLDRegistry.shared.currentUID]) return;
        NSString *action = renew ? CLDLocalized(@"Verify account", @"Подтвердить аккаунт", @"アカウントを確認") :
            CLDLocalized(@"Check status", @"Проверить статус", @"状態を確認");
        [CLDSheet showConfirmFrom:ws title:CLDL(@"Telegram") message:message confirmTitle:action
                       cancelTitle:CLDL(@"Отмена") onConfirm:^{
            [ws whenNoSheet:^{
                if ([uid isEqual:CLDRegistry.shared.currentUID]) [ws checkTelegramRenewing:renew];
            } tries:0];
        }];
    } tries:0];
}

- (void)telegramRequest:(NSDictionary *)body uid:(NSString *)uid success:(void (^)(NSDictionary *))success {
    if (self.telegramBusy || !self.viewIfLoaded.window || !uid.length || ![uid isEqual:CLDRegistry.shared.currentUID]) return;
    self.telegramBusy = YES;
    CLDDownloadHUD *progress = [CLDDownloadHUD showInKeyWindow];
    [progress setTitle:CLDL(@"Telegram") subtitle:[body[@"action"] isEqual:@"status"] ?
        CLDLocalized(@"Checking link…", @"Проверяем привязку…", @"連携を確認中…") :
        CLDLocalized(@"Please wait…", @"Подожди немного…", @"お待ちください…")];
    __weak typeof(self) ws = self;
    CLDProfileRequest(@"/account/telegram", body, ^(NSInteger status, NSDictionary *j) {
        [progress hideForShareSheet];
        ws.telegramBusy = NO;
        if (!ws.viewIfLoaded.window || ![uid isEqual:CLDRegistry.shared.currentUID]) return;
        BOOL renew = status == 401 || (status == 403 && [j[@"error"] isEqual:@"verify_required"]);
        NSString *error = nil;
        if (renew) error = CLDLocalized(@"Please verify this TikTok account again to manage Telegram.",
            @"Чтобы управлять Telegram, подтверди этот аккаунт TikTok ещё раз.", @"Telegramを管理するにはTikTokアカウントを再確認してください。");
        else if (status == 429) error = CLDLocalized(@"Too many requests. Try again later.", @"Слишком много запросов. Попробуй позже.", @"しばらくしてからもう一度お試しください。");
        else if (status == 403) error = CLDLocalized(@"Access denied for this account.", @"Для этого аккаунта доступ закрыт.", @"このアカウントではアクセスできません。");
        else if ([j[@"error"] isEqual:@"bad_profile"]) error = CLDLocalized(@"Open your TikTok profile and try again.", @"Открой свой профиль TikTok и попробуй снова.", @"TikTokプロフィールを開いてからもう一度お試しください。");
        else if ([j[@"error"] isEqual:@"telegram_gifts_unavailable"]) error = CLDL(@"Импорт подарков не завершился");
        else if (status == 409) error = CLDL(@"Telegram уже привязан или аккаунт изменился");
        else if (status != 200) error = CLDL(@"Сервер не ответил. Проверь интернет и попробуй снова.");
        else if (!j || j[@"error"] ||
                 ([body[@"action"] isEqual:@"status"] && (![j[@"linked"] isKindOfClass:NSNumber.class] ||
                    (j[@"notifications"] && ![j[@"notifications"] isKindOfClass:NSNumber.class]))) ||
                 ([body[@"action"] isEqual:@"notifications"] && ![j[@"notifications"] isKindOfClass:NSNumber.class]) ||
                 ([body[@"action"] isEqual:@"unlink"] && ![j[@"linked"] isEqual:@NO]))
            error = CLDLocalized(@"Unexpected response. Check the link status again.", @"Не удалось прочитать ответ. Проверь статус привязки ещё раз.", @"連携状態をもう一度確認してください。");
        if (error) { [ws telegramIssue:error uid:uid renew:renew]; return; }
        [ws whenNoSheet:^{
            if ([uid isEqual:CLDRegistry.shared.currentUID]) success(j);
        } tries:0];
    });
}

- (void)telegramAction:(NSString *)action uid:(NSString *)uid {
    __weak typeof(self) ws = self;
    NSString *handle = CLDRegistry.shared.currentUsername ?: @"";
    [self telegramRequest:@{@"action": action, @"handle": handle} uid:uid success:^(NSDictionary *j) {
        if ([action isEqualToString:@"link"]) {
            NSURL *url = [j[@"url"] isKindOfClass:NSString.class] ? [NSURL URLWithString:j[@"url"]] : nil;
            NSString *failure = CLDLocalized(@"The Telegram link could not be opened. Check your connection and try again.",
                @"Не удалось открыть ссылку Telegram. Проверь соединение и попробуй снова.", @"Telegramのリンクを開けませんでした。接続を確認してもう一度お試しください。");
            if (![url.host.lowercaseString isEqual:@"t.me"] || ![url.scheme.lowercaseString isEqual:@"https"] ||
                url.user || url.password || url.port || url.path.length < 2 || ![url.query hasPrefix:@"start=link_"]) {
                [ws telegramIssue:failure uid:uid renew:NO];
                return;
            }
            [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL opened) {
                if (!opened) [ws telegramIssue:failure uid:uid renew:NO];
            }];
        } else {
            CLDProfileExtrasRefresh();
            [[CLDDownloadHUD showInKeyWindow] finishWithTitle:[action isEqualToString:@"unlink"] ? CLDL(@"Telegram отвязан") : CLDL(@"Подарки обновлены")
                        subtitle:CLDCloudGiftStatus(j[@"giftStatus"])];
            [ws rebuild];
        }
    }];
}

- (void)telegramNotificationSettings:(BOOL)enabled forUID:(NSString *)uid {
    if (!uid.length || ![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
    __weak typeof(self) ws = self;
    [self whenNoSheet:^{
        NSString *title = CLDLocalized(@"TikTok notifications", @"Уведомления TikTok", @"TikTokの通知");
        NSString *detail = CLDLocalized(@"The bot sends a notification count when KyoTok can read delivered alerts. Message previews stay on your iPhone.",
            @"Бот сообщает, сколько новых уведомлений доступно KyoTok. Текст уведомлений остаётся на iPhone.",
            @"KyoTokが取得できる新着通知の件数をボットが知らせます。通知本文はiPhoneに残ります。");
        NSArray *labels = @[CLDLocalized(@"Off", @"Выключено", @"オフ"), CLDLocalized(@"On", @"Включено", @"オン")];
        [CLDSheet showActionsFrom:ws title:title subtitle:detail
                          actions:labels symbols:enabled ? @[@"bell.slash", @"checkmark"] : @[@"checkmark", @"bell"]
                      destructive:-1 onPick:^(NSInteger index) {
            if (index < 0 || index > 1 || index == (NSInteger)enabled || ![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
            [ws telegramRequest:@{@"action": @"notifications", @"enabled": @(index == 1)} uid:uid success:^(NSDictionary *result) {
                [[CLDDownloadHUD showInKeyWindow] finishWithTitle:title subtitle:labels[[result[@"notifications"] boolValue] ? 1 : 0]];
            }];
        }];
    } tries:0];
}

- (void)manageTelegram {
    [self checkTelegramRenewing:NO];
}

- (void)checkTelegramRenewing:(BOOL)renew {
    if (self.telegramBusy || !self.viewIfLoaded.window) return;
    NSString *uid = [CLDRegistry.shared.currentUID copy];
    if (!uid.length) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Войдите в аккаунт TikTok")];
        return;
    }
    __weak typeof(self) ws = self;
    CLDVerifyPresentForAccount(self, renew, ^(BOOL verified) {
        if (!verified || ![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
        [ws telegramRequest:@{@"action": @"status"} uid:uid success:^(NSDictionary *j) {
            if (![j[@"linked"] boolValue]) {
                NSString *detail = CLDLocalized(@"Telegram is not linked. Open the bot to confirm the link.",
                    @"Telegram не привязан. Подтверди привязку в боте.", @"Telegramは未連携です。ボットで連携を確認してください。");
                [CLDSheet showConfirmFrom:ws title:CLDL(@"Telegram") message:detail
                    confirmTitle:CLDLocalized(@"Link Telegram", @"Привязать Telegram", @"Telegramを連携")
                    cancelTitle:CLDL(@"Отмена") onConfirm:^{ [ws telegramAction:@"link" uid:uid]; }];
                return;
            }
            NSString *name = [j[@"username"] isKindOfClass:NSString.class] ? j[@"username"] : nil;
            NSString *hint = name.length ? [@"@" stringByAppendingString:name] : CLDL(@"Telegram привязан");
            NSString *giftStatus = CLDCloudGiftStatus(j[@"giftStatus"]);
            if (giftStatus.length) hint = [hint stringByAppendingFormat:@"\n\n%@", giftStatus];
            BOOL notifications = [j[@"notifications"] boolValue];
            NSString *notices = CLDLocalized(@"TikTok notifications", @"Уведомления TikTok", @"TikTokの通知");
            [CLDSheet showActionsFrom:ws title:CLDL(@"Telegram") subtitle:hint
                              actions:@[CLDL(@"Обновить подарки"), notices, CLDL(@"Отвязать Telegram")]
                              symbols:@[@"gift", notifications ? @"bell" : @"bell.slash", @"link.badge.minus"] destructive:2 onPick:^(NSInteger i) {
                if (![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
                if (i == 0) [ws telegramAction:@"gifts" uid:uid];
                if (i == 1) [ws telegramNotificationSettings:notifications forUID:uid];
                if (i == 2) [ws whenNoSheet:^{
                    if (![uid isEqual:CLDRegistry.shared.currentUID]) return;
                    [CLDSheet showConfirmFrom:ws title:CLDL(@"Отвязать Telegram") message:CLDL(@"Подарки исчезнут из профиля")
                                 confirmTitle:CLDL(@"Отвязать Telegram") cancelTitle:CLDL(@"Отмена") onConfirm:^{ [ws telegramAction:@"unlink" uid:uid]; }];
                } tries:0];
            }];
        }];
    });
}

- (void)manageProfileLinks {
    if (!CLDRegistry.shared.currentUID.length) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Войдите в аккаунт TikTok")];
        return;
    }
    __weak typeof(self) ws = self;
    CLDVerifyPresent(self, ^(BOOL verified) {
        if (!verified) return;
        NSArray<NSDictionary *> *links = CLDProfileLinksForUID(CLDRegistry.shared.currentUID);
        NSMutableArray *labels = [NSMutableArray array];
        NSMutableArray *symbols = [NSMutableArray array];
        for (NSDictionary *link in links) {
            [labels addObject:[NSString stringWithFormat:@"%@ · %@\n%@", link[@"title"] ?: @"", link[@"url"] ?: @"", CLDL(@"Нажми, чтобы удалить")]];
            [symbols addObject:@"link"];
        }
        [labels addObjectsFromArray:@[CLDL(@"+ Добавить Discord"), CLDL(@"+ Добавить свою ссылку")]];
        [symbols addObjectsFromArray:@[@"bubble.left.and.bubble.right.fill", @"plus.circle.fill"]];
        void (^save)(NSArray *) = ^(NSArray *next) {
            CLDProfileExtrasSaveLinks(next, ^(BOOL ok) {
                CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
                if (ok) [hud finishWithTitle:CLDL(@"Ссылки обновлены") subtitle:nil];
                else [hud failWithTitle:CLDL(@"Сервер не ответил. Проверь интернет и попробуй снова.")];
            });
        };
        [CLDSheet showActionsFrom:ws title:CLDL(@"Соцсети в профиле") subtitle:CLDL(@"Discord и ссылки в профиле")
                          actions:labels symbols:symbols destructive:-1 onPick:^(NSInteger i) {
            if (i < 0 || i >= (NSInteger)labels.count) return;
            NSMutableArray *next = [links mutableCopy];
            if (i < (NSInteger)links.count) {
                [next removeObjectAtIndex:i];
                save(next);
                return;
            }
            BOOL discord = i == (NSInteger)links.count;
            [ws whenNoSheet:^{
                UIAlertController *ac = [UIAlertController alertControllerWithTitle:discord ? @"Discord" : CLDL(@"Своя ссылка")
                                                    message:nil preferredStyle:UIAlertControllerStyleAlert];
                [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
                    tf.placeholder = discord ? @"discord.gg/…" : @"https://…";
                    tf.autocorrectionType = UITextAutocorrectionTypeNo;
                    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
                }];
                [ac addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
                [ac addAction:[UIAlertAction actionWithTitle:CLDL(@"Сохранить") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *act) {
                    NSString *raw = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                    if (!raw.length) return;
                    NSString *urlString = [raw containsString:@"://"] ? raw : [@"https://" stringByAppendingString:raw];
                    NSURL *url = [NSURL URLWithString:urlString];
                    NSString *host = url.host.lowercaseString;
                    BOOL telegram = [@[@"t.me", @"telegram.me", @"telegram.dog", @"www.t.me", @"www.telegram.me", @"www.telegram.dog"] containsObject:host ?: @""] || [raw.lowercaseString hasPrefix:@"tg:"];
                    if (telegram || !host.length || ![@[@"https", @"http"] containsObject:url.scheme.lowercaseString ?: @""]) {
                        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Используйте привязку Telegram или другую ссылку")];
                        return;
                    }
                    [next addObject:@{@"type": discord ? @"dc" : @"custom", @"title": discord ? @"Discord" : host, @"url": raw}];
                    save(next);
                }]];
                [ws presentViewController:ac animated:YES completion:nil];
            } tries:0];
        }];
    });
}

__attribute__((unused)) static UIImage *CLDAccentLogo(UIImage *logo) {
    UIColor *accent = CLDTheme.shared.accentBright;
    CGRect r = CGRectMake(0, 0, logo.size.width, logo.size.height);
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
    f.scale = logo.scale;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:logo.size format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [logo drawInRect:r];
        [accent setFill];
        UIRectFillUsingBlendMode(r, kCGBlendModeColor);
        [logo drawInRect:r blendMode:kCGBlendModeDestinationIn alpha:1];
    }];
}

- (void)catTap {
    static CFAbsoluteTime first;
    static int taps;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - first > 2.0) { first = now; taps = 0; }
    if (++taps < 5) { [[[UISelectionFeedbackGenerator alloc] init] selectionChanged]; return; }
    taps = 0;
    first = 0;
    [self showCat];
}

__attribute__((unused)) static NSData *CLDNextCatData(void) {
    static NSMutableArray<NSNumber *> *bag;
    static NSInteger last = -1;
    if (!bag.count) {
        NSMutableArray *a = [NSMutableArray array];
        for (int i = 0; i < CLD_CAT_COUNT; i++) [a addObject:@(i)];
        for (NSInteger i = (NSInteger)a.count - 1; i > 0; i--)
            [a exchangeObjectAtIndex:i withObjectAtIndex:arc4random_uniform((uint32_t)(i + 1))];
        if (CLD_CAT_COUNT > 1 && [a.lastObject integerValue] == last)
            [a exchangeObjectAtIndex:0 withObjectAtIndex:a.count - 1];
        bag = a;
    }
    last = [bag.lastObject integerValue];
    [bag removeLastObject];
    return [NSData dataWithBytesNoCopy:(void *)cld_cats[last].data length:cld_cats[last].len freeWhenDone:NO];
}

static NSData *CLDMeowWAV(void) {
    const int rate = 22050;
    double dur = 0.45 + arc4random_uniform(30) / 100.0;
    double f0 = 520 + arc4random_uniform(220), peak = f0 * (1.35 + arc4random_uniform(30) / 100.0), end = f0 * 0.8;
    int n = (int)(dur * rate);
    NSMutableData *pcm = [NSMutableData dataWithLength:(NSUInteger)n * 2];
    int16_t *o = pcm.mutableBytes;
    double phase = 0;
    for (int i = 0; i < n; i++) {
        double t = (double)i / n;
        double f = t < 0.35 ? f0 + (peak - f0) * sin(t / 0.35 * M_PI_2) : peak + (end - peak) * ((t - 0.35) / 0.65);
        f *= 1 + 0.012 * sin(2 * M_PI * 6.5 * i / rate);
        phase += 2 * M_PI * f / rate;
        double vow = 0.5 + 0.5 * sin(M_PI * MIN(1.0, t * 1.4));
        double v = sin(phase) + 0.55 * vow * sin(2 * phase) + 0.3 * vow * sin(3 * phase) + 0.12 * sin(4 * phase);
        double env = MIN(1.0, t / 0.08) * MIN(1.0, (1 - t) / 0.25);
        o[i] = (int16_t)(MAX(-1.0, MIN(1.0, v * env * 0.28)) * 32767);
    }
    NSMutableData *wav = [NSMutableData data];
    uint32_t dataLen = (uint32_t)pcm.length, riff = 36 + dataLen, sr = rate, br = rate * 2, fmtLen = 16;
    uint16_t fmt = 1, ch = 1, align = 2, bits = 16;
    [wav appendBytes:"RIFF" length:4]; [wav appendBytes:&riff length:4]; [wav appendBytes:"WAVEfmt " length:8];
    [wav appendBytes:&fmtLen length:4]; [wav appendBytes:&fmt length:2]; [wav appendBytes:&ch length:2];
    [wav appendBytes:&sr length:4]; [wav appendBytes:&br length:4]; [wav appendBytes:&align length:2]; [wav appendBytes:&bits length:2];
    [wav appendBytes:"data" length:4]; [wav appendBytes:&dataLen length:4]; [wav appendData:pcm];
    return wav;
}
static AVAudioPlayer *gMeow;

- (void)showCat {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.blackColor;
    vc.modalPresentationStyle = UIModalPresentationOverFullScreen;
    vc.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    UIScrollView *pager = [UIScrollView new];
    pager.pagingEnabled = YES;
    pager.showsHorizontalScrollIndicator = NO;
    pager.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:pager];
    UIStackView *row = [UIStackView new];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [pager addSubview:row];
    NSInteger first = arc4random_uniform(CLD_CAT_COUNT);
    for (int k = 0; k < CLD_CAT_COUNT; k++) {
        int i = (int)((first + k) % CLD_CAT_COUNT);
        UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage imageWithData:[NSData dataWithBytesNoCopy:(void *)cld_cats[i].data length:cld_cats[i].len freeWhenDone:NO]]];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.translatesAutoresizingMaskIntoConstraints = NO;
        [row addArrangedSubview:iv];
        [iv.widthAnchor constraintEqualToAnchor:pager.frameLayoutGuide.widthAnchor].active = YES;
        [iv.heightAnchor constraintEqualToAnchor:pager.frameLayoutGuide.heightAnchor].active = YES;
    }
    UILabel *cap = [UILabel new];
    cap.text = CLDL(@"Коты и кошки подписчиков ✅");
    cap.textColor = UIColor.whiteColor;
    cap.font = [CLDTheme.shared displayFontOfSize:17 weight:UIFontWeightBold];
    cap.textAlignment = NSTextAlignmentCenter;
    cap.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:cap];
    UILabel *hint = [UILabel new];
    hint.text = [NSString stringWithFormat:CLDL(@"листай · %d"), CLD_CAT_COUNT];
    hint.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    hint.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    hint.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:hint];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:
                     [UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    close.tintColor = [UIColor colorWithWhite:1 alpha:0.85];
    close.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:close];
    UILayoutGuide *g = vc.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [pager.topAnchor constraintEqualToAnchor:g.topAnchor constant:56],
        [pager.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor],
        [pager.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor],
        [pager.bottomAnchor constraintEqualToAnchor:cap.topAnchor constant:-14],
        [row.topAnchor constraintEqualToAnchor:pager.contentLayoutGuide.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:pager.contentLayoutGuide.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:pager.contentLayoutGuide.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:pager.contentLayoutGuide.trailingAnchor],
        [cap.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20],
        [cap.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20],
        [cap.bottomAnchor constraintEqualToAnchor:hint.topAnchor constant:-4],
        [hint.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [hint.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-16],
        [close.topAnchor constraintEqualToAnchor:g.topAnchor constant:8],
        [close.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-16],
        [close.widthAnchor constraintEqualToConstant:44],
        [close.heightAnchor constraintEqualToConstant:44],
    ]];
    __weak UIViewController *wvc = vc;
    [close addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { [wvc dismissViewControllerAnimated:YES completion:nil]; }]
    forControlEvents:UIControlEventTouchUpInside];
    UISwipeGestureRecognizer *down = [UISwipeGestureRecognizer new];
    down.direction = UISwipeGestureRecognizerDirectionDown;
    [down addTarget:self action:@selector(dismissCat:)];
    [vc.view addGestureRecognizer:down];
    [self presentWhenFree:vc tries:0];
    @try {
        gMeow = [[AVAudioPlayer alloc] initWithData:CLDMeowWAV() error:nil];
        gMeow.volume = 0.9;
        [gMeow play];
    } @catch (__unused NSException *e) {}
}

- (void)dismissCat:(UIGestureRecognizer *)g {
    [self.presentedViewController dismissViewControllerAnimated:YES completion:nil];
}

static UILabel *CLDDeckLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.font = [CLDTheme.shared bodyFontOfSize:size weight:weight];
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = .8;
    return label;
}

// Labels keep these controls independent of the host app's UIButton styles.
static UIControl *CLDDeckButton(UIImage *icon, UILabel *label, BOOL vertical, CGFloat gap, UIColor *tint) {
    UIControl *button = [UIControl new];
    button.isAccessibilityElement = YES;
    button.accessibilityTraits = UIAccessibilityTraitButton;
    button.accessibilityLabel = label.text;
    UIImageView *glyph = [[UIImageView alloc] initWithImage:icon];
    glyph.tintColor = tint;
    glyph.contentMode = UIViewContentModeScaleAspectFit;
    UIStackView *parts = [[UIStackView alloc] initWithArrangedSubviews:@[glyph, label]];
    parts.axis = vertical ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
    parts.alignment = UIStackViewAlignmentCenter;
    parts.spacing = gap;
    parts.translatesAutoresizingMaskIntoConstraints = NO;
    parts.userInteractionEnabled = NO;
    [button addSubview:parts];
    [NSLayoutConstraint activateConstraints:@[
        [parts.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
        [parts.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [parts.leadingAnchor constraintGreaterThanOrEqualToAnchor:button.leadingAnchor constant:2],
        [parts.topAnchor constraintGreaterThanOrEqualToAnchor:button.topAnchor constant:1],
    ]];
    return button;
}

- (UIView *)brandHeader {
    CLDTheme *t = CLDTheme.shared;
    UILabel *label = CLDDeckLabel(@"Nox", 19, UIFontWeightBold, t.textPrimary);
    UIImage *icon = [UIImage imageNamed:@"cld_logo"];
    if (icon) {
        static UIImage *mask;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            CGSize size = CGSizeMake(28, 28);
            UIImage *small = [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
                [icon drawInRect:(CGRect){CGPointZero, size}];
            }];
            CIImage *alpha = [[[CIImage alloc] initWithCGImage:small.CGImage] imageByApplyingFilter:@"CIMaskToAlpha"];
            CGImageRef result = [[CIContext contextWithOptions:nil] createCGImage:alpha fromRect:alpha.extent];
            if (result) {
                mask = [[UIImage imageWithCGImage:result scale:small.scale orientation:UIImageOrientationUp]
                          imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
                CGImageRelease(result);
            } else mask = small;
        });
        icon = mask;
    }
    UIControl *brand = CLDDeckButton(icon, label, NO, 6, t.textPrimary);
    brand.accessibilityLabel = [NSString stringWithFormat:@"Nox %@ · cc-%d", CLDVersionString(), CLD_BUILD];
    brand.accessibilityTraits = UIAccessibilityTraitHeader | UIAccessibilityTraitButton;
    [brand addTarget:self action:@selector(catTap) forControlEvents:UIControlEventTouchUpInside];
    CGFloat width = ceil(label.intrinsicContentSize.width) + 40;
    brand.frame = CGRectMake(0, 0, width, 44);
    [brand.widthAnchor constraintEqualToConstant:width].active = YES;
    [brand.heightAnchor constraintEqualToConstant:44].active = YES;
    return brand;
}

- (void)controlTabTapped:(UIControl *)button {
    if (_grid.editing) [self endGridEditing];
    [self.search resignFirstResponder];
    CLDControlTab next = (CLDControlTab)button.tag;
    BOOL clearSearch = _searchIndex != nil;
    self.search.text = @"";
    _wasSearching = NO;
    [self.scroll setContentOffset:CGPointZero animated:NO];
    if (!clearSearch && _controlTab == next && !_editingDeck) return;
    _editingDeck = NO;
    _animateControlLens = _controlTab != next;
    _controlTab = next;
    if (clearSearch) [self rebuild];
    else [self redrawControlTab];
    [self.view layoutIfNeeded];
    [self layoutControlLens];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, _headingSlot);
}

- (void)layoutControlLens {
    if (!_controlBar) return;
    CLDTheme *theme = CLDTheme.shared;
    BOOL available = !_controlBar.hidden && theme.design == CLDDesignGlass;
    _controlBarGlass.hidden = !available;
    _controlLensDrag.enabled = available && !theme.reduceMotion;
    if (!available) {
        CLDRemoveGlassBackdrop(_controlBarGlass);
        [_controlLens reset];
        _animateControlLens = NO;
        return;
    }
    if (_controlBar.arrangedSubviews.count <= (NSUInteger)_controlTab || CGRectIsEmpty(_controlBar.bounds)) return;
    UIVisualEffectView *plate = CLDApplyGlassBackdrop(_controlBarGlass, _controlBarGlass.bounds, 25,
                                                     [theme.surface colorWithAlphaComponent:.36]);
    if (!_controlLens) {
        _controlLens = [[CLDGlassTabLens alloc] initWithFrame:CGRectZero];
        [_controlBarGlass addSubview:_controlLens];
    } else if ([_controlBarGlass.subviews indexOfObjectIdenticalTo:_controlLens] <
               [_controlBarGlass.subviews indexOfObjectIdenticalTo:plate]) {
        [_controlBarGlass bringSubviewToFront:_controlLens];
    }
    if (_controlLensDrag.state == UIGestureRecognizerStateBegan || _controlLensDrag.state == UIGestureRecognizerStateChanged) return;
    [_controlLens selectRect:[self controlLensFrame:_controlTab] animated:_animateControlLens];
    _animateControlLens = NO;
}

- (CGRect)controlLensFrame:(NSUInteger)index {
    CGRect area = UIEdgeInsetsInsetRect(_controlBar.bounds, _controlBar.layoutMargins);
    NSUInteger count = _controlBar.arrangedSubviews.count;
    if (!count || CGRectIsEmpty(area)) return CGRectZero;
    if (_controlBar.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft)
        index = count - 1 - index;
    CGFloat width = area.size.width / count;
    return CGRectMake(area.origin.x + index * width, area.origin.y, width, area.size.height);
}

- (void)dragControlLens:(UIPanGestureRecognizer *)gesture {
    if (!_controlLens || !_controlBar.arrangedSubviews.count) return;
    CGPoint point = [gesture locationInView:_controlBar];
    NSArray<UIView *> *buttons = _controlBar.arrangedSubviews;
    CGFloat left = CGRectGetMidX([self controlLensFrame:0]), right = CGRectGetMidX([self controlLensFrame:buttons.count - 1]);
    CGFloat x = MAX(MIN(left, right), MIN(MAX(left, right), point.x));
    NSUInteger nearest = 0;
    for (NSUInteger index = 1; index < buttons.count; index++)
        if (fabs(CGRectGetMidX([self controlLensFrame:index]) - x) < fabs(CGRectGetMidX([self controlLensFrame:nearest]) - x)) nearest = index;
    if (gesture.state == UIGestureRecognizerStateBegan || gesture.state == UIGestureRecognizerStateChanged) {
        CGRect lens = [self controlLensFrame:nearest];
        lens.origin.x += x - CGRectGetMidX(lens);
        [_controlLens dragToRect:lens];
    } else {
        if (gesture.state == UIGestureRecognizerStateEnded && CGRectContainsPoint(CGRectInset(_controlBar.bounds, -12, -20), point))
            [self controlTabTapped:(UIControl *)buttons[nearest]];
        _animateControlLens = YES;
        [self layoutControlLens];
    }
}

- (void)leaveSearch {
    self.search.text = @"";
    [self searchDone];
}

- (void)updateControlBar {
    CLDTheme *t = CLDTheme.shared;
    [self cancelDeckDrag];
    _deckButtons = nil;
    for (UIView *view in _headingSlot.arrangedSubviews) [view removeFromSuperview];
    for (UIView *view in _controlBar.arrangedSubviews) [view removeFromSuperview];
    self.search.hidden = _editingDeck;
    _editHint.hidden = !_editingDeck;
    _controlBar.hidden = _searchIndex != nil;
    _controlBarGlass.hidden = _controlBar.hidden || t.design != CLDDesignGlass;
    _controlBarHeight.constant = _searchIndex ? 12 : 67;
    [self updateActivityStrip];
    if (_searchIndex) {
        _headingHeight.constant = 12;
        UILabel *title = CLDDeckLabel(CLDLocalized(@"Settings search", @"Поиск настроек", @"設定を検索"), 18, UIFontWeightBold, t.textPrimary);
        title.accessibilityTraits = UIAccessibilityTraitHeader;
        [title sizeToFit];
        self.navigationItem.titleView = title;
        UIBarButtonItem *back = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"chevron.left"]
            style:UIBarButtonItemStylePlain target:self action:@selector(leaveSearch)];
        back.accessibilityLabel = CLDLocalized(@"Back", @"Назад", @"戻る");
        self.navigationItem.leftBarButtonItem = back;
        self.search.layer.borderColor = [t.accentBright colorWithAlphaComponent:.5].CGColor;
        return;
    }
    _headingHeight.constant = 61;
    [_headingSlot addArrangedSubview:[self controlHeading]];
    _editHint.text = CLDLocalized(@"Drag a tile to change its position.", @"Потяни плитку, чтобы поменять порядок.", @"タイルをドラッグして並べ替えます。");
    _editHint.textColor = t.textMuted;
    _editHint.font = [t bodyFontOfSize:14 weight:UIFontWeightMedium];
    self.navigationItem.titleView = [self brandHeader];
    self.navigationItem.leftBarButtonItem = _defaultLeftItem;
    self.search.layer.borderColor = t.hairline.CGColor;
    _controlBar.backgroundColor = t.design == CLDDesignGlass ? UIColor.clearColor : (t.hub ? [CLDTheme colorFromHex:0x141414] : t.surface);
    _controlBar.layer.borderColor = t.hairline.CGColor;
    NSArray *titles = CLDControlTabs();
    NSArray *symbols = @[@"slider.horizontal.3", @"square.grid.2x2", @"person.2"];
    for (NSInteger i = 0; i < (NSInteger)titles.count; i++) {
        BOOL current = i == _controlTab;
        UIColor *ink = current ? t.accentBright : t.textMuted;
        UILabel *label = CLDDeckLabel(titles[i], 12, current ? UIFontWeightSemibold : UIFontWeightMedium, ink);
        UIImage *icon = [UIImage systemImageNamed:symbols[i] withConfiguration:
            [UIImageSymbolConfiguration configurationWithPointSize:18 weight:current ? UIImageSymbolWeightSemibold : UIImageSymbolWeightRegular]];
        UIControl *b = CLDDeckButton(icon, label, YES, 4, ink);
        b.tag = i;
        b.accessibilityIdentifier = [NSString stringWithFormat:@"kyotok.tab.%ld", (long)i];
        [b addTarget:self action:@selector(controlTabTapped:) forControlEvents:UIControlEventTouchUpInside];
        b.layer.cornerRadius = 19;
        b.layer.cornerCurve = kCACornerCurveContinuous;
        b.backgroundColor = current && t.design != CLDDesignGlass ? [t.accentBright colorWithAlphaComponent:.11] : UIColor.clearColor;
        b.accessibilityTraits = UIAccessibilityTraitButton | (current ? UIAccessibilityTraitSelected : 0);
        [_controlBar addArrangedSubview:b];
    }
    [self.view setNeedsLayout];
}

- (UIView *)controlHeading {
    CLDTheme *t = CLDTheme.shared;
    UILabel *label = CLDDeckLabel(CLDControlTabs()[_controlTab], 31, UIFontWeightBold, t.textPrimary);
    label.accessibilityTraits = UIAccessibilityTraitHeader;
    UIStackView *heading = [[UIStackView alloc] initWithArrangedSubviews:@[label]];
    heading.alignment = UIStackViewAlignmentCenter;
    heading.spacing = 8;
    if (_controlTab == CLDControlTabDeck) {
        NSString *name = _editingDeck ? CLDL(@"Готово") : CLDLocalized(@"Edit", @"Изменить", @"編集");
        UIImage *icon = [UIImage systemImageNamed:_editingDeck ? @"checkmark" : @"pencil"
            withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightMedium]];
        UILabel *title = CLDDeckLabel(name, 14, UIFontWeightSemibold, t.accentBright);
        UIControl *edit = CLDDeckButton(icon, title, NO, 5, t.accentBright);
        if (!_editingDeck) edit.accessibilityLabel = CLDLocalized(@"Edit controls", @"Изменить плитки пульта", @"コントロールを編集");
        UIView *fill = [UIView new];
        fill.userInteractionEnabled = NO;
        fill.backgroundColor = [t.accentBright colorWithAlphaComponent:.09];
        fill.layer.cornerRadius = 17;
        fill.translatesAutoresizingMaskIntoConstraints = NO;
        [edit insertSubview:fill atIndex:0];
        CGFloat width = MAX(74, MIN(144, ceil(title.intrinsicContentSize.width) + 45));
        [NSLayoutConstraint activateConstraints:@[
            [edit.heightAnchor constraintEqualToConstant:44],
            [edit.widthAnchor constraintEqualToConstant:width],
            [fill.topAnchor constraintEqualToAnchor:edit.topAnchor constant:5],
            [fill.bottomAnchor constraintEqualToAnchor:edit.bottomAnchor constant:-5],
            [fill.leadingAnchor constraintEqualToAnchor:edit.leadingAnchor],
            [fill.trailingAnchor constraintEqualToAnchor:edit.trailingAnchor],
        ]];
        [edit addTarget:self action:@selector(editControlDeck) forControlEvents:UIControlEventTouchUpInside];
        [heading addArrangedSubview:edit];
    }
    return heading;
}

- (CLDSurfaceView *)cardWithRows:(NSArray<CLDRowView *> *)rows {
    CLDTheme *t = CLDTheme.shared;
    BOOL m3 = t.design == CLDDesignMaterial;
    CLDSurfaceView *card = [[CLDSurfaceView alloc] initWithRadius:t.hub ? 21 : m3 ? 16 : t.groupRadius];
    card.elevated = !m3;
    card.light = YES;
    card.bare = m3 && !t.hub;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *rowStack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    if (_searchIndex && rows == _searchRows) _searchList = rowStack;
    rowStack.axis = UILayoutConstraintAxisVertical;
    rowStack.spacing = m3 && !t.hub ? 2 : 0;
    rowStack.translatesAutoresizingMaskIntoConstraints = NO;
    [card.contentView addSubview:rowStack];
    [NSLayoutConstraint activateConstraints:@[
        [rowStack.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [rowStack.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [rowStack.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [rowStack.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],
    ]];
    [rows enumerateObjectsUsingBlock:^(CLDRowView *row, NSUInteger i, BOOL *stop) {
        CGFloat h = [row respondsToSelector:@selector(preferredHeight)] ? [row preferredHeight] : t.rowHeight;
        if (self->_searchIndex) h = MAX(64, h);
        NSLayoutConstraint *height = [row.heightAnchor constraintEqualToConstant:h];
        // A hidden search result gets a required zero height from UIStackView.
        height.priority = UILayoutPriorityRequired - 1;
        height.active = YES;
        row.showSeparator = (i > 0) && (!m3 || t.hub);
        if (m3 && !t.hub && [row respondsToSelector:@selector(setTileFill:)]) {
            row.tileFill = t.surface;
            row.tileTop = i == 0 ? 16 : 4;
            row.tileBottom = i + 1 == rows.count ? 16 : 4;
        }
        [row addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(rowLongPressed:)]];
        if ([self canPinIdentifier:row.settingsIdentifier]) {
            __weak CLDRowView *weakRow = row;
            __weak typeof(self) weakSelf = self;
            UIAccessibilityCustomAction *pin = [[UIAccessibilityCustomAction alloc]
                initWithName:CLDLocalized(@"Manage on Controls", @"Закрепить или убрать с пульта", @"コントロールの固定を変更")
                actionHandler:^BOOL(__unused UIAccessibilityCustomAction *action) {
                    CLDRowView *target = weakRow;
                    if (!target || !weakSelf) return NO;
                    [weakSelf managePinForRow:target];
                    return YES;
                }];
            [row setControlPinAction:pin];
        }
    }];
    return card;
}

static NSArray<NSString *> *CLDDefaultControls(void) {
    return @[@"setting:feature.ghost", @"setting:hide.tako", @"setting:feature.translateComments", @"setting:ui.customSounds"];
}

- (BOOL)canPinIdentifier:(NSString *)identifier {
    if (!identifier.length || !_pinRows[identifier]) return NO;
    if (!_pinRows[identifier].onToggle && !_pinRows[identifier].onTap) return NO;
    if ([identifier isEqualToString:CLDTrackControlID] || [identifier isEqualToString:CLDPartyControlID]) return NO;
    NSString *section = _pinSections[identifier];
    return ![section isEqualToString:@"Это видео"] && ![section hasPrefix:@"Админ-панель"];
}

- (NSArray<NSString *> *)pinnedIdentifiers {
    // Older builds stored localized labels or a compact list. An empty string explicitly frees one slot.
    id saved = [CLDSettings.shared objectForKey:@"menu.pinned"];
    if (![saved isKindOfClass:NSArray.class]) saved = @[];
    NSMutableArray<NSString *> *keys = [NSMutableArray arrayWithCapacity:4];
    for (id value in saved) {
        if (keys.count >= 4) break;
        if (![value isKindOfClass:NSString.class] || [value hasPrefix:@"setting:fun.zeroG"]) continue;
        if (![value length]) { [keys addObject:@""]; continue; }
        NSString *identifier = value;
        NSString *label = nil;
        if ([value hasPrefix:@"action:"] && !_pinRows[value]) {
            NSRange separator = [value rangeOfString:@"|" options:NSBackwardsSearch];
            if (separator.location != NSNotFound) label = [value substringFromIndex:NSMaxRange(separator)];
        } else if (![value hasPrefix:@"setting:"] && ![value hasPrefix:@"action:"]) {
            label = CLDLocalizationKey(value);
        }
        if (label.length) {
            if ([label isEqualToString:@"Значки"] || [label isEqualToString:@"Палитра ника"]) label = @"Гардероб";
            if ([label isEqual:@"Проверить обновления"] || [label hasPrefix:@"Доступна сборка "] ||
                [label isEqual:@"Check for updates"] || [label hasPrefix:@"Build cc-"] ||
                [label isEqual:@"アップデートを確認"] || ([label hasPrefix:@"ビルド "] && [label hasSuffix:@" が利用できます"])) {
                identifier = CLDReleaseControlID;
            } else identifier = _legacyPinKeys[label] ?: value;
        }
        if ([self canPinIdentifier:identifier] && ![keys containsObject:identifier]) [keys addObject:identifier];
    }
    for (NSString *identifier in CLDDefaultControls()) {
        if (keys.count >= 4) break;
        if ([self canPinIdentifier:identifier] && ![keys containsObject:identifier]) [keys addObject:identifier];
    }
    while (keys.count < 4) [keys addObject:@""];
    return [keys copy];
}

- (void)savePin:(NSString *)identifier slot:(NSUInteger)slot {
    NSMutableArray<NSString *> *pins = [[self pinnedIdentifiers] mutableCopy];
    if (slot >= pins.count) return;
    if (identifier.length && (![self canPinIdentifier:identifier] || [pins containsObject:identifier])) return;
    pins[slot] = identifier ?: @"";
    [CLDSettings.shared setObject:[pins copy] forKey:@"menu.pinned"];
    if (!self.page && !_searchIndex && _controlTab == CLDControlTabDeck) {
        [self redrawControlTab];
        UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, nil);
    } else {
        [[CLDDownloadHUD showInKeyWindow] finishWithTitle:identifier.length ?
            CLDLocalized(@"Pinned to Controls", @"Закреплено на пульте", @"コントロールに追加しました") :
            CLDLocalized(@"Removed from Controls", @"Убрано с пульта", @"コントロールから削除しました") subtitle:nil];
    }
}

- (void)chooseControlForSlot:(NSUInteger)slot {
    NSArray *pins = [self pinnedIdentifiers];
    if (slot >= pins.count) return;
    NSMutableArray<NSString *> *choices = [NSMutableArray array];
    // Offer top-level switches only. A long press in a section can also pin a specific sub-setting or action.
    for (NSString *key in _pinRows) {
        if (![key hasPrefix:@"setting:"] || !_pinRows[key].onToggle || [_pinSections[key] hasPrefix:@"fn:"]) continue;
        if ([self canPinIdentifier:key] && ![pins containsObject:key]) [choices addObject:key];
    }
    [choices sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [self->_pinRows[a].titleText localizedStandardCompare:self->_pinRows[b].titleText];
    }];
    NSMutableArray *labels = [NSMutableArray arrayWithCapacity:choices.count];
    for (NSString *key in choices) [labels addObject:_pinRows[key].titleText];
    NSString *title = [NSString stringWithFormat:CLDLocalized(@"Control %lu", @"Плитка %lu", @"タイル%lu"), (unsigned long)slot + 1];
    if ([pins[slot] length]) {
        [choices insertObject:@"" atIndex:0];
        [labels insertObject:CLDLocalized(@"Remove from Controls", @"Убрать с пульта", @"コントロールから削除") atIndex:0];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:title options:labels swatches:nil selected:-1 onPick:^(NSInteger i) {
        if (i >= 0 && i < (NSInteger)choices.count) [ws savePin:choices[(NSUInteger)i] slot:slot];
    }];
}

- (void)selectSlotForPin:(NSString *)identifier {
    NSArray<NSString *> *pins = [self pinnedIdentifiers];
    NSMutableArray *labels = [NSMutableArray array], *symbols = [NSMutableArray array];
    for (NSString *key in pins) {
        CLDRowView *row = _pinRows[key];
        NSString *title = row.titleText ?: CLDLocalized(@"Add a control", @"Добавить кнопку", @"ボタンを追加");
        [labels addObject:[NSString stringWithFormat:@"%lu. %@", (unsigned long)labels.count + 1, title]];
        [symbols addObject:row.symbolName ?: @"plus"];
    }
    if (!identifier) {
        [labels addObject:CLDLocalized(@"Restore default controls", @"Вернуть стандартные кнопки", @"標準のボタンに戻す")];
        [symbols addObject:@"arrow.counterclockwise"];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:identifier ? _pinRows[identifier].titleText : CLDControlTabs().firstObject
                      subtitle:CLDLocalized(@"Choose a button to replace", @"Какую кнопку заменить?", @"入れ替えるボタンを選択")
                       actions:labels symbols:symbols destructive:-1 onPick:^(NSInteger i) {
        if (i < 0 || i >= (NSInteger)labels.count) return;
        if (identifier) [ws savePin:identifier slot:(NSUInteger)i];
        else if (i < (NSInteger)pins.count) [ws whenNoSheet:^{ [ws chooseControlForSlot:(NSUInteger)i]; } tries:0];
        else {
            [CLDSettings.shared setObject:CLDDefaultControls() forKey:@"menu.pinned"];
            [ws redrawControlTab];
        }
    }];
}

- (void)editControlDeck {
    if (_searchIndex || _controlTab != CLDControlTabDeck) return;
    [self.search resignFirstResponder];
    _editingDeck = !_editingDeck;
    [self.scroll setContentOffset:CGPointZero animated:NO];
    [self redrawControlTab];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, _deckButtons.firstObject);
}

- (BOOL)swapControl:(NSUInteger)source with:(NSUInteger)destination {
    NSMutableArray *pins = [[self pinnedIdentifiers] mutableCopy];
    if (!_editingDeck || source == destination || source >= pins.count || destination >= pins.count) return NO;
    [pins exchangeObjectAtIndex:source withObjectAtIndex:destination];
    [CLDSettings.shared setObject:[pins copy] forKey:@"menu.pinned"];
    [self redrawControlTab];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, _deckButtons[destination]);
    return YES;
}

- (void)cancelDeckDrag {
    [_dragPreview removeFromSuperview];
    _dragSource.alpha = 1;
    _dragDestination.layer.borderWidth = 1;
    _dragSource = nil;
    _dragDestination = nil;
    _dragPreview = nil;
}

- (void)moveControl:(UILongPressGestureRecognizer *)gesture {
    CLDControlButton *source = (CLDControlButton *)gesture.view;
    if (!_editingDeck || ![_deckButtons containsObject:source]) return;
    CGPoint point = [gesture locationInView:self.view];
    if (gesture.state == UIGestureRecognizerStateBegan) {
        [self cancelDeckDrag];
        _dragSource = source;
        source.highlighted = NO;
        _dragPreview = [source snapshotViewAfterScreenUpdates:NO];
        if (!_dragPreview) { [self cancelDeckDrag]; return; }
        _dragPreview.userInteractionEnabled = NO;
        _dragPreview.accessibilityElementsHidden = YES;
        _dragPreview.frame = [source convertRect:source.bounds toView:self.view];
        _dragOffset = CGPointMake(_dragPreview.center.x - point.x, _dragPreview.center.y - point.y);
        [self.view addSubview:_dragPreview];
        source.alpha = .25;
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        return;
    }
    if (_dragSource != source) return;
    if (gesture.state == UIGestureRecognizerStateChanged) {
        _dragPreview.center = CGPointMake(point.x + _dragOffset.x, point.y + _dragOffset.y);
        CLDControlButton *target = nil;
        for (CLDControlButton *other in _deckButtons) {
            if (other != source && CGRectContainsPoint(other.bounds, [gesture locationInView:other])) {
                target = other;
                break;
            }
        }
        if (_dragDestination != target) {
            _dragDestination.layer.borderWidth = 1;
            _dragDestination = target;
            target.layer.borderWidth = 3;
            if (target) [[UISelectionFeedbackGenerator new] selectionChanged];
        }
        return;
    }
    CLDControlButton *target = _dragDestination;
    [self cancelDeckDrag];
    if (gesture.state == UIGestureRecognizerStateEnded && target) [self swapControl:source.slot with:target.slot];
}

- (void)rowLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan || ![g.view isKindOfClass:CLDRowView.class]) return;
    [self managePinForRow:(CLDRowView *)g.view];
}

- (void)managePinForRow:(CLDRowView *)row {
    NSString *identifier = row.settingsIdentifier;
    if (!row.titleText.length) return;
    if (![self canPinIdentifier:identifier]) { [self showDetailOf:row]; return; }
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    BOOL pinned = [[self pinnedIdentifiers] containsObject:identifier];
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:row.titleText subtitle:nil
                      actions:@[pinned ? CLDL(@"Открепить") : CLDLocalized(@"Pin to Controls", @"На пульт", @"コントロールに追加"), CLDL(@"Что это")]
                      symbols:@[pinned ? @"pin.slash" : @"pin.fill", @"info.circle"] destructive:-1 onPick:^(NSInteger i) {
        if (i == 1) { [ws showDetailOf:row]; return; }
        if (i != 0) return;
        NSArray *pins = [ws pinnedIdentifiers];
        NSUInteger slot = [pins indexOfObject:pinned ? identifier : @""];
        if (slot != NSNotFound) [ws savePin:pinned ? @"" : identifier slot:slot];
        else if (!pinned) [ws whenNoSheet:^{ [ws selectSlotForPin:identifier]; } tries:0];
    }];
}

- (void)controlPressed:(CLDControlButton *)tile {
    CLDRowView *row = _pinRows[tile.identifier];
    if (!row) { [self chooseControlForSlot:tile.slot]; return; }
    if (_editingDeck) {
        // Make an empty slot immediately reusable without triggering the underlying feature.
        [self savePin:@"" slot:tile.slot];
        return;
    }
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (row.onToggle) {
        NSString *key = [tile.identifier hasPrefix:@"setting:"] ? [tile.identifier substringFromIndex:@"setting:".length] : nil;
        BOOL next = !(key ? [CLDSettings.shared storedBoolForKey:key] : row.isOn);
        if (!key) row.on = next;
        row.onToggle(next);
        if ([key isEqualToString:kFlagDownloads] && self.contextAweme) { [self rebuild]; return; }
        BOOL on = key ? [CLDSettings.shared storedBoolForKey:key] : row.isOn;
        [UIView animateWithDuration:CLDMenuMotionEnabled() ? 0.18 : 0 animations:^{
            [tile paintSwitch:YES on:on];
            [tile layoutIfNeeded];
        }];
        return;
    }
    if (row.onTap) row.onTap();
    else if ([tile.section hasPrefix:@"fn:"]) [self openFunctionPage:tile.section];
    else if (tile.section.length) [self openSection:tile.section from:tile];
}

- (void)controlHeld:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) return;
    CLDControlButton *tile = (CLDControlButton *)gesture.view;
    CLDRowView *row = _pinRows[tile.identifier];
    if (row.onToggle && row.onTap) row.onTap();
    else [self chooseControlForSlot:tile.slot];
}

- (CLDControlButton *)pinTileForIdentifier:(NSString *)identifier slot:(NSUInteger)slot {
    CLDRowView *row = _pinRows[identifier];
    NSString *section = _pinSections[identifier];
    CLDControlButton *tile = [CLDControlButton new];
    tile.slot = slot;
    tile.editingDeck = _editingDeck;
    tile.identifier = identifier;
    tile.section = section;
    tile.accessibilityIdentifier = [NSString stringWithFormat:@"kyotok.control.%lu", (unsigned long)slot];
    NSString *name = row.titleText;
    NSString *subtitle = section.length ? [self tileNameFor:section] : @"";
    if ([identifier isEqualToString:@"setting:feature.translateComments"]) {
        name = CLDLocalized(@"Translate", @"Перевод", @"翻訳");
        subtitle = CLDL(@"Комментарии");
    } else if ([identifier isEqualToString:@"setting:ui.customSounds"]) {
        name = CLDLocalized(@"Sounds", @"Звуки", @"サウンド");
        subtitle = CLDLocalized(@"Interface", @"Интерфейс", @"インターフェース");
    } else if (!row) {
        name = CLDLocalized(@"Add", @"Добавить", @"追加");
        subtitle = [NSString stringWithFormat:CLDLocalized(@"Control %lu", @"Плитка %lu", @"タイル%lu"), (unsigned long)slot + 1];
    }
    tile.name.text = name;
    tile.caption.text = subtitle;
    tile.icon.image = [UIImage systemImageNamed:row.symbolName ?: @"plus"] ?: [UIImage systemImageNamed:@"slider.horizontal.3"];
    tile.accessibilityLabel = row.titleText ?: [NSString stringWithFormat:@"%@, %@", name, subtitle];
    BOOL toggle = row.onToggle != nil;
    BOOL on = toggle && ([identifier hasPrefix:@"setting:"] ?
        [CLDSettings.shared storedBoolForKey:[identifier substringFromIndex:@"setting:".length]] : row.isOn);
    [tile paintSwitch:toggle on:on];
    [tile addTarget:self action:@selector(controlPressed:) forControlEvents:UIControlEventTouchUpInside];
    if (_editingDeck && row) {
        UILongPressGestureRecognizer *move = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(moveControl:)];
        move.minimumPressDuration = .18;
        move.allowableMovement = 18;
        [tile addGestureRecognizer:move];
        tile.accessibilityHint = CLDLocalized(@"Tap to remove, drag to move", @"Нажми, чтобы убрать, или перетащи", @"タップで削除、ドラッグで移動");
        __weak typeof(self) ws = self;
        NSMutableArray *actions = [NSMutableArray array];
        [actions addObject:[[UIAccessibilityCustomAction alloc] initWithName:CLDLocalized(@"Replace", @"Заменить", @"置き換え")
            actionHandler:^BOOL(__unused UIAccessibilityCustomAction *a) { [ws chooseControlForSlot:slot]; return YES; }]];
        for (NSUInteger i = 0; i < 4; i++) {
            if (i == slot) continue;
            NSString *moveTitle = [NSString stringWithFormat:CLDLocalized(@"Move to slot %lu", @"Переместить на место %lu", @"%lu番目に移動"), (unsigned long)i + 1];
            [actions addObject:[[UIAccessibilityCustomAction alloc] initWithName:moveTitle
                actionHandler:^BOOL(__unused UIAccessibilityCustomAction *a) { return [ws swapControl:slot with:i]; }]];
        }
        tile.accessibilityCustomActions = actions;
    } else if (row) {
        [tile addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(controlHeld:)]];
        if (toggle && row.onTap) {
            tile.accessibilityHint = CLDLocalized(@"Hold for options", @"Удерживай для настройки", @"長押しして設定");
            __weak CLDRowView *wr = row;
            tile.accessibilityCustomActions = @[[[UIAccessibilityCustomAction alloc]
                initWithName:CLDL(@"Настройки мода") actionHandler:^BOOL(__unused UIAccessibilityCustomAction *action) {
                    CLDRowView *r = wr;
                    if (!r.onTap) return NO;
                    r.onTap();
                    return YES;
                }]];
        }
    }
    return tile;
}

- (UIView *)pinnedArea {
    NSArray *pins = [self pinnedIdentifiers];
    NSMutableArray *buttons = [NSMutableArray arrayWithCapacity:pins.count];
    UIStackView *grid = [UIStackView new];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = 11;
    for (NSUInteger i = 0; i < pins.count; i += 2) {
        UIStackView *pair = [UIStackView new];
        pair.spacing = 11;
        pair.distribution = UIStackViewDistributionFillEqually;
        [pair addArrangedSubview:[self pinTileForIdentifier:pins[i] slot:i]];
        [pair addArrangedSubview:[self pinTileForIdentifier:pins[i+1] slot:i+1]];
        [buttons addObjectsFromArray:pair.arrangedSubviews];
        [grid addArrangedSubview:pair];
    }
    _deckButtons = [buttons copy];
    return grid;
}

static UIStackView *CLDDeckGroup(NSArray<UIView *> *items) {
    CLDTheme *t = CLDTheme.shared;
    UIStackView *card = [UIStackView new];
    card.axis = UILayoutConstraintAxisVertical;
    card.backgroundColor = t.hub ? [CLDTheme colorFromHex:0x151515] : t.surface;
    card.layer.cornerRadius = 21;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = t.hairline.CGColor;
    card.layer.borderWidth = 1;
    card.clipsToBounds = YES;
    for (UIView *item in items) {
        if (card.arrangedSubviews.count) {
            UIView *holder = [UIView new];
            UIView *separator = [UIView new];
            separator.backgroundColor = t.hairline;
            separator.translatesAutoresizingMaskIntoConstraints = NO;
            [holder addSubview:separator];
            [NSLayoutConstraint activateConstraints:@[
                [holder.heightAnchor constraintEqualToConstant:1 / UIScreen.mainScreen.scale],
                [separator.leadingAnchor constraintEqualToAnchor:holder.leadingAnchor constant:66],
                [separator.trailingAnchor constraintEqualToAnchor:holder.trailingAnchor constant:-14],
                [separator.topAnchor constraintEqualToAnchor:holder.topAnchor],
                [separator.bottomAnchor constraintEqualToAnchor:holder.bottomAnchor],
            ]];
            [card addArrangedSubview:holder];
        }
        [card addArrangedSubview:item];
    }
    return card;
}

static CLDMenuTile *CLDDeckRow(NSString *symbol, NSString *title, NSString *subtitle, NSString *identifier,
                               NSString *trailing, CGFloat height) {
    CLDTheme *t = CLDTheme.shared;
    CLDMenuTile *shortcut = [CLDMenuTile new];
    shortcut.accessibilityIdentifier = identifier;
    if (!subtitle.length) {
        shortcut.backgroundColor = t.surface;
        shortcut.layer.cornerRadius = 15;
        shortcut.layer.cornerCurve = kCACornerCurveContinuous;
        shortcut.layer.borderWidth = 1;
        shortcut.layer.borderColor = t.hairline.CGColor;
    }
    shortcut.isAccessibilityElement = YES;
    shortcut.accessibilityLabel = title;
    shortcut.accessibilityValue = subtitle;
    shortcut.accessibilityTraits = UIAccessibilityTraitButton;
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:size] ?: [UIImage systemImageNamed:@"square.grid.2x2"]];
    icon.contentMode = UIViewContentModeCenter;
    icon.tintColor = t.accentBright;
    CGFloat side = subtitle.length ? (height < 65 ? 35 : 40) : 24;
    [icon.widthAnchor constraintEqualToConstant:side].active = YES;
    [icon.heightAnchor constraintEqualToConstant:side].active = YES;
    if (subtitle.length) {
        icon.backgroundColor = [t.accentBright colorWithAlphaComponent:.11];
        icon.layer.cornerRadius = height < 65 ? 11 : 13;
        icon.layer.cornerCurve = kCACornerCurveContinuous;
    }
    UILabel *label = CLDDeckLabel(title, subtitle.length ? 16 : 14, UIFontWeightSemibold, t.textPrimary);
    label.numberOfLines = 2;
    UIStackView *lines = [[UIStackView alloc] initWithArrangedSubviews:@[label]];
    lines.axis = UILayoutConstraintAxisVertical;
    lines.spacing = 2;
    if (subtitle.length) {
        UILabel *caption = CLDDeckLabel(subtitle, 13, UIFontWeightRegular, t.textMuted);
        caption.numberOfLines = 2;
        [lines addArrangedSubview:caption];
    }
    UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[icon, lines]];
    if ([identifier isEqualToString:CLDTrackControlID]) {
        BOOL enabled = [CLDSettings.shared boolForKey:@"feature.seekWave"] && [CLDSettings.shared boolForKey:@"feature.accentTint"];
        BOOL jade = [CLDSettings.shared integerForKey:@"seekWave.style"] == 2;
        UIColor *ink = !enabled ? t.textMuted : jade ? [CLDTheme colorFromHex:t.hub ? 0x79CDB2 : 0x47A76A] : t.accentBright;
        CLDMiniPreview *sample = [CLDMiniPreview previewWithDraw:^(__unused CGContextRef context, CGRect rect) {
            UIBezierPath *path = [UIBezierPath bezierPath];
            path.lineWidth = 2.5;
            path.lineCapStyle = kCGLineCapRound;
            [ink setStroke];
            for (CGFloat x = 2; x < CGRectGetWidth(rect) - 1; x += 1) {
                CGFloat y = CGRectGetMidY(rect) + (enabled && !jade ? 5 * sin((x - 2) * M_PI / 10) : 0);
                if (x == 2) [path moveToPoint:CGPointMake(x, y)];
                else [path addLineToPoint:CGPointMake(x, y)];
            }
            [path stroke];
        }];
        [sample.widthAnchor constraintEqualToConstant:UIScreen.mainScreen.bounds.size.width < 375 ? 36 : 58].active = YES;
        [sample.heightAnchor constraintEqualToConstant:20].active = YES;
        [content addArrangedSubview:sample];
    }
    if (trailing.length) {
        UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:trailing]];
        arrow.contentMode = UIViewContentModeScaleAspectFit;
        BOOL plus = [trailing isEqualToString:@"plus"];
        arrow.tintColor = plus ? t.accentBright : t.textMuted;
        [arrow.widthAnchor constraintEqualToConstant:plus ? 17 : 9].active = YES;
        [arrow.heightAnchor constraintEqualToConstant:17].active = YES;
        [content addArrangedSubview:arrow];
    }
    content.alignment = UIStackViewAlignmentCenter;
    content.spacing = subtitle.length ? 12 : 7;
    content.userInteractionEnabled = NO;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [shortcut addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [shortcut.heightAnchor constraintGreaterThanOrEqualToConstant:height],
        [content.leadingAnchor constraintEqualToAnchor:shortcut.leadingAnchor constant:subtitle.length ? 14 : 10],
        [content.trailingAnchor constraintEqualToAnchor:shortcut.trailingAnchor constant:subtitle.length ? -14 : -10],
        [content.centerYAnchor constraintEqualToAnchor:shortcut.centerYAnchor],
        [content.topAnchor constraintGreaterThanOrEqualToAnchor:shortcut.topAnchor constant:9],
    ]];
    return shortcut;
}

- (UIView *)controlShortcut:(CLDRowView *)row title:(NSString *)title subtitle:(NSString *)subtitle {
    NSString *symbol = row.symbolName ?: @"square.grid.2x2";
    if ([symbol hasSuffix:@".fill"]) symbol = [symbol substringToIndex:symbol.length - 5];
    CLDMenuTile *shortcut = CLDDeckRow(symbol, title, subtitle, row.settingsIdentifier, subtitle.length ? @"chevron.right" : nil,
                                         subtitle.length ? 70 : 48);
    __weak CLDRowView *wr = row;
    [shortcut addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        CLDRowView *action = wr;
        if (action.onTap) action.onTap();
    }] forControlEvents:UIControlEventTouchUpInside];
    return shortcut;
}

- (UIView *)partyShortcut:(CLDRowView *)action {
    UIImage *picture = [UIImage imageNamed:@"KyoTokArt/sun.png"];
    if (!picture) return CLDDeckGroup(@[[self controlShortcut:action title:action.titleText subtitle:action.subtitleText]]);
    CLDMenuTile *card = [CLDMenuTile new];
    card.isAccessibilityElement = YES;
    card.accessibilityLabel = action.titleText;
    card.accessibilityValue = action.subtitleText;
    card.accessibilityTraits = UIAccessibilityTraitButton;
    card.accessibilityIdentifier = @"kyotok.party";
    card.layer.cornerRadius = 22;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = [UIColor colorWithWhite:1 alpha:.12].CGColor;
    card.layer.borderWidth = 1;
    card.clipsToBounds = YES;
    card.layer.contents = (__bridge id)picture.CGImage;
    card.layer.contentsGravity = kCAGravityResizeAspectFill;
    CLDDeckCover *shade = [CLDDeckCover new];
    shade.userInteractionEnabled = NO;
    shade.translatesAutoresizingMaskIntoConstraints = NO;
    CAGradientLayer *fade = (CAGradientLayer *)shade.layer;
    fade.colors = @[(id)[UIColor colorWithWhite:.06 alpha:.12].CGColor, (id)[UIColor colorWithWhite:.06 alpha:.16].CGColor,
                    (id)[CLDTheme colorFromHex:0x090909 alpha:.95].CGColor];
    fade.locations = @[@0, @.46, @1];
    [card addSubview:shade];
    UILabel *tag = CLDDeckLabel(@"Watch Party", 13, UIFontWeightSemibold, [CLDTheme colorFromHex:0xE4E4E4]);
    UIControl *badge = CLDDeckButton([UIImage systemImageNamed:@"person.2"], tag, NO, 6, tag.textColor);
    badge.userInteractionEnabled = NO;
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    badge.layer.cornerRadius = 12;
    badge.backgroundColor = [CLDTheme colorFromHex:0x101010 alpha:.9];
    [shade addSubview:badge];
    UILabel *title = CLDDeckLabel(CLDLocalized(@"Watch together", @"Смотреть вместе", @"一緒に視聴"), 22, UIFontWeightBold, UIColor.whiteColor);
    UILabel *hint = CLDDeckLabel(CLDLocalized(@"Create a room or join with a code.", @"Создай комнату или войди по коду.", @"ルームを作成、またはコードで参加"), 13.5, UIFontWeightRegular, [CLDTheme colorFromHex:0xd8d6e0]);
    hint.numberOfLines = 2;
    UIStackView *words = [[UIStackView alloc] initWithArrangedSubviews:@[title, hint]];
    words.axis = UILayoutConstraintAxisVertical;
    words.spacing = 3;
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]];
    arrow.contentMode = UIViewContentModeCenter;
    arrow.backgroundColor = CLDTheme.shared.accentBright;
    arrow.tintColor = [CLDTheme foregroundForFill:arrow.backgroundColor];
    arrow.layer.cornerRadius = 18;
    UIStackView *caption = [[UIStackView alloc] initWithArrangedSubviews:@[words, arrow]];
    caption.alignment = UIStackViewAlignmentCenter;
    caption.translatesAutoresizingMaskIntoConstraints = NO;
    caption.spacing = 10;
    [shade addSubview:caption];
    [NSLayoutConstraint activateConstraints:@[
        [card.heightAnchor constraintEqualToConstant:229],
        [shade.topAnchor constraintEqualToAnchor:card.topAnchor],
        [shade.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [shade.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [shade.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [badge.widthAnchor constraintEqualToConstant:130],
        [badge.heightAnchor constraintEqualToConstant:35],
        [badge.topAnchor constraintEqualToAnchor:card.topAnchor constant:15],
        [badge.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:15],
        [caption.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:17],
        [caption.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-17],
        [caption.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-17],
        [arrow.widthAnchor constraintEqualToConstant:36],
        [arrow.heightAnchor constraintEqualToConstant:36],
    ]];
    __weak CLDRowView *wr = action;
    [card addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        CLDRowView *row = wr;
        if (row.onTap) row.onTap();
    }] forControlEvents:UIControlEventTouchUpInside];
    return card;
}

- (void)addControlChoices {
    NSArray *pins = [self pinnedIdentifiers];
    NSMutableArray<UIView *> *options = [NSMutableArray array];
    __weak typeof(self) ws = self;
    NSString *folders = _legacyPinKeys[@"Папки чатов"] ?: @"action:Чаты|Папки чатов";
    for (NSString *key in @[@"setting:feature.autoScroll", @"setting:feature.downloads", folders,
                            @"setting:feature.ghost", @"setting:hide.tako", @"setting:feature.translateComments",
                            @"setting:ui.customSounds", CLDReleaseControlID]) {
        if (![self canPinIdentifier:key] || [pins containsObject:key]) continue;
        CLDRowView *r = _pinRows[key];
        CLDMenuTile *option = CLDDeckRow(r.symbolName, r.titleText, [self tileNameFor:_pinSections[key]], key, @"plus", 60);
        [option addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
            NSUInteger empty = [[ws pinnedIdentifiers] indexOfObject:@""];
            if (empty == NSNotFound) [ws selectSlotForPin:key];
            else [ws savePin:key slot:empty];
        }] forControlEvents:UIControlEventTouchUpInside];
        [options addObject:option];
        if (options.count == 3) break;
    }
    if (options.count) {
        NSString *title = [pins containsObject:@""] ? CLDLocalized(@"Add a control", @"Добавить кнопку", @"ボタンを追加") :
            CLDLocalized(@"Replace a tile", @"Заменить плитку", @"タイルを置き換え");
        [self.stack addArrangedSubview:[self sectionLabel:title]];
        [self.stack addArrangedSubview:CLDDeckGroup(options)];
    }
    CLDMenuTile *more = CLDDeckRow(@"ellipsis.circle", CLDLocalized(@"All controls and reset", @"Все кнопки и сброс", @"すべてのボタンとリセット"), nil, nil, nil, 48);
    [more addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        [ws selectSlotForPin:nil];
    }] forControlEvents:UIControlEventTouchUpInside];
    [self.stack addArrangedSubview:more];
}

- (void)installActivityStrip {
    _activityButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _activityButton.translatesAutoresizingMaskIntoConstraints = NO;
    _activityButton.layer.name = @"cld.activity";
    _activityButton.layer.cornerRadius = 19;
    _activityButton.layer.cornerCurve = kCACornerCurveContinuous;
    _activityButton.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    _activityButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    _activityButton.contentEdgeInsets = UIEdgeInsetsMake(0,16,2,52);
    _activityButton.titleLabel.numberOfLines = 2;
    _activityButton.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_activityButton addTarget:self action:@selector(openActivity) forControlEvents:UIControlEventTouchUpInside];
    _cancelActivity = [UIButton buttonWithType:UIButtonTypeSystem];
    [_cancelActivity setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    _cancelActivity.translatesAutoresizingMaskIntoConstraints = NO;
    _cancelActivity.accessibilityLabel = CLDLocalized(@"Cancel download", @"Отменить загрузку", @"ダウンロードを中止");
    [_cancelActivity addTarget:self action:@selector(cancelExport) forControlEvents:UIControlEventTouchUpInside];
    _activityProgress = [UIProgressView new];
    _activityProgress.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_activityButton];
    [_activityButton addSubview:_activityProgress];
    [self.view addSubview:_cancelActivity];
    _activityHeight = [_activityButton.heightAnchor constraintEqualToConstant:0];
    [NSLayoutConstraint activateConstraints:@[
        _activityHeight, [_activityButton.bottomAnchor constraintEqualToAnchor:_controlBar.topAnchor constant:-6],
        [_activityButton.leadingAnchor constraintEqualToAnchor:_controlBar.leadingAnchor],
        [_activityButton.trailingAnchor constraintEqualToAnchor:_controlBar.trailingAnchor],
        [_activityProgress.leadingAnchor constraintEqualToAnchor:_activityButton.leadingAnchor constant:17],
        [_activityProgress.trailingAnchor constraintEqualToAnchor:_activityButton.trailingAnchor constant:-17],
        [_activityProgress.bottomAnchor constraintEqualToAnchor:_activityButton.bottomAnchor constant:-7],
        [_cancelActivity.widthAnchor constraintEqualToConstant:44], [_cancelActivity.heightAnchor constraintEqualToConstant:44],
        [_cancelActivity.centerYAnchor constraintEqualToAnchor:_activityButton.centerYAnchor],
        [_cancelActivity.trailingAnchor constraintEqualToAnchor:_activityButton.trailingAnchor constant:-4]
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(activityChanged:) name:@"CLDControlActivityDidChange" object:nil];
    [self updateActivityStrip];
}
- (void)activityChanged:(NSNotification *)note { [self updateActivityStrip]; }
- (void)cancelExport { [CLDDownloader.shared cancelActive]; }
- (void)openActivity {
    if (CLDDownloader.shared.activity) [CLDDownloader.shared presentLibraryFrom:self];
    else if (CLDWatchPartyHelper.activity) [CLDWatchPartyHelper presentFrom:self awemeID:@""];
}
- (void)updateActivityStrip {
    if (!_activityButton) return;
    NSDictionary *job = CLDDownloader.shared.activity;
    NSDictionary *room = CLDWatchPartyHelper.activity;
    NSDictionary *state = job ?: room;
    BOOL show = state && !_searchIndex && !_editingDeck;
    _activityHeight.constant = show ? 64 : 0;
    _activityButton.hidden = !show;
    _cancelActivity.hidden = !show || ![job[@"canCancel"] boolValue];
    if (!show) return;
    CLDTheme *theme = CLDTheme.shared;
    _activityButton.backgroundColor = theme.surface;
    _activityButton.layer.borderColor = theme.hairline.CGColor;
    _cancelActivity.tintColor = theme.textPrimary;
    NSString *title = [NSString stringWithFormat:@"%@%@\n%@", state[@"title"] ?: @"", job && room ? @"  +1" : @"", state[@"subtitle"] ?: @""];
    [_activityButton setTitle:title forState:UIControlStateNormal];
    [_activityButton setTitleColor:theme.textPrimary forState:UIControlStateNormal];
    _activityButton.titleLabel.font = [theme bodyFontOfSize:14 weight:UIFontWeightMedium];
    _activityProgress.progressTintColor = theme.accentBright;
    _activityProgress.hidden = !state[@"progress"] || [state[@"progress"] floatValue] < 0;
    _activityProgress.progress = [state[@"progress"] floatValue];
}

- (CLDMenuTile *)deckAction:(NSString *)symbol title:(NSString *)title block:(dispatch_block_t)action {
    CLDMenuTile *item = CLDDeckRow(symbol, title, nil, nil, @"chevron.right", 51);
    [item addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    return item;
}

- (void)showControlTab {
    __weak typeof(self) weakSelf = self;
    _grid = nil;
    [self updateControlBar];
    self.stack.spacing = 14;
    if (_controlTab == CLDControlTabSections) {
        [self addTiles];
    } else if (_controlTab == CLDControlTabCommunity) {
        CLDRowView *party = _pinRows[CLDPartyControlID];
        if (party) [self.stack addArrangedSubview:[self partyShortcut:party]];
        for (CLDRowView *action in _communityActions) {
            if (action == party) continue;
            [self.stack addArrangedSubview:CLDDeckGroup(@[[self controlShortcut:action title:action.titleText subtitle:action.subtitleText]])];
        }
        [self.stack addArrangedSubview:CLDDeckGroup(@[
            [self deckAction:@"paintpalette" title:CLDL(@"Обмен темами") block:^{
                CLDSharedThemesShow(weakSelf, ^{ [weakSelf rebuild]; [weakSelf applyChrome]; });
            }],
            [self deckAction:@"waveform.path.ecg" title:CLDLocalized(@"Service status", @"Состояние сервисов", @"サービス状況") block:^{
                [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://edge.yukihoshi.online:60000/#status"] options:@{} completionHandler:nil];
            }],
            [self deckAction:@"clock.arrow.circlepath" title:CLDLocalized(@"Release history", @"История обновлений", @"更新履歴") block:^{
                [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://edge.yukihoshi.online:60000/#release"] options:@{} completionHandler:nil];
            }],
            [self deckAction:@"list.bullet.rectangle" title:CLDLocalized(@"Roadmap and ideas", @"Планы и предложения", @"ロードマップと提案") block:^{
                [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://edge.yukihoshi.online:60000/#roadmap"] options:@{} completionHandler:nil];
            }]
        ])];
    } else {
        [self.stack addArrangedSubview:[self pinnedArea]];
        if (_editingDeck) {
            CLDMenuTile *size = [self deckAction:@"rectangle.grid.2x2" title:CLDLocalized(@"Tile size", @"Размер плиток", @"タイルのサイズ") block:^{
                [CLDSheet showOptionsFrom:weakSelf title:CLDLocalized(@"Tile size", @"Размер плиток", @"タイルのサイズ")
                    options:@[CLDLocalized(@"Standard", @"Обычный", @"標準"), CLDLocalized(@"Compact", @"Компактный", @"コンパクト"), CLDLocalized(@"Large", @"Крупный", @"大")]
                    swatches:nil selected:[CLDSettings.shared integerForKey:@"ui.tileSize"] onPick:^(NSInteger i) {
                        [CLDSettings.shared setInteger:i forKey:@"ui.tileSize"]; [weakSelf rebuild];
                    }];
            }];
            [self.stack addArrangedSubview:CLDDeckGroup(@[size])];
            [self addControlChoices]; return;
        }
        NSMutableArray<UIView *> *quick = [NSMutableArray array];
        [quick addObject:[self deckAction:@"square.stack" title:CLDLocalized(@"Downloads and library", @"Загрузки и медиатека", @"ダウンロードとライブラリ") block:^{
            [CLDDownloader.shared presentLibraryFrom:weakSelf];
        }]];
        CLDRowView *track = _pinRows[CLDTrackControlID];
        if (track) {
            NSInteger index = [CLDSettings.shared integerForKey:@"seekWave.style"];
            BOOL enabled = [CLDSettings.shared boolForKey:@"feature.seekWave"] && [CLDSettings.shared boolForKey:@"feature.accentTint"];
            NSString *style = enabled ? [self nameIn:CLDTrackOptions() at:index] : CLDL(@"Как в TikTok");
            [quick addObject:[self controlShortcut:track
                title:CLDLocalized(@"Video progress", @"Шкала видео", @"再生バー") subtitle:style]];
        }
        CLDRowView *party = _pinRows[CLDPartyControlID];
        if (party) [quick addObject:[self controlShortcut:party title:party.titleText
            subtitle:CLDLocalized(@"Watch together with a code", @"Смотреть вместе по коду", @"コードで一緒に視聴")]];
        [quick addObject:[self deckAction:@"rectangle.stack" title:CLDLocalized(@"My looks", @"Мои оформления", @"マイスタイル") block:^{
            CLDShowLooks(weakSelf, ^{ [weakSelf rebuild]; [weakSelf applyChrome]; });
        }]];
        if (quick.count) [self.stack addArrangedSubview:CLDDeckGroup(quick)];
        NSString *recentKey = [CLDSettings.shared objectForKey:@"local.lastControl"];
        CLDRowView *recent = recentKey.length ? _pinRows[[@"setting:" stringByAppendingString:recentKey]] : nil;
        if (recent.onToggle && ![[self pinnedIdentifiers] containsObject:recent.settingsIdentifier]) {
            [self.stack addArrangedSubview:[self sectionLabel:CLDLocalized(@"Recently changed", @"Недавно изменено", @"最近の変更")]];
            [self.stack addArrangedSubview:[self cardWithRows:@[recent]]];
        }
        if (_videoActions.count == 2) {
            UIStackView *downloads = [UIStackView new];
            downloads.spacing = 10;
            downloads.distribution = UIStackViewDistributionFillEqually;
            for (NSUInteger i = 0; i < _videoActions.count; i++) {
                CLDRowView *action = _videoActions[i];
                UIView *link = [self controlShortcut:action title:action.titleText subtitle:nil];
                [downloads addArrangedSubview:link];
            }
            [self.stack addArrangedSubview:downloads];
        }
    }
}

- (void)redrawControlTab {
    if (self.page || _searchIndex) return;
    for (UIView *v in self.stack.arrangedSubviews) [v removeFromSuperview];
    [self showControlTab];
}

- (void)showDetailOf:(CLDRowView *)row {
    if (!row) return;
    NSString *text = row.detail.length ? row.detail : row.subtitleText.length ? row.subtitleText : CLDL(@"Нажми, чтобы открыть или переключить.");
    [CLDSheet showActionsFrom:self title:row.titleText ?: @"" subtitle:text actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"]
                  destructive:-1 onPick:^(__unused NSInteger i) {}];
}

+ (NSDictionary<NSString *, NSString *> *)rowDetails {
    return @{
        @"feature.accentTint": CLDL(@"Перекрашивает элементы TikTok в цвет акцента мода: лайк, кнопку подписки, полосу перемотки (волной) и т. п."),
        @"feature.m3TabBar": CLDL(@"Нижняя панель в виде капсулы Material 3: активная вкладка раскрывается с подписью. Применяется после перезапуска TikTok."),
        @"feature.m3Profile": CLDL(@"Счётчики и описание профиля на плашках в тонах акцента, кнопки «Изменить» и «Поделиться» капсулами, аватарку можно поставить слева или справа. Применяется сразу."),
        @"feature.downloads": CLDL(@"«Поделиться» → «Скачать» открывает меню мода: видео или фото без водяного знака, аудио или скачивание как в TikTok. В историях появляется своя кнопка «Скачать»."),
        @"feature.hideAds": CLDL(@"Видео с пометкой «Реклама» не попадают в ленты."),
        @"feature.hideLive": CLDL(@"Прямые эфиры не попадают в ленту рекомендаций."),
        @"feature.hideAI": CLDL(@"Убирает из ленты видео, которые TikTok пометил как созданные ИИ."),
        @"comments.copyNoAt": CLDL(@"При копировании комментария берётся только его текст, без «@автор:» в начале."),
        @"mood.feed": CLDL(@"Пока выбрано настроение (не «Обычный»), мод смотрит хэштеги и описание видео в ленте «Для вас» и пролистывает ролики, где нет слов этого настроения — в любых формах и на русском, украинском и английском (например, для «Грустного»: #грусть, #грустное, #sad, #тоска, #одиночество…). Если подходящих долго нет, мод предложит открыть страницу хэштега. Профили, поиск и страницы хэштегов не трогаются."),
        @"comments.repost": CLDL(@"TikTok включает репост комментариев не всем. Мод отвечает экспериментам TikTok «включено», и в меню долгого нажатия на комментарий появляется «Репост». Если окно репостов начнёт вылетать — выключи. Применяется после перезапуска."),
        @"feature.profileBanner": CLDL(@"Включает функцию TikTok «фон профиля»: «Изменить профиль» → фон. Баннер видят все. После перезапуска."),
        @"feature.ghost": CLDLocalized(@"Choose which supported activity reports TikTok should hold back.",
                                        @"Выбери, какие поддерживаемые сигналы активности TikTok следует ограничить.",
                                        @"TikTokで送信を抑えるアクティビティを選択します。"),
        @"feature.keepDeleted": CLDL(@"Сообщения, которые собеседник удалил у всех, остаются у тебя в чате полупрозрачными."),
        @"feature.regionSpoof": CLDL(@"Выбранная страна применяется к запросам TikTok, данным оператора, локали и часовому поясу после перезапуска. Показ контента зависит от сервера. При выключенной подмене обработчики региона не устанавливаются."),
        @"feature.streak": CLDL(@"Когда огонёк ждёт твоего сообщения, мод сам отправляет текст огонька людям из списка «Кому продлевать» (по умолчанию включены все, выключить можно каждого). Отправка идёт, только пока TikTok открыт: в фоне iOS не даёт ему работать."),
        kFlagAvatarShape: CLDL(@"Все аватарки в TikTok — в выбранной форме. Кольца историй тоже: в цвете акцента, если история не просмотрена, серые — если просмотрена."),
        @"avatar.border": CLDL(@"Тонкий контур по форме аватарки."),
        kFlagOLED: CLDLocalized(@"Periodically shifts the visible video and its controls a few points in the feed.",
                                @"С заданным интервалом немного сдвигает видео и кнопки в ленте.",
                                @"フィード内の動画と操作ボタンを指定した間隔で数ポイント移動します。"),
        @"feature.accentSurfaces": CLDL(@"Фоны, серые плашки, кнопки и чипы TikTok (профиль, комментарии, входящие) — в светлых или тёмных тонах акцента. Текст не меняется. Полностью — после перезапуска."),
        @"feature.videoMeta": CLDLocalized(@"Choose how the post date and its region are shown beside the author, when TikTok provides the information.",
                                           @"Настрой дату публикации и регион рядом с именем автора, когда TikTok передаёт эти данные.",
                                           @"TikTokから情報を取得できる場合に、投稿者名の横に表示する投稿日と地域を設定します。"),
        @"feature.roundCovers": CLDL(@"Обложки видео в профилях, поиске и других списках — со скруглёнными углами. Степень скругления — строкой ниже."),
        @"feature.readAll": CLDLocalized(@"Hold Inbox to mark items as read. Chat receipts stay local while Ghost mode hides read receipts.",
                                          @"Удерживай «Входящие», чтобы отметить всё прочитанным. Если «Призрак» скрывает прочтение, отметки в чатах остаются на устройстве.",
                                          @"受信トレイを長押しして既読にします。ゴーストモードで既読通知を隠している間、チャットの既読情報は端末内に留まります。"),
        @"perf.mode": CLDLocalized(@"Reduces demanding video and motion effects. Your choices return when you turn this mode off.", @"Отключает тяжёлые эффекты видео и движения. При выключении режим восстановит твой выбор.", @"動画や動きの負荷の高い効果を抑えます。オフにすると設定が戻ります。"),
        @"fun.motionBlur": CLDLocalized(@"Adds a trail to the feed, stories, comments and inbox as they scroll. It pauses in Low Power Mode or with Reduce Motion.",
                                        @"Добавляет шлейф при прокрутке ленты, историй, комментариев и входящих. При энергосбережении или уменьшении движения эффект отключается.",
                                        @"フィード、ストーリー、コメント、受信箱のスクロールに残像を加えます。低電力モードや視差効果を減らす設定では停止します。"),
        @"feature.accentText": CLDL(@"Тёмный и серый текст TikTok и значки (иконки вкладок, кнопок) — в тёмных и приглушённых тонах акцента. Белый текст на видео не меняется. Полностью — после перезапуска."),
    };
}

static const NSInteger kGroupTag = 7707;

static NSString *CLDSearchFields(CLDRowView *row, NSString *section, NSString *group) {
    NSArray *fields = @[row.titleText ?: @"", row.subtitleText ?: @"", row.detail ?: @"", row.value ?: @"", section ?: @"", group ?: @""];
    NSMutableOrderedSet<NSString *> *labels = [NSMutableOrderedSet orderedSet];
    for (NSString *field in fields) [labels addObjectsFromArray:CLDLocalizationVariants(field)];
    static NSDictionary<NSString *, NSString *> *commonTerms;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        commonTerms = @{
            @"Редактор нижней панели": @"tabbar navbar dock таббар док 下部ナビゲーション",
            @"Отчёт для разработчика": @"bug report screenshot багрепорт скрин скриншот 不具合報告 スクショ",
            @"Облачный бэкап": @"cloud backup restore резервная копия восстановление バックアップ 復元",
            @"Призрак": @"ghost invisible невидимка режим призрака ゴースト",
            @"Скрыть Tako": @"hide tako тако помощник AI",
            @"Совместный просмотр": @"совместный просмотр комната пати watch together",
            @"Эмбиент-подсветка": @"ambient эмбиент аура glow アンビエント",
            @"Telegram": @"tg тг телеграм テレグラム",
        };
    });
    for (NSString *field in @[row.titleText ?: @"", section ?: @"", group ?: @""]) {
        NSString *terms = commonTerms[CLDLocalizationKey(field)];
        if (terms.length) [labels addObject:terms];
    }
    if ([row.settingsIdentifier hasPrefix:@"setting:"])
        [labels addObject:[row.settingsIdentifier substringFromIndex:@"setting:".length]];
    if ([row.settingsIdentifier isEqualToString:CLDTrackControlID])
        [labels addObject:@"playback progress progressbar перемотка полоса прогресс шкала видео 再生バー"];
    return CLDFold([labels.array componentsJoinedByString:@" "]);
}

static NSString *CLDMenuSection(NSString *section) {
    if ([section isEqualToString:@"Навигация"]) return @"Оформление";
    if ([section isEqualToString:@"Воспроизведение"]) return @"Лента";
    if ([section isEqualToString:@"Комментарии"]) return @"Чаты";
    return section;
}

- (void)addSection:(NSString *)sourceSection rows:(NSArray<CLDRowView *> *)rows {
    NSString *section = CLDMenuSection(sourceSection);
    if (!_pinRows) {
        _pinRows = [NSMutableDictionary dictionary];
        _pinSections = [NSMutableDictionary dictionary];
        _legacyPinKeys = [NSMutableDictionary dictionary];
    }
    for (CLDRowView *r in rows) {
        if (![r isKindOfClass:CLDRowView.class] || r.tag == kGroupTag || !r.titleText.length) continue;
        NSString *label = CLDLocalizationKey(r.titleText);
        NSString *identifier = r.settingsIdentifier ?: [NSString stringWithFormat:@"action:%@|%@", sourceSection, label];
        r.settingsIdentifier = identifier;
        if (!_pinRows[identifier]) {
            _pinRows[identifier] = r;
            _pinSections[identifier] = section;
        }
        if (!_legacyPinKeys[label]) _legacyPinKeys[label] = identifier;
    }
    if (self.page) {
        if ([section isEqualToString:self.page]) [self addGroupedRows:rows];
        return;
    }
    BOOL searching = _searchIndex != nil;
    BOOL fnPage = [section hasPrefix:@"fn:"];
    if ([section isEqualToString:@"Это видео"]) _videoActions = rows;
    if ([section isEqualToString:@"Сообщество"]) _communityActions = rows;
    if (searching) {
        NSString *heading = [self tileNameFor:section];
        NSString *group = nil;
        for (CLDRowView *row in rows) {
            if (row.tag == kGroupTag) group = row.titleText;
            else {
                if (!row.titleText.length) continue;
                NSString *fields = CLDSearchFields(row, heading, group);
                if (![section isEqualToString:sourceSection]) {
                    fields = [fields stringByAppendingFormat:@" %@", CLDFold(CLDL(sourceSection))];
                }
                // Compact navigation links show the owner section. Inline controls keep their real handlers and state.
                CLDRowView *result = row;
                if (row.trailingKind == CLDTrailingChevron && row.onTap && !row.below) {
                    NSString *path = group.length && ![group isEqual:heading]
                        ? [NSString stringWithFormat:@"%@ › %@", heading, group] : heading;
                    result = [[CLDRowView alloc] initWithSymbol:row.symbolName title:row.titleText subtitle:path trailing:CLDTrailingChevron];
                    if (path.length) [_searchPaths setObject:path forKey:result];
                    result.settingsIdentifier = row.settingsIdentifier;
                    result.onTap = row.onTap;
                    result.detail = row.detail ?: row.subtitleText;
                }
                [_searchIndex setObject:fields forKey:result];
                [_searchRows addObject:result];
            }
        }
        return;
    }
    if (fnPage || [section isEqualToString:@"Мои бейджи"] || [section isEqualToString:@"Огонёк"] ||
        [section isEqualToString:@"Сообщество"] || [section isEqualToString:@"Это видео"]) return;
    if (!_tiles) _tiles = [NSMutableArray array];
    if (![_tiles containsObject:section]) [_tiles addObject:section];
}

static NSMutableDictionary<NSString *, NSString *> *gFnTitles;
- (NSString *)tileNameFor:(NSString *)section {
    if ([section hasPrefix:@"fn:"]) return CLDLocalizedLabel(gFnTitles[section] ?: [section substringFromIndex:3]);
    if ([section isEqualToString:@"Лента"]) return CLDL(@"Лента и видео");
    if ([section isEqualToString:@"Чаты"]) return CLDL(@"Чаты и комментарии");
    return CLDL(section);
}

- (NSArray<NSString *> *)tileStyleFor:(NSString *)section {
    NSDictionary<NSString *, NSArray *> *m = @{
        CLDL(@"Оформление"): @[@"paintbrush", CLDLocalized(@"Theme, fonts, app icon", @"Тема, шрифты, иконка приложения", @"テーマ、フォント、アプリアイコン")],
        CLDL(@"Профиль"): @[@"person", CLDLocalized(@"Banners, frames, badges", @"Баннеры, рамки, бейджи", @"バナー、フレーム、バッジ")],
        CLDL(@"Лента"): @[@"play.rectangle", CLDLocalized(@"Filters, downloads, video progress", @"Фильтры, загрузки, шкала видео", @"フィルター、ダウンロード、再生バー")],
        CLDL(@"Чаты"): @[@"bubble.left", CLDLocalized(@"Folders, translation, appearance", @"Папки, переводы, оформление", @"フォルダ、翻訳、外観")],
        CLDL(@"Приватность"): @[@"lock", CLDLocalized(@"Ghost mode, read receipts", @"Призрак, прочтение сообщений", @"ゴーストモード、既読通知")],
        CLDL(@"Сообщество"): @[@"person.2", CLDLocalized(@"KyoTok chat and Watch Party", @"Чат KyoTok и Watch Party", @"KyoTokチャットとWatch Party")],
        CLDL(@"Данные и поддержка"): @[@"info.circle", CLDLocalized(@"Updates, backups, help", @"Обновления, копии, помощь", @"アップデート、バックアップ、ヘルプ")],
        CLDL(@"Анимация печати"):   @[@"character.cursor.ibeam", CLDL(@"стиль и скорость")],
        CLDL(@"Регион"):            @[@"globe.europe.africa.fill", CLDL(@"страна ленты и поиска")],
        CLDL(@"Огонёк"):            @[@"flame.fill", CLDL(@"продление огоньков")],
        CLDL(@"Аватар"):            @[@"person.crop.circle.fill", CLDL(@"форма, обводка, кольца")],
        CLDL(@"Иконка приложения"): @[@"app.badge.fill", CLDL(@"иконка на экране «Домой»")],
        CLDL(@"Шрифт"):             @[@"textformat", CLDL(@"семейство и размер")],
        CLDL(@"Скрытие интерфейса"): @[@"eye.slash.circle.fill", CLDL(@"Tako, вкладки сверху")],
        CLDL(@"Мои бейджи"):        @[@"star.circle.fill", CLDL(@"бейджи и градиент ника")],
        CLDL(@"Мой ник"):           @[@"textformat.abc", CLDL(@"цвет ника — видят все")],
    };
    NSArray *s = m[CLDL(section)];
    if (!s && [section hasPrefix:@"Админ-панель"]) s = @[@"shield.lefthalf.filled", CLDL(@"значки другим людям")];
    return s ?: @[@"circle.grid.2x2.fill", @""];
}

- (UIView *)tileFor:(NSString *)section { return [self tileFor:section size:1]; }

static NSArray<NSString *> *CLDTileDefaultOrder(void);
- (UIView *)tileFor:(NSString *)section size:(NSInteger)size {
    CLDTheme *t = CLDTheme.shared;
    NSArray<NSString *> *style = [self tileStyleFor:section];
    CLDMenuTile *tile = [CLDMenuTile new];
    tile.section = section;
    tile.isAccessibilityElement = YES;
    tile.accessibilityLabel = [self tileNameFor:section];
    tile.accessibilityTraits = UIAccessibilityTraitButton;
    CLDSurfaceView *card = [[CLDSurfaceView alloc] initWithRadius:t.design == CLDDesignGlass ? 21 : 0];
    card.elevated = NO;
    card.light = t.design != CLDDesignGlass;
    card.userInteractionEnabled = NO;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:card];
    CLDSparkChip *chip = [[CLDSparkChip alloc] initWithSymbol:style[0] soft:YES];
    NSUInteger position = [CLDTileDefaultOrder() indexOfObject:[self tileKeyFor:section]];
    chip.shapeKind = position != NSNotFound ? 1 + (NSInteger)(position % 5) : 1;
    chip.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *name = [UILabel new];
    name.text = [self tileNameFor:section];
    name.font = [t displayFontOfSize:size == 0 ? 14 : 16 weight:UIFontWeightBold];
    name.textColor = t.textPrimary;
    name.adjustsFontSizeToFitWidth = YES;
    name.minimumScaleFactor = 0.7;
    name.numberOfLines = size == 0 ? 2 : 1;
    name.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *sub = [UILabel new];
    sub.text = style[1];
    sub.font = [t bodyFontOfSize:12 weight:UIFontWeightMedium];
    sub.textColor = t.textMuted;
    sub.numberOfLines = 2;
    sub.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *c = card.contentView;
    [c addSubview:chip];
    [c addSubview:name];
    if (size != 0) [c addSubview:sub];
    NSMutableArray *cs = [@[
        [card.topAnchor constraintEqualToAnchor:tile.topAnchor],
        [card.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor],
        [card.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],
        [card.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],
    ] mutableCopy];
    if (size == 0) {
        [cs addObjectsFromArray:@[
            [chip.topAnchor constraintEqualToAnchor:c.topAnchor constant:14],
            [chip.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:14],
            [chip.widthAnchor constraintEqualToConstant:36],
            [chip.heightAnchor constraintEqualToConstant:36],
            [name.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:14],
            [name.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-10],
            [name.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-12],
        ]];
    } else if (size == 2) {
        UIImageView *chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"
                              withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]];
        chev.tintColor = t.textMuted;
        chev.contentMode = UIViewContentModeCenter;
        chev.translatesAutoresizingMaskIntoConstraints = NO;
        [c addSubview:chev];
        [cs addObjectsFromArray:@[
            [chip.centerYAnchor constraintEqualToAnchor:c.centerYAnchor],
            [chip.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
            [chip.widthAnchor constraintEqualToConstant:46],
            [chip.heightAnchor constraintEqualToConstant:46],
            [chev.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-18],
            [chev.centerYAnchor constraintEqualToAnchor:c.centerYAnchor],
            [name.leadingAnchor constraintEqualToAnchor:chip.trailingAnchor constant:16],
            [name.trailingAnchor constraintEqualToAnchor:chev.leadingAnchor constant:-12],
            [name.bottomAnchor constraintEqualToAnchor:c.centerYAnchor constant:-1],
            [sub.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
            [sub.trailingAnchor constraintEqualToAnchor:name.trailingAnchor],
            [sub.topAnchor constraintEqualToAnchor:c.centerYAnchor constant:3],
        ]];
    } else {
        [cs addObjectsFromArray:@[
            [chip.topAnchor constraintEqualToAnchor:c.topAnchor constant:16],
            [chip.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
            [chip.widthAnchor constraintEqualToConstant:46],
            [chip.heightAnchor constraintEqualToConstant:46],
            [name.topAnchor constraintEqualToAnchor:chip.bottomAnchor constant:12],
            [name.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
            [name.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-12],
            [sub.topAnchor constraintEqualToAnchor:name.bottomAnchor constant:3],
            [sub.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
            [sub.trailingAnchor constraintEqualToAnchor:name.trailingAnchor],
            [sub.bottomAnchor constraintLessThanOrEqualToAnchor:c.bottomAnchor constant:-14],
        ]];
    }
    [NSLayoutConstraint activateConstraints:cs];
    [tile addTarget:self action:@selector(tileTapped:) forControlEvents:UIControlEventTouchUpInside];
    if ([section isEqualToString:@"Огонёк"] && CLDStreakClosed()) [self boardUp:tile];
    return tile;
}

static NSArray<NSString *> *CLDTileDefaultOrder(void) {
    return @[@"Лента", @"Чаты", @"Приватность", @"Оформление", @"Профиль", @"Сообщество",
             @"Данные и поддержка", @"Админ-панель"];
}
- (NSString *)tileKeyFor:(NSString *)section {
    if ([section hasPrefix:@"Админ-панель"]) return @"Админ-панель";
    return section;
}

- (void)addTiles {
    if (!_tiles.count) return;
    NSMutableDictionary<NSString *, NSString *> *byKey = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *keys = [NSMutableArray array];
    for (NSString *sec in _tiles) { NSString *k = [self tileKeyFor:sec]; byKey[k] = sec; [keys addObject:k]; }
    NSArray *def = CLDTileDefaultOrder();
    [keys sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSString *x, NSString *y) {
        NSUInteger ix = [def indexOfObject:x], iy = [def indexOfObject:y];
        return ix == iy ? NSOrderedSame : ix < iy ? NSOrderedAscending : NSOrderedDescending;
    }];
    NSMutableArray *ordered = [NSMutableArray array];
    BOOL material = CLDTheme.shared.design == CLDDesignMaterial;
    for (NSString *k in material ? keys : [CLDTileGrid orderedKeys:keys]) [ordered addObject:byKey[k]];
    _tiles = ordered;
    if (material) {
        NSMutableArray<UIView *> *rows = [NSMutableArray array];
        for (NSString *sec in ordered) {
            NSArray *st = [self tileStyleFor:sec];
            NSString *sym = st.firstObject, *what = st.lastObject;
            NSString *plain = [sym hasSuffix:@".fill"] ? [sym substringToIndex:sym.length - 5] : sym;
            if (![UIImage systemImageNamed:plain]) plain = sym;
            NSString *sub = what.length ? [[what substringToIndex:1].uppercaseString stringByAppendingString:[what substringFromIndex:1]] : nil;
            CLDMenuTile *r = CLDDeckRow(plain, [self tileNameFor:sec], sub, [self tileKeyFor:sec], @"chevron.right", 69);
            r.section = sec;
            [r addTarget:self action:@selector(tileTapped:) forControlEvents:UIControlEventTouchUpInside];
            [rows addObject:r];
        }
        [self.stack addArrangedSubview:CLDDeckGroup(rows)];
        return;
    }
    CLDTileGrid *grid = [[CLDTileGrid alloc] initWithKeys:keys];
    __weak typeof(self) ws = self;
    grid.makeTile = ^UIView *(NSString *k, NSInteger size) { return [ws tileFor:byKey[k] ?: k size:size]; };
    grid.onEditing = ^(BOOL on) { [ws gridEditing:on]; };
    _grid = grid;
    [self.stack addArrangedSubview:grid];
    if (grid.editing) [self gridEditing:YES];
    [self addMenuLongPress];
}

- (void)addMenuLongPress {
    if (_menuPressAdded) return;
    _menuPressAdded = YES;
    UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(menuLongPressed:)];
    g.minimumPressDuration = 0.5;
    g.delegate = self;
    [self.view addGestureRecognizer:g];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    if (![g isKindOfClass:UILongPressGestureRecognizer.class] || g.view != self.view) return YES;
    if (self.page || !_grid) return NO;
    for (UIView *v = touch.view; v && v != self.view; v = v.superview)
        if ([v isKindOfClass:CLDRowView.class] || [v isKindOfClass:UITextField.class] || v == _grid) return NO;
    return YES;
}
- (void)menuLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) [_grid setEditing:YES animated:YES];
}
- (void)gridEditing:(BOOL)on {
    if (on) {
        if (!_rightBeforeEditing) _rightBeforeEditing = self.navigationItem.rightBarButtonItem ?: (id)NSNull.null;
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:CLDL(@"Готово") style:UIBarButtonItemStyleDone
                                                                                 target:self action:@selector(endGridEditing)];
    } else if (_rightBeforeEditing) {
        self.navigationItem.rightBarButtonItem = [_rightBeforeEditing isKindOfClass:UIBarButtonItem.class] ? _rightBeforeEditing : nil;
        _rightBeforeEditing = nil;
    }
    self.search.enabled = !on;
}
- (void)endGridEditing { [_grid setEditing:NO animated:YES]; }

- (void)chooseAccentRow:(NSInteger)row {
    __weak typeof(self) ws = self; (void)ws;
    if (row < 0 || row >= (NSInteger)(sizeof kAccentOrder / sizeof kAccentOrder[0])) return;
    CLDAccent i = kAccentOrder[row];
    if (i == CLDAccentCustom) { [self pickColorForKey:@"accent.custom" title:CLDL(@"Свой акцент")]; return; }
    if ([CLDSettings.shared boolForKey:@"feature.mood"]) {
        [CLDSettings.shared setBool:NO forKey:@"feature.mood"];
        CLDThemeSetLiveAccent(nil);
    }
    CLDResetAccentMode();
    CLDSettings.shared.accent = (CLDAccent)i;
    [self rebuild]; [self applyChrome];
}

- (CLDRowView *)previewRow:(UIView *)content height:(CGFloat)h {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:nil title:nil subtitle:nil trailing:CLDTrailingNone];
    content.frame = CGRectMake(0, 0, 300, h);
    content.userInteractionEnabled = NO;
    r.below = content;
    return r;
}
- (CLDRowView *)fontPreviewRow {
    CLDTheme *t = CLDTheme.shared;
    NSArray *designs = @[UIFontDescriptorSystemDesignDefault, UIFontDescriptorSystemDesignRounded, UIFontDescriptorSystemDesignSerif, UIFontDescriptorSystemDesignMonospaced];
    NSInteger fam = [CLDSettings.shared integerForKey:@"font.family"];
    UIFont *(^face)(CGFloat, UIFontWeight) = ^UIFont *(CGFloat sz, UIFontWeight w) {
        UIFont *active = CLDModFont(sz, w);
        if (active) return active;
        UIFontDescriptor *d = [[UIFont systemFontOfSize:sz weight:w].fontDescriptor fontDescriptorWithDesign:fam >= 0 && fam < (NSInteger)designs.count ? designs[fam] : UIFontDescriptorSystemDesignDefault];
        return d ? [UIFont fontWithDescriptor:d size:sz] : [UIFont systemFontOfSize:sz weight:w];
    };
    UIView *box = [UIView new];
    UILabel *big = [UILabel new];
    big.text = @"Nox";
    big.font = face(30, UIFontWeightBold);
    big.textColor = t.textPrimary;
    big.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *line = [UILabel new];
    line.text = CLDL(@"Съешь же ещё этих мягких французских булок");
    line.font = face(15, UIFontWeightRegular);
    line.textColor = t.textMuted;
    line.numberOfLines = 0;
    line.lineBreakMode = NSLineBreakByWordWrapping;
    line.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:big];
    [box addSubview:line];
    [NSLayoutConstraint activateConstraints:@[
        [big.topAnchor constraintEqualToAnchor:box.topAnchor constant:4],
        [big.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:4],
        [big.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-4],
        [line.topAnchor constraintEqualToAnchor:big.bottomAnchor constant:6],
        [line.leadingAnchor constraintEqualToAnchor:big.leadingAnchor],
        [line.trailingAnchor constraintEqualToAnchor:big.trailingAnchor],
        [line.bottomAnchor constraintLessThanOrEqualToAnchor:box.bottomAnchor constant:-4],
    ]];
    return [self previewRow:box height:90];
}
- (void)refreshAppearance {
    [self applyChrome];
    [self rebuild];
}

- (UIImage *)menuCat {
    static UIImage *img;
    if (!img) img = [UIImage imageWithData:[NSData dataWithBytesNoCopy:(void *)cld_preview_avatar_jpg length:sizeof cld_preview_avatar_jpg freeWhenDone:NO]];
    return img;
}
- (CLDRowView *)phonePreviewRow {
    CLDPhoneArt *a = [CLDPhoneArt art];
    a.avatar = [self menuCat];
    return [self previewRow:a height:250];
}
- (NSString *)frameName:(NSString *)frame {
    return CLDAvatarFrameName(frame) ?: CLDL(@"нет");
}

- (void)pickWardrobeFrame {
    NSString *uid = CLDRegistry.shared.currentUID;
    NSArray *ids = [CLDRegistry.shared frameIDsForUID:uid];
    NSMutableArray *labels = [NSMutableArray arrayWithObject:CLDL(@"Без рамки")];
    NSMutableArray *images = [NSMutableArray arrayWithObject:[UIImage systemImageNamed:@"circle"]];
    for (NSString *frame in ids) {
        [labels addObject:[self frameName:frame]];
        [images addObject:CLDAvatarFramePreview(CLDAvatarFrameKind(frame)) ?: [UIImage systemImageNamed:@"sparkles"]];
    }
    NSString *active = [CLDRegistry.shared frameIDForUID:uid];
    NSUInteger index = active ? [ids indexOfObject:active] : NSNotFound;
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:CLDL(@"Рамки гардероба") options:labels images:images
                     selected:index == NSNotFound ? 0 : (NSInteger)index+1 onPick:^(NSInteger i) {
        if (i < 0 || i >= (NSInteger)labels.count) return;
        [ws whenNoSheet:^{
            CLDVerifyPresent(ws, ^(BOOL verified) {
                if (!verified || ![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
                CLDSocialPublishMe(@{@"framePick": i == 0 ? @"off" : ids[(NSUInteger)i - 1]}, ^(BOOL ok, NSString *msg) {
                    [ws socialDone:ok msg:msg];
                });
            });
        } tries:0];
    }];
}

static NSDictionary *CLDLookPreferences(id saved) {
    if (![saved isKindOfClass:NSDictionary.class]) return @{};
    NSArray *keys = @[@"cld.accent", @"accent.saturation", @"accent.custom", @"accent.scene",
                      @"avatar.shape", @"avatar.spin", @"avatar.spinSpeed", @"font.family", @"font.custom", @"font.scalePct",
                      @"feature.globalFont", @"feature.oledShift", @"cld.compactOLED", @"cld.reduceMotion",
                      @"ui.pattern", @"profile.bannerFit", @"profile.bannerShade"];
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    for (NSString *key in keys) {
        id value = saved[key];
        Class type = NSNumber.class;
        if ([key isEqualToString:@"accent.scene"]) type = NSDictionary.class;
        else if ([@[@"accent.custom", @"font.custom"] containsObject:key]) type = NSString.class;
        if ([value isKindOfClass:type]) result[key] = value;
    }
    return result;
}

static NSArray<NSString *> *CLDLookGrantedOrder(NSArray *order, NSArray<NSString *> *granted) {
    NSMutableOrderedSet<NSString *> *allowed = [NSMutableOrderedSet orderedSet];
    for (id bid in order) {
        if (allowed.count >= 29) break;
        if ([bid isKindOfClass:NSString.class] && [granted containsObject:bid]) [allowed addObject:bid];
    }
    return allowed.array;
}

static NSString *CLDLookStorage(NSString *uid) {
    return [@"cld.appearance." stringByAppendingString:uid.length ? uid : @"local"];
}

static NSDictionary *CLDLookSlots(NSString *uid) {
    id saved = [CLDSettings.shared objectForKey:CLDLookStorage(uid)];
    return [saved isKindOfClass:NSDictionary.class] ? saved : @{};
}

static NSString *CLDLookTitle(NSDictionary *look, NSString *slot) {
    id title = look[@"title"];
    if ([title isKindOfClass:NSString.class] && [title length]) return title;
    return [NSString stringWithFormat:@"%@ %@", CLDLocalized(@"Look", @"Образ", @"コーデ"), slot];
}

- (BOOL)lookAccountIsCurrent:(NSString *)uid {
    if ([(uid ?: @"") isEqualToString:(CLDRegistry.shared.currentUID ?: @"")]) return YES;
    [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"TikTok account changed",
        @"Аккаунт TikTok сменился", @"TikTokアカウントが切り替わりました")];
    return NO;
}

- (void)storeProfileLook:(NSDictionary *)look slot:(NSString *)slot forUID:(NSString *)uid {
    if (![self lookAccountIsCurrent:uid]) return;
    NSMutableDictionary *slots = [CLDLookSlots(uid) mutableCopy];
    if (look) slots[slot] = look;
    else [slots removeObjectForKey:slot];
    [CLDSettings.shared setObject:slots forKey:CLDLookStorage(uid)];
    [CLDSettings.shared flush];
    [self rebuild];
}

- (void)nameProfileLook:(NSDictionary *)existing slot:(NSString *)slot forUID:(NSString *)uid rename:(BOOL)rename {
    if (![self lookAccountIsCurrent:uid]) return;
    NSString *fallback = CLDLookTitle(existing, slot);
    [CLDSheet showTextFieldFrom:self title:rename ? CLDLocalized(@"Rename look", @"Переименовать образ", @"コーデ名を変更")
                                                 : CLDLocalized(@"Save current look", @"Сохранить текущий образ", @"現在のコーデを保存")
                     placeholder:fallback text:existing ? fallback : nil onDone:^(NSString *name) {
        if (![self lookAccountIsCurrent:uid]) return;
        if (name.length > 32) name = [name substringToIndex:[name rangeOfComposedCharacterSequenceAtIndex:32].location];
        NSMutableDictionary *look = rename ? [existing mutableCopy] : [NSMutableDictionary dictionary];
        look[@"title"] = name.length ? name : fallback;
        if (!rename) {
            look[@"prefs"] = CLDLookPreferences([CLDSettings.shared exportAll]);
            if (uid.length) {
                CLDRegistry *registry = CLDRegistry.shared;
                look[@"frame"] = [registry frameIDForUID:uid] ?: @"off";
                NSArray *granted = [registry badgesForUID:uid];
                if (granted.count) look[@"badgeOrder"] = CLDLookGrantedOrder([registry styleForUID:uid].badgeIDs, granted);
                NSArray *palettes = [registry nicknamePalettesForUID:uid];
                if (palettes.count || !registry.nickGradientOn) {
                    look[@"gradient"] = registry.pickedGradient ?: @"";
                    look[@"gradientOn"] = @(registry.nickGradientOn);
                }
            }
        }
        [self storeProfileLook:look slot:slot forUID:uid];
        [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDLocalized(@"Look saved", @"Образ сохранён", @"コーデを保存しました") subtitle:nil];
    }];
}

- (void)applyProfileLook:(NSDictionary *)look forUID:(NSString *)uid verify:(BOOL)mayVerify {
    if (![self lookAccountIsCurrent:uid]) return;
    CLDRegistry *registry = CLDRegistry.shared;
    NSMutableDictionary *prefs = [CLDLookPreferences(look[@"prefs"]) mutableCopy];
    NSMutableDictionary *profile = [NSMutableDictionary dictionary];
    BOOL missing = NO;
    if (prefs[@"font.custom"] && !CLDFontURLForFile(prefs[@"font.custom"], NO)) {
        [prefs removeObjectForKey:@"font.custom"];
        if ([prefs[@"font.family"] integerValue] == 4) [prefs removeObjectForKey:@"font.family"];
        missing = YES;
    }
    NSString *frame = [look[@"frame"] isKindOfClass:NSString.class] ? look[@"frame"] : nil;
    if (uid.length && frame.length && ![frame isEqualToString:[registry frameIDForUID:uid] ?: @"off"]) {
        if ([frame isEqualToString:@"off"] || [[registry frameIDsForUID:uid] containsObject:frame]) profile[@"framePick"] = frame;
        else missing = YES;
    }
    id savedOrder = look[@"badgeOrder"];
    if (uid.length && [savedOrder isKindOfClass:NSArray.class]) {
        NSArray *order = CLDLookGrantedOrder(savedOrder, [registry badgesForUID:uid]);
        if (order.count != [savedOrder count]) missing = YES;
        order = [order arrayByAddingObject:@"_v"];
        if (![order isEqual:CLDSocialMe(uid)[@"order"]]) profile[@"order"] = order;
    }
    NSString *palette = [look[@"gradient"] isKindOfClass:NSString.class] ? look[@"gradient"] : @"";
    BOOL hasPaletteSettings = uid.length && [look[@"gradientOn"] isKindOfClass:NSNumber.class];
    BOOL enabled = hasPaletteSettings && [look[@"gradientOn"] boolValue];
    NSArray *palettes = uid.length && enabled ? [registry nicknamePalettesForUID:uid] : @[];
    BOOL canUsePalette = hasPaletteSettings && (!enabled || (palettes.count && (!palette.length ||
                                               [[palettes valueForKey:@"bid"] containsObject:palette])));
    if (hasPaletteSettings && enabled && !canUsePalette) missing = YES;
    void (^finish)(void) = ^{
        if (![self lookAccountIsCurrent:uid]) return;
        BOOL fontChanged = NO;
        for (NSString *key in @[@"font.custom", @"font.family", @"font.scalePct", @"feature.globalFont"]) {
            if (prefs[key] && ![prefs[key] isEqual:[CLDSettings.shared objectForKey:key]]) fontChanged = YES;
        }
        if (prefs[@"cld.accent"] && !prefs[@"accent.scene"]) CLDResetAccentMode();
        [CLDSettings.shared importAll:prefs];
        if (canUsePalette) [registry setNicknamePalette:enabled ? palette : nil enabled:enabled];
        [CLDSettings.shared flush];
        [self refreshAppearance];
        [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDLocalized(@"Look applied", @"Образ применён", @"コーデを適用しました")
            subtitle:missing ? CLDLocalized(@"Unavailable items skipped", @"Недоступные элементы оформления пропущены",
                                           @"利用できない項目はスキップしました") :
                fontChanged ? CLDLocalized(@"Font changes apply on restart", @"Шрифт применится после перезапуска",
                                          @"フォントは再起動後に適用されます") : nil];
    };
    if (!profile.count) { finish(); return; }
    void (^verifyAndApply)(void) = ^{
        [self whenNoSheet:^{
            CLDVerifyPresent(self, ^(BOOL verified) {
                if (verified) [self applyProfileLook:look forUID:uid verify:NO];
            });
        } tries:0];
    };
    if (mayVerify && !CLDVerifyToken(uid).length && (profile[@"framePick"] || CLDVerifyAvailable())) {
        verifyAndApply();
        return;
    }
    CLDSocialPublishMe(profile, ^(BOOL ok, NSString *message) {
        if (![self lookAccountIsCurrent:uid]) return;
        if (ok) finish();
        else if (mayVerify && CLDSocialNeedsVerify()) verifyAndApply();
        else [self socialDone:ok msg:message];
    });
}

- (void)appearancePresets {
    NSString *uid = [CLDRegistry.shared.currentUID copy];
    NSDictionary *slots = CLDLookSlots(uid);
    NSArray<NSString *> *keys = @[@"1", @"2", @"3"];
    NSMutableArray<NSString *> *labels = [NSMutableArray array];
    for (NSString *key in keys) {
        id look = slots[key];
        [labels addObject:[look isKindOfClass:NSDictionary.class] ? CLDLookTitle(look, key) :
            [NSString stringWithFormat:CLDLocalized(@"Save look %@", @"Сохранить образ %@", @"コーデ%@を保存"), key]];
    }
    [CLDSheet showActionsFrom:self title:CLDLocalized(@"Saved looks", @"Сохранённые образы", @"保存済みコーデ")
                     subtitle:CLDLocalized(@"Theme, frame, badges and nickname", @"Тема, рамка, бейджи и ник",
                                           @"テーマ、フレーム、バッジ、名前")
                      actions:labels symbols:@[@"1.circle", @"2.circle", @"3.circle"] destructive:-1 onPick:^(NSInteger index) {
        if (index < 0 || index >= (NSInteger)keys.count || ![self lookAccountIsCurrent:uid]) return;
        NSString *key = keys[(NSUInteger)index];
        id current = CLDLookSlots(uid)[key];
        if (![current isKindOfClass:NSDictionary.class]) {
            [self nameProfileLook:nil slot:key forUID:uid rename:NO];
            return;
        }
        [CLDSheet showActionsFrom:self title:CLDLookTitle(current, key) subtitle:nil
                          actions:@[CLDL(@"Применить"),
                                    CLDLocalized(@"Replace with current look", @"Заменить текущим образом", @"現在のコーデで上書き"),
                                    CLDLocalized(@"Rename", @"Переименовать", @"名前を変更"), CLDL(@"Удалить")]
                          symbols:@[@"checkmark", @"arrow.triangle.2.circlepath", @"pencil", @"trash"] destructive:3 onPick:^(NSInteger action) {
            switch (action) {
                case 0: [self applyProfileLook:current forUID:uid verify:YES]; break;
                case 1: [self nameProfileLook:current slot:key forUID:uid rename:NO]; break;
                case 2: [self nameProfileLook:current slot:key forUID:uid rename:YES]; break;
                case 3: [self storeProfileLook:nil slot:key forUID:uid]; break;
            }
        }];
    }];
}

- (void)showWardrobe {
    __weak typeof(self) ws = self;
    CLDPresentProfileWardrobe(self, [UIImage imageNamed:@"cld_logo"], ^{ [ws pickMyGradient]; },
                             ^{ [ws appearancePresets]; }, ^{ [ws rebuild]; });
}

- (void)showFeedPresets {
    NSArray *keys = @[@"perf.mode", @"video.ambient", @"video.antiHDR", @"feed.scrollAnim", @"fun.motionBlur", @"feature.autoScroll"];
    NSArray *labels = @[CLDL(@"Экономный"), CLDL(@"Кино"), CLDL(@"Мой пресет"), CLDL(@"Запомнить текущие настройки")];
    CLDSettings *settings = CLDSettings.shared;
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Пресеты ленты") subtitle:CLDL(@"Свет, движение и автопрокрутка")
                      actions:labels symbols:@[@"battery.50percent", @"film", @"slider.horizontal.3", @"square.and.arrow.down"]
                  destructive:-1 onPick:^(NSInteger i) {
        if (i == 3) {
            NSDictionary *values = [settings exportAll];
            NSMutableDictionary *preset = [NSMutableDictionary dictionary];
            for (NSString *key in keys) if (values[key]) preset[key] = values[key];
            [settings setObject:preset forKey:@"cld.customFeedPreset"];
            [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDL(@"Пресет сохранён") subtitle:nil];
            return;
        }
        if (i < 0 || i > 2) return;
        NSArray *automatic = i == 0 ? @[@YES, @NO, @YES, @0, @NO, @NO] : @[@NO, @YES, @NO, @0, @NO, @NO];
        NSDictionary *preset = i == 2 ? [settings objectForKey:@"cld.customFeedPreset"] :
            [NSDictionary dictionaryWithObjects:automatic forKeys:keys];
        if (![preset isKindOfClass:NSDictionary.class] || !preset.count) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Сначала сохрани свой пресет")];
            return;
        }
        NSMutableDictionary *changes = [NSMutableDictionary dictionary];
        for (NSString *key in keys) if ([preset[key] isKindOfClass:NSNumber.class]) changes[key] = preset[key];
        [settings importAll:changes];
        [settings flush];
        [ws rebuild];
    }];
}

- (CLDRowView *)avatarPreviewRow {
    CLDAvatarArt *a = [CLDAvatarArt art];
    a.picture = [self menuCat];
    a.frameKind = CLDAvatarFrameKind([CLDRegistry.shared frameIDForUID:[CLDRegistry.shared currentUID]]);
    return [self previewRow:a height:150];
}
- (CLDRowView *)catPreviewRow {
    UIImageView *iv = [[UIImageView alloc] initWithImage:[self menuCat]];
    iv.contentMode = UIViewContentModeScaleAspectFill;
    iv.clipsToBounds = YES;
    iv.layer.cornerRadius = 28;
    iv.layer.cornerCurve = kCACornerCurveContinuous;
    CLDRowView *r = [self previewRow:iv height:190];
    r.accessibilityLabel = CLDL(@"Коты и кошки подписчиков ✅");
    __weak typeof(self) ws = self;
    r.onTap = ^{ [ws showCat]; };
    return r;
}
- (CLDRowView *)accentPreviewRow {
    CLDTheme *t = CLDTheme.shared;
    UIColor *acc = t.accentBright;
    UIView *box = [UIView new];
    UILabel *btn = [UILabel new];
    btn.text = CLDL(@"Подписаться");
    btn.font = [t bodyFontOfSize:14 weight:UIFontWeightSemibold];
    btn.textAlignment = NSTextAlignmentCenter;
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [acc getRed:&r green:&g blue:&b alpha:&a];
    btn.textColor = (r * 299 + g * 587 + b * 114) / 1000 > 0.59 ? [UIColor colorWithRed:0.11 green:0.17 blue:0.14 alpha:1] : UIColor.whiteColor;
    btn.backgroundColor = acc;
    btn.layer.cornerRadius = 18;
    btn.layer.masksToBounds = YES;
    btn.frame = CGRectMake(0, 10, 132, 36);
    UILabel *chip = [UILabel new];
    chip.text = CLDL(@"Для вас");
    chip.font = [t bodyFontOfSize:13 weight:UIFontWeightMedium];
    chip.textAlignment = NSTextAlignmentCenter;
    chip.textColor = t.textPrimary;
    chip.backgroundColor = [acc colorWithAlphaComponent:0.24];
    chip.layer.cornerRadius = 8;
    chip.layer.masksToBounds = YES;
    chip.frame = CGRectMake(144, 14, 76, 28);
    UIImageView *heart = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"heart.fill" withConfiguration:
                          [UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightRegular]]];
    heart.tintColor = acc;
    heart.contentMode = UIViewContentModeCenter;
    heart.frame = CGRectMake(232, 8, 40, 40);
    for (UIView *v in @[btn, chip, heart]) [box addSubview:v];
    return [self previewRow:box height:56];
}

- (CLDRowView *)tilesRow:(NSString *)symbol title:(NSString *)title choice:(CLDTileChoice *)c {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:nil trailing:CLDTrailingNone];
    r.below = c;
    return r;
}
static UIImage *CLDSwatchImage(UIColor *c, BOOL rainbow) {
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(40, 40)] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        if (!rainbow) { [c setFill]; UIRectFill(CGRectMake(0, 0, 40, 40)); return; }
        for (int k = 0; k < 48; k++) {
            UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(20, 20) radius:16.5
                                                           startAngle:k * M_PI / 24 - M_PI_2 endAngle:(k + 1.08) * M_PI / 24 - M_PI_2 clockwise:YES];
            arc.lineWidth = 7;
            CGFloat h = k / 48.0 * 6, x = 1 - fabs(fmod(h, 2) - 1), r = 0, g = 0, b = 0;
            switch ((int)h) { case 0: r = 1; g = x; break; case 1: r = x; g = 1; break; case 2: g = 1; b = x; break;
                              case 3: g = x; b = 1; break; case 4: r = x; b = 1; break; default: r = 1; b = x; break; }
            CGContextSetRGBStrokeColor(ctx.CGContext, r, g, b, 1);
            [arc stroke];
        }
        if (c) { [c setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.5, 10.5, 19, 19)] fill]; }
    }];
}
- (CLDRowView *)accentTilesRow {
    NSArray<UIColor *> *sw = [self accentSwatches];
    NSUInteger n = sizeof kAccentOrder / sizeof kAccentOrder[0];
    NSMutableArray *imgs = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        BOOL custom = kAccentOrder[i] == CLDAccentCustom;
        UIColor *c = i < sw.count ? sw[i] : CLDTheme.shared.accentBright;
        [imgs addObject:CLDSwatchImage(custom && ![CLDSettings.shared objectForKey:@"accent.custom"] ? nil : c, custom)];
    }
    NSInteger selected = CLDMultiAccentEnabled() ? -1 : CLDAccentRow(CLDSettings.shared.accent);
    CLDTileChoice *dots = [[CLDTileChoice alloc] initWithImages:imgs labels:@[] chosen:selected tile:CGSizeMake(40, 40)];
    dots.dots = YES;
    __weak typeof(self) ws = self;
    dots.onPick = ^(NSInteger i) { dispatch_async(dispatch_get_main_queue(), ^{ [ws chooseAccentRow:i]; }); };
    return [self tilesRow:@"paintpalette" title:CLDL(@"Акцент") choice:dots];
}
static BOOL CLDAppSupportsAlternateIcons(void) {
    __block BOOL supported;
    CLDWithInstalledBundleIdentity(^{ supported = UIApplication.sharedApplication.supportsAlternateIcons; });
    return supported;
}

- (CLDRowView *)iconTilesRow {
    __weak typeof(self) ws = self;
    if (CLDTheme.shared.hub || !CLDAppSupportsAlternateIcons())
        return [self valueRow:@"app.badge" title:CLDL(@"Иконка") value:[self appIconName] tap:^{ [ws pickAppIcon]; }];
    CLDTileChoice *tiles = [[CLDTileChoice alloc] initWithImages:[self iconPreviewsOfSize:52] labels:[self appIconNames]
                                                          chosen:(NSInteger)[[self appIconIDs] indexOfObject:[self currentIconID]] tile:CGSizeMake(80, 96)];
    tiles.onPick = ^(NSInteger i) { [ws applyAppIconAtIndex:i]; };
    return [self tilesRow:@"app.badge" title:CLDL(@"Иконка") choice:tiles];
}
- (void)previewEditorForFontFamily:(NSInteger)family bundled:(NSString *)bundled imported:(NSURL *)imported {
    __weak typeof(self) ws = self;
    [self whenNoSheet:^{ [ws presentFontPreviewForFamily:family bundled:bundled imported:imported]; } tries:0];
}

- (void)presentFontPreviewForFamily:(NSInteger)family bundled:(NSString *)bundled imported:(NSURL *)imported {
    NSString *file = family == 4 ? (bundled.length ? [NSString stringWithFormat:@"KyoTok-%@.ttf", bundled] : [self customFontName]) : nil;
    NSURL *source = imported ?: CLDFontURLForFile(file, NO);
    NSURL *bold = imported ? nil : CLDFontURLForFile(file, YES);
    NSString *name = imported ? CLDFontDisplayName(imported.lastPathComponent) :
        (family == 4 && file.length ? CLDFontDisplayName(file) : [self nameIn:[self fontFamilyNames] at:family]);
    __weak typeof(self) ws = self;
    BOOL shown = CLDPresentFontPreview(self, name, family, source, bold, [self fontScalePct], ^BOOL(NSInteger percent) {
        NSString *selected = imported ? [ws installImportedFont:imported] : file;
        return CLDApplyFontSelection(family, selected, percent);
    }, ^{
        [ws rebuild];
        [ws askFontRestart];
    });
    if (!shown) [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Шрифт не загрузился")];
}

- (CLDRowView *)fontFamilyRow {
    NSArray *names = [self fontFamilyNames];
    NSInteger selected = [CLDSettings.shared integerForKey:@"font.family"];
    __weak typeof(self) ws = self;
    return [self valueRow:@"character" title:CLDL(@"Семейство") value:[self nameIn:names at:selected] tap:^{
        [CLDSheet showOptionsFrom:ws title:CLDL(@"Семейство") options:names swatches:nil selected:selected onPick:^(NSInteger i) {
            if (i >= 0 && i < (NSInteger)names.count) [ws previewEditorForFontFamily:i bundled:nil imported:nil];
        }];
    }];
}
- (CLDRowView *)shapeTilesRow {
    UIColor *c = CLDTheme.shared.accentBright;
    NSMutableArray *imgs = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self avatarShapeNames].count; i++) [imgs addObject:[CLDShapes avatarPreviewForShape:(NSInteger)i side:44 color:c]];
    CLDTileChoice *tiles = [[CLDTileChoice alloc] initWithImages:imgs labels:[self avatarShapeNames] chosen:[CLDSettings.shared integerForKey:@"avatar.shape"] tile:CGSizeMake(84, 90)];
    __weak typeof(self) ws = self;
    tiles.onPick = ^(NSInteger i) {
        [CLDSettings.shared setInteger:i forKey:@"avatar.shape"];
        [CLDSettings.shared setBool:YES forKey:kFlagAvatarShape];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws rebuild]; });
    };
    return [self tilesRow:@"square.on.circle" title:CLDL(@"Форма") choice:tiles];
}

- (CLDRowView *)choiceRow:(NSString *)symbol title:(NSString *)title key:(NSString *)key labels:(NSArray<NSString *> *)labels {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:nil trailing:CLDTrailingNone];
    r.settingsIdentifier = [@"setting:" stringByAppendingString:key];
    NSInteger cur = MAX(0, MIN((NSInteger)labels.count - 1, [CLDSettings.shared integerForKey:key]));
    CLDSegments *seg = [[CLDSegments alloc] initWithLabels:labels chosen:cur];
    seg.onPick = ^(NSInteger i) { [CLDSettings.shared setInteger:i forKey:key]; };
    r.below = seg;
    __weak typeof(self) ws = self;
    __weak CLDSegments *weakSegments = seg;
    r.onTap = ^{
        [CLDSheet showOptionsFrom:ws title:title options:labels swatches:nil
            selected:[CLDSettings.shared integerForKey:key] onPick:^(NSInteger i) {
                if (i < 0 || i >= (NSInteger)labels.count) return;
                [CLDSettings.shared setInteger:i forKey:key];
                weakSegments.chosen = i;
            }];
    };
    return r;
}
- (void)pickDownloadChoice:(NSString *)key title:(NSString *)title {
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:title options:CLDDownloadChoices(key) swatches:nil
                     selected:[CLDSettings.shared integerForKey:key] onPick:^(NSInteger i) {
        [CLDSettings.shared setInteger:i forKey:key];
        [ws rebuild];
    }];
}

- (void)boardUp:(UIView *)tile {
    CLDPlankHost *host = [CLDPlankHost new];
    host.userInteractionEnabled = NO;
    host.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:host];
    UIView *a = CLDPlank(-0.22), *b = CLDPlank(0.18);
    [host addSubview:a];
    [host addSubview:b];
    UILabel *sign = [UILabel new];
    sign.text = CLDL(@"На ремонте");
    sign.font = [CLDTheme.shared displayFontOfSize:13 weight:UIFontWeightHeavy];
    sign.textColor = [CLDTheme colorFromHex:0x3B2410];
    sign.textAlignment = NSTextAlignmentCenter;
    sign.backgroundColor = [CLDTheme colorFromHex:0xF2C94C];
    sign.layer.cornerRadius = 6;
    sign.layer.masksToBounds = YES;
    sign.translatesAutoresizingMaskIntoConstraints = NO;
    [host addSubview:sign];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [NSLayoutConstraint activateConstraints:@[
        [host.topAnchor constraintEqualToAnchor:tile.topAnchor],
        [host.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor],
        [host.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],
        [host.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],
        [a.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [a.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:-14],
        [a.widthAnchor constraintEqualToAnchor:host.widthAnchor multiplier:1.08],
        [a.heightAnchor constraintEqualToConstant:24],
        [b.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [b.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:22],
        [b.widthAnchor constraintEqualToAnchor:host.widthAnchor multiplier:1.08],
        [b.heightAnchor constraintEqualToConstant:24],
        [sign.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [sign.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:4],
        [sign.widthAnchor constraintEqualToConstant:108],
        [sign.heightAnchor constraintEqualToConstant:26],
    ]];
    tile.clipsToBounds = YES;
    tile.layer.cornerRadius = 24;
    tile.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", CLDL(@"Огонёк"), CLDL(@"На ремонте")];
}

- (void)streakClosedTapped:(UIView *)tile {
    [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeError];
    CAKeyframeAnimation *shake = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    shake.values = @[@0, @-8, @8, @-5, @5, @0];
    shake.duration = 0.35;
    [tile.layer addAnimation:shake forKey:@"cld.shake"];
    [CLDSheet showActionsFrom:self title:CLDL(@"Огонёк на ремонте")
                     subtitle:CLDL(@"Раздел временно закрыт: продление огоньков переделывается. Пока он закрыт, мод ничего не отправляет.")
                      actions:@[CLDL(@"Понятно")] symbols:@[@"hammer.fill"] destructive:-1 onPick:^(__unused NSInteger i) {}];
}

- (void)tileTapped:(CLDMenuTile *)tile {
    if (_grid.editing) return;
    [self openSection:tile.section from:tile];
}
- (void)openSection:(NSString *)section from:(UIView *)tile {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if ([section isEqualToString:@"Огонёк"] && CLDStreakClosed()) { [self streakClosedTapped:tile]; return; }
    if ([section hasPrefix:@"Админ-панель"]) { [self.navigationController pushViewController:[CLDAdminViewController new] animated:YES]; return; }
    CLDSettingsViewController *pg = [CLDSettingsViewController new];
    pg.page = CLDMenuSection(section);
    pg.uiSnapshot = self.uiSnapshot;
    pg.contextAweme = self.contextAweme;
    [self.navigationController pushViewController:pg animated:YES];
}

- (CLDRowView *)valueRow:(NSString *)symbol title:(NSString *)title value:(NSString *)value tap:(void(^)(void))tap {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:nil trailing:CLDTrailingValueChevron];
    r.value = value; r.onTap = tap;
    r.preview = [self previewForTitle:title];
    return r;
}

#pragma mark - Мини-превью (0.70)

static UIColor *CLDHexColor(NSString *h) {
    if (![h isKindOfClass:NSString.class]) return nil;
    NSString *s = [h hasPrefix:@"#"] ? [h substringFromIndex:1] : h;
    unsigned v = 0;
    if (s.length != 6 || ![[NSScanner scannerWithString:s] scanHexInt:&v]) return nil;
    return [CLDTheme colorFromHex:v];
}

- (UIView *)previewForTitle:(NSString *)title {
    CLDTheme *t = CLDTheme.shared;
    UIColor *acc = t.accentBright, *muted = [t.textMuted colorWithAlphaComponent:0.55], *plate = t.surface2;
    if ([title isEqualToString:CLDL(@"Анимация листания")]) {
        NSInteger mode = [CLDSettings.shared storedIntegerForKey:@"feed.scrollAnim"];
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGFloat w = 14, h = r.size.height - 4, cx = r.size.width / 2;
            if (mode == 1) {
                [[muted colorWithAlphaComponent:0.5] setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - w / 2 - 3, 2, w, h) cornerRadius:3] fill];
                [acc setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - w / 2 + 3, 2 + h * 0.35, w, h * 0.65) cornerRadius:3] fill];
            } else if (mode == 2) {
                UIBezierPath *a = [UIBezierPath bezierPath];
                [a moveToPoint:CGPointMake(cx - 13, 4)]; [a addLineToPoint:CGPointMake(cx, 2)];
                [a addLineToPoint:CGPointMake(cx, r.size.height - 2)]; [a addLineToPoint:CGPointMake(cx - 13, r.size.height - 4)]; [a closePath];
                [[muted colorWithAlphaComponent:0.6] setFill]; [a fill];
                UIBezierPath *b = [UIBezierPath bezierPath];
                [b moveToPoint:CGPointMake(cx, 2)]; [b addLineToPoint:CGPointMake(cx + 13, 4)];
                [b addLineToPoint:CGPointMake(cx + 13, r.size.height - 4)]; [b addLineToPoint:CGPointMake(cx, r.size.height - 2)]; [b closePath];
                [acc setFill]; [b fill];
            } else if (mode == 3) {
                [[muted colorWithAlphaComponent:0.55] setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - w / 2 - 3, 2, w, h * 0.62) cornerRadius:3] fill];
                [acc setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - w / 2 + 3, 2 + h * 0.38, w, h * 0.62) cornerRadius:3] fill];
            } else {
                [acc setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - w / 2, 2, w, h) cornerRadius:3] fill];
            }
        }];
    }
    if ([title isEqualToString:CLDL(@"Кнопка «+»")]) {
        NSInteger mode = [CLDSettings.shared integerForKey:@"tabbar.plus"];
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            [[muted colorWithAlphaComponent:0.25] setStroke];
            UIBezierPath *ph = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 6, 0.5) cornerRadius:5];
            ph.lineWidth = 1; [ph stroke];
            CGRect cap = CGRectMake(9, r.size.height - 8, r.size.width - 18, 5);
            [plate setFill]; [[UIBezierPath bezierPathWithRoundedRect:cap cornerRadius:2.5] fill];
            NSInteger dots = mode == 0 ? 4 : 4;
            CGFloat step = cap.size.width / (mode == 0 ? 5 : 4);
            [muted setFill];
            for (NSInteger i = 0, k = 0; i < (mode == 0 ? 5 : 4); i++) {
                CGFloat x = cap.origin.x + step * (i + 0.5);
                if (mode == 0 && i == 2) {
                    [acc setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x - 2.5, cap.origin.y - 0.5, 5, 6) cornerRadius:1.5] fill]; [muted setFill];
                    continue;
                }
                if (k++ >= dots) break;
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 1.2, cap.origin.y + 1.3, 2.4, 2.4)] fill];
            }
            if (mode >= 2) {
                CGFloat x = mode == 2 ? 10 : r.size.width - 15;
                [acc setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, 6, 5, 5)] fill];
            }
        }];
    }
    if ([title isEqualToString:CLDL(@"Акцент")]) {
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            [t.accentPillBg setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 6, r.size.width - 8, 14) cornerRadius:7] fill];
            [acc setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6, 8, 10, 10)] fill];
            [t.accentPillFg setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(19, 11.5, r.size.width - 28, 3) cornerRadius:1.5] fill];
        }];
    }
    if ([title isEqualToString:CLDL(@"Форма")]) {
        NSInteger shape = [CLDSettings.shared integerForKey:@"avatar.shape"];
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGRect a = CGRectMake((r.size.width - 22) / 2, 2, 22, 22);
            [[acc colorWithAlphaComponent:0.35] setFill];
            UIBezierPath *p = [CLDShapes avatarPathForShape:shape inRect:a];
            [p fill];
            [acc setStroke]; p.lineWidth = 1.5; [p stroke];
        }];
    }
    if ([title isEqualToString:CLDL(@"Рамка аватара")]) {
        NSInteger kind = [CLDSettings.shared integerForKey:@"avatar.frame"];
        UIImage *img = kind > 0 ? CLDAvatarFramePreview(kind) : nil;
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGRect a = CGRectMake((r.size.width - 16) / 2, 9, 16, 16);
            [[acc colorWithAlphaComponent:0.45] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:a] fill];
            if (img && kind > 100) [img drawInRect:a];
            else if (img) {
                CGFloat w = 24, h = w * img.size.height / MAX(1, img.size.width);
                [img drawInRect:CGRectMake((r.size.width - w) / 2, MAX(0, 13 - h * 0.75), w, h)];
            }
        }];
    }
    if ([title isEqualToString:CLDL(@"Цвет ника")]) {
        UIColor *nick = CLDHexColor(CLDSocialMe([CLDRegistry.shared currentUID])[@"color"]) ?: t.textPrimary;
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            NSDictionary *a = @{ NSFontAttributeName: [UIFont systemFontOfSize:15 weight:UIFontWeightBold], NSForegroundColorAttributeName: nick };
            CGSize s = [@"Aa" sizeWithAttributes:a];
            [@"Aa" drawAtPoint:CGPointMake((r.size.width - s.width) / 2, (r.size.height - s.height) / 2) withAttributes:a];
        }];
    }
    if ([title isEqualToString:CLDL(@"Цвет обводки")]) {
        NSString *h = [CLDSettings.shared objectForKey:@"avatar.borderColor"];
        UIColor *ring = CLDHexColor(h) ?: UIColor.blackColor;
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            CGRect a = CGRectMake((r.size.width - 20) / 2, 3, 20, 20);
            [[acc colorWithAlphaComponent:0.35] setFill]; [[UIBezierPath bezierPathWithOvalInRect:a] fill];
            [ring setStroke];
            UIBezierPath *p = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(a, 1, 1)]; p.lineWidth = 2.5; [p stroke];
            [[t.textMuted colorWithAlphaComponent:0.4] setStroke];
            UIBezierPath *o = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(a, -0.5, -0.5)]; o.lineWidth = 0.5; [o stroke];
        }];
    }
    if ([title isEqualToString:CLDL(@"Порядок бейджей")]) {
        NSArray<CLDBadgeDef *> *defs = [CLDRegistry.shared badgeDefsForUID:[CLDRegistry.shared currentUID]];
        NSArray *order = CLDSocialMe([CLDRegistry.shared currentUID])[@"order"];
        if ([order isKindOfClass:NSArray.class]) {
            defs = [defs sortedArrayUsingComparator:^NSComparisonResult(CLDBadgeDef *x, CLDBadgeDef *y) {
                NSUInteger ix = [order indexOfObject:x.bid], iy = [order indexOfObject:y.bid];
                return ix == iy ? NSOrderedSame : ix < iy ? NSOrderedAscending : NSOrderedDescending;
            }];
        }
        if (!defs.count) return nil;
        return [CLDMiniPreview previewWithDraw:^(__unused CGContextRef c, CGRect r) {
            NSUInteger n = MIN(defs.count, (NSUInteger)4);
            CGFloat d = 10, gap = 1.5, x = r.size.width - n * d - (n - 1) * gap;
            for (NSUInteger i = 0; i < n; i++) {
                [[CLDTheme colorFromHex:defs[i].c1] setFill];
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x + i * (d + gap), (r.size.height - d) / 2, d, d)] fill];
            }
        }];
    }
    return nil;
}
- (CLDRowView *)toggleRow:(NSString *)symbol title:(NSString *)title subtitle:(NSString *)sub key:(NSString *)key {
    if ([CLDSettings.shared storedBoolForKey:key] && ![CLDSettings.shared boolForKey:key]) {
        sub = CLDPerfMode() ? CLDLocalized(@"Saved · paused by performance mode", @"Сохранено · приостановлено режимом производительности", @"保存済み・省負荷モードで停止中") :
            CLDLocalized(@"Saved · reduced motion", @"Сохранено · движение ограничено", @"保存済み・動きの軽減中");
    }
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:sub trailing:CLDTrailingToggle];
    r.settingsIdentifier = [@"setting:" stringByAppendingString:key];
    r.on = [CLDSettings.shared storedBoolForKey:key];
    if (r.on && ![CLDSettings.shared boolForKey:key])
        r.value = CLDLocalized(@"Paused", @"Приостановлено", @"一時停止中");
    __weak typeof(self) ws = self;
    r.onToggle = ^(BOOL on){
        if (on && [key isEqualToString:@"fun.proMotion"] && !CLDDeviceHas120Hz()) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws rebuild];
                [CLDSheet showActionsFrom:ws title:CLDL(@"Ваше устройство не поддерживает 120 Гц")
                                 subtitle:CLDL(@"ProMotion есть только у iPhone 13 Pro и новее Pro-моделей, iPhone 17 и iPad Pro / Air с ProMotion. На этом экране максимум 60 кадров в секунду.")
                                  actions:@[CLDL(@"Понятно")] symbols:@[@"speedometer"] destructive:-1 onPick:^(__unused NSInteger i) {}];
            });
            return;
        }
        [CLDSettings.shared setBool:on forKey:key];
        [CLDSettings.shared setObject:key forKey:@"local.lastControl"];
    };
    r.detail = [CLDTheme styled:[CLDSettingsViewController rowDetails][key]];
    __weak CLDRowView *wr = r;
    r.onInfo = ^{ [ws showDetailOf:wr]; };
    return r;
}
- (CLDRowView *)groupRow:(NSString *)name {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:@"circle" title:CLDL(name) subtitle:nil trailing:CLDTrailingNone];
    r.settingsIdentifier = name;
    r.tag = kGroupTag;
    return r;
}

- (UIView *)groupLabel:(NSString *)text {
    CLDTheme *t = CLDTheme.shared;
    UIView *wrap = [UIView new];
    UILabel *l = [UILabel new];
    l.text = text.uppercaseString;
    l.font = [t bodyFontOfSize:12 weight:UIFontWeightBold];
    l.textColor = [t.accentBright colorWithAlphaComponent:0.85];
    if (t.design == CLDDesignMaterial) {
        l.text = text;
        l.font = [t bodyFontOfSize:14 weight:UIFontWeightMedium];
        CGFloat r = 0, g = 0, b = 0, a = 1, k = 0.45;
        [t.accentBright getRed:&r green:&g blue:&b alpha:&a];
        l.textColor = [UIColor colorWithRed:r + (1 - r) * k green:g + (1 - g) * k blue:b + (1 - b) * k alpha:1];
        l.translatesAutoresizingMaskIntoConstraints = NO;
        [wrap addSubview:l];
        [NSLayoutConstraint activateConstraints:@[
            [l.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:16],
            [l.topAnchor constraintEqualToAnchor:wrap.topAnchor constant:4],
            [l.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        ]];
        return wrap;
    }
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:l];
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:10],
        [l.topAnchor constraintEqualToAnchor:wrap.topAnchor constant:4],
        [l.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor constant:-2],
    ]];
    return wrap;
}

- (void)openSub:(NSString *)name {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    CLDSettingsViewController *pg = [CLDSettingsViewController new];
    pg.page = self.page;
    pg.subpage = name;
    pg.uiSnapshot = self.uiSnapshot;
    pg.contextAweme = self.contextAweme;
    [self.navigationController pushViewController:pg animated:YES];
}
- (BOOL)addSubsectionIndex:(NSArray<CLDRowView *> *)rows {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray<CLDRowView *> *> *byName = [NSMutableDictionary dictionary];
    NSMutableArray<CLDRowView *> *lead = [NSMutableArray array];
    NSString *cur = nil;
    for (CLDRowView *r in rows) {
        if (r.tag == kGroupTag) { cur = r.settingsIdentifier; if (cur && !byName[cur]) { byName[cur] = [NSMutableArray array]; [names addObject:cur]; } continue; }
        if (cur) [byName[cur] addObject:r]; else [lead addObject:r];
    }
    NSUInteger total = rows.count, big = 0;
    for (NSString *n in names) if (byName[n].count >= 3) big++;
    if (!big || total < 7) return NO;
    if (lead.count) [self.stack addArrangedSubview:[self cardWithRows:lead]];
    NSMutableArray<CLDRowView *> *links = [NSMutableArray array];
    __weak typeof(self) ws = self;
    void (^flushLinks)(void) = ^{
        if (!links.count) return;
        [self.stack addArrangedSubview:[self cardWithRows:[links copy]]];
        [links removeAllObjects];
    };
    for (NSString *n in names) {
        NSArray<CLDRowView *> *its = byName[n];
        if (its.count < 3) {
            flushLinks();
            if (!its.count) continue;
            UIView *label = [self groupLabel:CLDL(n)];
            [self.stack addArrangedSubview:label];
            if (CLDTheme.shared.design == CLDDesignMaterial) [self.stack setCustomSpacing:8 afterView:label];
            [self.stack addArrangedSubview:[self cardWithRows:its]];
            continue;
        }
        NSMutableArray<NSString *> *what = [NSMutableArray array];
        for (CLDRowView *r in its) if (r.titleText.length && what.count < 3) [what addObject:r.titleText];
        NSString *name = CLDL(n);
        CLDRowView *link = [[CLDRowView alloc] initWithSymbol:[self symbolForGroup:name] title:name
                                                     subtitle:[what componentsJoinedByString:@", "] trailing:CLDTrailingChevron];
        link.keepsIcon = YES;
        link.onTap = ^{ [ws openSub:n]; };
        [links addObject:link];
    }
    flushLinks();
    return YES;
}
- (NSString *)symbolForGroup:(NSString *)n {
    NSDictionary<NSString *, NSString *> *m = @{
        CLDL(@"Видео"): @"play.rectangle", CLDL(@"Лента"): @"rectangle.stack", CLDL(@"Акцент"): @"paintpalette",
        CLDL(@"Вид"): @"dock.rectangle", CLDL(@"Язык"): @"globe", CLDL(@"Дизайн-система"): @"square.stack.3d.up",
        CLDL(@"Движение"): @"wind", CLDL(@"Репосты"): @"arrow.2.squarepath", CLDL(@"Скрытие интерфейса"): @"eye.slash",
        CLDL(@"Ник"): @"textformat.abc", CLDL(@"Чаты"): @"bubble.left.and.bubble.right", CLDL(@"Комментарии"): @"text.bubble",
        CLDL(@"Профиль"): @"person.crop.square", CLDL(@"Аватарка"): @"person.crop.circle", CLDL(@"Форма"): @"seal",
    };
    return m[n] ?: @"square.grid.2x2";
}

- (void)addGroupedRows:(NSArray<CLDRowView *> *)rows {
    if (self.subpage) {
        NSMutableArray<CLDRowView *> *mine = [NSMutableArray array];
        NSString *cur = nil;
        for (CLDRowView *r in rows) {
            if (r.tag == kGroupTag) { cur = r.settingsIdentifier; continue; }
            if ([cur isEqualToString:self.subpage]) [mine addObject:r];
        }
        if (mine.count) [self.stack addArrangedSubview:[self cardWithRows:mine]];
        return;
    }
    if (![self.page hasPrefix:@"fn:"] && [self addSubsectionIndex:rows]) return;
    NSMutableArray<CLDRowView *> *chunk = [NSMutableArray array];
    NSString *name = nil;
    void (^flush)(void) = ^{
        if (!chunk.count) return;
        if (name.length) {
            UIView *label = [self groupLabel:name];
            [self.stack addArrangedSubview:label];
            if (CLDTheme.shared.design == CLDDesignMaterial) [self.stack setCustomSpacing:8 afterView:label];
        }
        [self.stack addArrangedSubview:[self cardWithRows:[chunk copy]]];
        [chunk removeAllObjects];
    };
    for (CLDRowView *r in rows) {
        if (r.tag == kGroupTag) { flush(); name = r.titleText; continue; }
        [chunk addObject:r];
    }
    flush();
}

- (NSArray<CLDRowView *> *)withoutGroups:(NSArray<CLDRowView *> *)rows {
    return [rows filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(CLDRowView *r, __unused id b) { return r.tag != kGroupTag; }]];
}

- (void)pinBackLike:(UIButton *)model {
    if (!self.floatBack) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b addTarget:self action:@selector(donePage) forControlEvents:UIControlEventTouchUpInside];
        b.accessibilityLabel = CLDL(@"Назад");
        b.layer.cornerRadius = 20;
        b.layer.shadowColor = UIColor.blackColor.CGColor;
        b.layer.shadowOpacity = 0.18;
        b.layer.shadowRadius = 6;
        b.layer.shadowOffset = CGSizeMake(0, 2);
        b.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:b];
        [NSLayoutConstraint activateConstraints:@[
            [b.widthAnchor constraintEqualToConstant:44], [b.heightAnchor constraintEqualToConstant:44],
            [b.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:16],
            [b.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        ]];
        self.floatBack = b;
    }
    [self.floatBack setImage:[model imageForState:UIControlStateNormal] forState:UIControlStateNormal];
    self.floatBack.tintColor = model.tintColor;
    self.floatBack.backgroundColor = model.backgroundColor;
    self.floatBack.hidden = NO;
    [self.view bringSubviewToFront:self.floatBack];
}

- (UIView *)m3PageHeader {
    CLDTheme *t = CLDTheme.shared;
    self.navigationItem.hidesBackButton = YES;
    UIStackView *col = [UIStackView new];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 12;
    UIStackView *row = [UIStackView new];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    [back setImage:[UIImage systemImageNamed:@"arrow.left" withConfiguration:
                    [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    back.tintColor = t.textPrimary;
    back.backgroundColor = t.surface;
    back.layer.cornerRadius = 20;
    back.accessibilityLabel = CLDL(@"Назад");
    [back.widthAnchor constraintEqualToConstant:44].active = YES;
    [back.heightAnchor constraintEqualToConstant:44].active = YES;
    [back addTarget:self action:@selector(donePage) forControlEvents:UIControlEventTouchUpInside];
    [self pinBackLike:back];
    back.alpha = 0;
    back.userInteractionEnabled = NO;
    UILabel *title = [UILabel new];
    title.text = self.subpage ? CLDL(self.subpage) : [self tileNameFor:self.page];
    title.font = [t displayFontOfSize:24 weight:UIFontWeightRegular];
    title.textColor = t.textPrimary;
    title.numberOfLines = 2;
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.7;
    title.accessibilityTraits = UIAccessibilityTraitHeader;
    [row addArrangedSubview:back];
    [row addArrangedSubview:title];
    [col addArrangedSubview:row];
    NSString *what = self.subpage ? [self tileNameFor:self.page] : [self tileStyleFor:self.page].lastObject;
    if (what.length && ![self.page hasPrefix:@"fn:"]) {
        UILabel *sub = [UILabel new];
        sub.text = [what substringToIndex:1].uppercaseString.length ? [[what substringToIndex:1].uppercaseString stringByAppendingString:[what substringFromIndex:1]] : what;
        sub.font = [t bodyFontOfSize:14 weight:UIFontWeightRegular];
        sub.textColor = t.textMuted;
        sub.numberOfLines = 0;
        UIView *pad = [UIView new];
        sub.translatesAutoresizingMaskIntoConstraints = NO;
        [pad addSubview:sub];
        [NSLayoutConstraint activateConstraints:@[
            [sub.leadingAnchor constraintEqualToAnchor:pad.leadingAnchor constant:8],
            [sub.trailingAnchor constraintEqualToAnchor:pad.trailingAnchor constant:-8],
            [sub.topAnchor constraintEqualToAnchor:pad.topAnchor],
            [sub.bottomAnchor constraintEqualToAnchor:pad.bottomAnchor],
        ]];
        [col addArrangedSubview:pad];
    }
    CLDPatternBand *pattern = CLDMakePatternBand();
    if (pattern) {
        [pattern.heightAnchor constraintEqualToConstant:18].active = YES;
        [col addArrangedSubview:pattern];
    }
    return col;
}

- (UIView *)pageHeader {
    CLDTheme *t = CLDTheme.shared;
    if (t.design == CLDDesignMaterial) return [self m3PageHeader];
    self.navigationItem.hidesBackButton = NO;
    UIStackView *st = [UIStackView new];
    st.axis = UILayoutConstraintAxisVertical;
    st.alignment = UIStackViewAlignmentCenter;
    st.spacing = 10;
    NSString *pageTitle = self.subpage ? CLDL(self.subpage) : [self tileNameFor:self.page];
    if (t.design == CLDDesignNothing) {
        UIImage *dots = [CLDTheme dotMatrixText:pageTitle.uppercaseString height:30 color:t.textPrimary];
        if (dots) {
            UIImageView *iv = [[UIImageView alloc] initWithImage:dots];
            iv.contentMode = UIViewContentModeScaleAspectFit;
            iv.isAccessibilityElement = YES;
            iv.accessibilityLabel = pageTitle;
            iv.accessibilityTraits = UIAccessibilityTraitHeader;
            CGFloat maxW = UIScreen.mainScreen.bounds.size.width - 48, w = MIN(dots.size.width, maxW);
            [iv.widthAnchor constraintEqualToConstant:w].active = YES;
            [iv.heightAnchor constraintEqualToConstant:dots.size.height * w / MAX(1, dots.size.width)].active = YES;
            [st addArrangedSubview:iv];
            return st;
        }
    }
    UILabel *title = [UILabel new];
    title.text = pageTitle;
    title.font = [t displayFontOfSize:30 weight:UIFontWeightBold];
    title.textColor = t.textPrimary;
    title.textAlignment = NSTextAlignmentCenter;
    title.numberOfLines = 2;
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.7;
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    [st addArrangedSubview:title];
    return st;
}

- (UIView *)doneButton {
    CLDTheme *t = CLDTheme.shared;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
    [b setTitleColor:t.textPrimary forState:UIControlStateNormal];
    b.titleLabel.font = [t bodyFontOfSize:17 weight:UIFontWeightSemibold];
    b.backgroundColor = [t.accentBright colorWithAlphaComponent:0.35];
    b.layer.cornerRadius = 26;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    [b.heightAnchor constraintEqualToConstant:52].active = YES;
    [b addTarget:self action:@selector(donePage) forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)donePage {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (self.navigationController.viewControllers.count > 1) [self.navigationController popViewControllerAnimated:YES];
    else [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - a function's own page (2.1.6)

static NSMutableDictionary<NSString *, NSString *> *gFnKeys;
- (CLDRowView *)fn:(CLDRowView *)row key:(NSString *)key options:(NSArray<CLDRowView *> *)opts {
    NSString *titleKey = CLDLocalizationKey(row.titleText);
    NSString *page = [@"fn:" stringByAppendingString:key ?: titleKey ?: @""];
    if (!gFnKeys) gFnKeys = [NSMutableDictionary dictionary];
    if (!gFnTitles) gFnTitles = [NSMutableDictionary dictionary];
    if (key) gFnKeys[page] = key;
    if (titleKey) gFnTitles[page] = titleKey;
    [self addSection:page rows:opts];
    __weak typeof(self) ws = self;
    NSString *state = key ? ([CLDSettings.shared boolForKey:key] ? CLDL(@"включено") : CLDL(@"выключено")) : nil;
    NSString *sub = state ? (row.subtitleText.length ? [NSString stringWithFormat:@"%@ · %@", state, row.subtitleText] : state) : row.subtitleText;
    CLDRowView *link = [[CLDRowView alloc] initWithSymbol:row.symbolName ?: @"circle" title:row.titleText subtitle:sub trailing:CLDTrailingChevron];
    link.preview = row.preview;
    link.settingsIdentifier = row.settingsIdentifier ?: (key ? [@"setting:" stringByAppendingString:key] : nil);
    link.detail = row.detail;
    link.onInfo = row.onInfo;
    // Keep the original guarded toggle for the deck. A tap in the catalogue still opens the complete page.
    link.onToggle = row.onToggle;
    link.onTap = ^{ [ws openFunctionPage:page]; };
    return link;
}
- (void)openFunctionPage:(NSString *)page {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (CLDTheme.shared.hub && [page isEqualToString:@"fn:feature.seekWave"]) {
        __weak typeof(self) ws = self;
        CLDShowTrackEditor(self, CLDTrackOptions(), ^{ [ws rebuild]; });
        return;
    }
    CLDSettingsViewController *pg = [CLDSettingsViewController new];
    pg.page = page;
    pg.uiSnapshot = self.uiSnapshot;
    pg.contextAweme = self.contextAweme;
    [self.navigationController pushViewController:pg animated:YES];
}
- (UIView *)mainSwitchFor:(NSString *)page {
    NSString *key = gFnKeys[page];
    if (!key) return nil;
    CLDTheme *t = CLDTheme.shared;
    UIControl *pill = [UIControl new];
    pill.layer.cornerRadius = 32;
    pill.layer.cornerCurve = kCACornerCurveContinuous;
    [pill.heightAnchor constraintEqualToConstant:64].active = YES;
    UILabel *l = [UILabel new];
    l.font = [t displayFontOfSize:18 weight:UIFontWeightSemibold];
    l.translatesAutoresizingMaskIntoConstraints = NO;
    UISwitch *sw = [UISwitch new];
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    sw.on = [CLDSettings.shared storedBoolForKey:key];
    [pill addSubview:l];
    pill.layer.name = @"cld.settings.switch";
    [pill addSubview:sw];
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:24],
        [l.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
        [sw.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-18],
        [sw.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
    ]];
    void (^paint)(BOOL) = ^(BOOL on) {
        pill.backgroundColor = on ? t.accentBright : t.surface2;
        l.textColor = [CLDTheme foregroundForFill:pill.backgroundColor];
        l.text = on ? CLDL(@"Включено") : CLDL(@"Выключено");
        sw.onTintColor = [CLDTheme foregroundForFill:t.accentBright];
        sw.accessibilityValue = l.text;
        sw.thumbTintColor = on ? t.accentBright : nil;
    };
    paint(sw.on);
    __weak UISwitch *wsw = sw;
    void (^flip)(BOOL) = ^(BOOL on) {
        [CLDSettings.shared setBool:on forKey:key];
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        [UIView animateWithDuration:0.3 animations:^{ paint(on); }];
    };
    [sw addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { flip(wsw.on); }] forControlEvents:UIControlEventValueChanged];
    [pill addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { UISwitch *x = wsw; [x setOn:!x.on animated:YES]; flip(x.on); }]
   forControlEvents:UIControlEventTouchUpInside];
    pill.accessibilityTraits = UIAccessibilityTraitButton;
    return pill;
}

- (CLDRowView *)linkRow:(NSString *)symbol title:(NSString *)title subtitle:(NSString *)sub tap:(void(^)(void))tap {
    CLDRowView *r = [[CLDRowView alloc] initWithSymbol:symbol title:title subtitle:sub trailing:CLDTrailingChevron];
    r.onTap = tap;
    r.preview = [self previewForTitle:title];
    return r;
}

- (void)rebuild {
    [_sizeQueue cancelAllOperations];
    self.search.placeholder = CLDL(@"Поиск по настройкам");
    _searchIndex = !self.page && CLDFold(self.search.text).length ? [NSMapTable weakToStrongObjectsMapTable] : nil;
    _searchRows = _searchIndex ? [NSMutableArray array] : nil;
    _searchPaths = _searchIndex ? [NSMapTable weakToStrongObjectsMapTable] : nil;
    _searchList = nil;
    if (!self.page) {
        if (_searchIndex) _editingDeck = NO;
        self.stack.spacing = _searchIndex ? 14 : 10;
        _videoActions = nil;
        _communityActions = nil;
        _grid = nil;
    }
    if (_animateRebuilds && self.stack.window && CLDMenuMotionEnabled()) {
        [UIView transitionWithView:self.stack duration:0.25
                           options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                        animations:nil completion:nil];
    }
    for (UIView *v in self.stack.arrangedSubviews) { [self.stack removeArrangedSubview:v]; [v removeFromSuperview]; }

    __weak typeof(self) ws = self;
    __unused CLDSettings *s = CLDSettings.shared;
    _tiles = [NSMutableArray array];
    [_pinRows removeAllObjects]; [_pinSections removeAllObjects]; [_legacyPinKeys removeAllObjects];

    UIView *brand = self.page ? [self pageHeader] : nil;
    if (brand) [self.stack addArrangedSubview:brand];
    UIView *mainSwitch = [self.page hasPrefix:@"fn:"] ? [self mainSwitchFor:self.page] : nil;
    if (mainSwitch) [self.stack addArrangedSubview:mainSwitch];

    NSString *newer = CLDUpdateAvailable();
    NSString *updateTitle = newer ? [NSString stringWithFormat:CLDLocalized(@"Build %@ is available", @"Доступна сборка %@", @"ビルド %@ が利用できます"), newer]
                                  : CLDLocalized(@"Check for updates", @"Проверить обновления", @"アップデートを確認");
    CLDRowView *updateRow = [self linkRow:newer ? @"arrow.down.circle" : @"arrow.clockwise" title:updateTitle
             subtitle:[NSString stringWithFormat:CLDLocalized(@"Installed %@", @"Установлена %@", @"インストール済み %@"), CLDCurrentReleaseLabel()]
                  tap:^{ [ws checkPublicRelease]; }];
    updateRow.settingsIdentifier = CLDReleaseControlID;
    [self addSection:@"Данные и поддержка" rows:@[
        [self groupRow:@"Обновление"], updateRow,
    ]];
    [self addSection:@"Данные и поддержка" rows:@[
        [self groupRow:@"Тестирование KyoTok"],
        [self linkRow:@"checkmark.seal" title:CLDL(@"Тестовые группы") subtitle:CLDL(@"Тестовые сборки доступны по личному приглашению")
                  tap:^{ [ws showTestGroups]; }],
        [self stabilityConsentRow],
        [self linkRow:@"ladybug" title:CLDL(@"Отчёт для разработчика") subtitle:CLDL(@"скриншот и шаги для повторения") tap:^{
            [ws searchDone];
            [ws shareDeveloperReport];
        }],
    ]];

    id aweme = self.contextAweme;
    if (aweme && [s boolForKey:kFlagDownloads]) {
        [self addSection:@"Это видео" rows:@[
            [self linkRow:@"film" title:CLDL(@"Скачать видео") subtitle:CLDL(@"без водяного знака") tap:^{
                [ws dismissViewControllerAnimated:YES completion:^{ [CLDDownloader.shared downloadVideoFromAweme:aweme]; }];
            }],
            [self linkRow:@"music.note" title:CLDL(@"Скачать аудио") subtitle:CLDL(@"звук из видео") tap:^{
                [ws dismissViewControllerAnimated:YES completion:^{ [CLDDownloader.shared downloadAudioFromAweme:aweme]; }];
            }],
        ]];
    }

    BOOL isOwner = [CLDRegistry.shared isOwnerCurrent];
    BOOL isDev = !isOwner && [CLDRegistry.shared isDeveloperCurrent];
    CLDLog(@"settings: current account @%@ owner=%d developer=%d", [CLDRegistry.shared currentUsername] ?: @"?", isOwner, isDev);
    if (isOwner || isDev) {
        NSMutableArray *rows = [NSMutableArray array];
        NSDictionary *seen = CLDRegistry.shared.lastViewed;
        if (seen[@"uid"]) {
            NSString *who = seen[@"name"] ? [@"@" stringByAppendingString:seen[@"name"]] : seen[@"uid"];
            [rows addObject:[self linkRow:@"person.crop.circle.badge.plus" title:[CLDL(@"Выдать: ") stringByAppendingString:who]
                                 subtitle:CLDL(@"последний открытый профиль") tap:^{ [ws ownerEditUID:seen[@"uid"] name:seen[@"name"]]; }]];
        }
        if (seen[@"uid"]) {
            BOOL rec = CLDSocialRec(seen[@"uid"]) != nil;
            NSString *who = seen[@"name"] ? [@"@" stringByAppendingString:seen[@"name"]] : seen[@"uid"];
            [rows addObject:[self linkRow:@"checkmark.seal" title:[NSString stringWithFormat:(rec ? CLDL(@"Убрать рекомендацию: %@") : CLDL(@"Рекомендовать: %@")), who]
                                 subtitle:CLDL(@"плашка «Рекомендуемый» у этого аккаунта") tap:^{ [ws ownerRecommend:seen[@"uid"] name:seen[@"name"]]; }]];
        }
        NSString *me = [CLDRegistry.shared currentUID];
        if (me.length) {
            BOOL recMe = CLDSocialRec(me) != nil;
            [rows addObject:[self linkRow:@"person.crop.circle.badge.checkmark" title:recMe ? CLDL(@"Убрать рекомендацию у себя") : CLDL(@"Рекомендовать себя")
                                 subtitle:CLDL(@"плашка «Рекомендуемый» в твоём профиле") tap:^{ [ws ownerRecommend:me name:[CLDRegistry.shared currentUsername]]; }]];
        }
        [rows addObject:[self valueRow:@"checkmark.seal.fill" title:CLDL(@"Рекомендованные")
                                 value:[NSString stringWithFormat:@"%lu", (unsigned long)CLDSocialRecUIDs().count] tap:^{ [ws ownerShowRecs]; }]];
        [rows addObject:[self linkRow:@"number" title:CLDL(@"Выдать по UID") subtitle:CLDL(@"или открой профиль человека и вернись сюда")
                                  tap:^{ [ws ownerAskUID]; }]];
        [rows addObject:[self valueRow:@"person.2" title:CLDL(@"Выданные")
                                 value:[NSString stringWithFormat:@"%lu", (unsigned long)CLDRegistry.shared.allUIDs.count]
                                   tap:^{ [ws ownerShowGrantedPage:0]; }]];
        [rows addObject:[self linkRow:@"server.rack" title:CLDL(@"Сервер значков")
                             subtitle:(CLDRegistry.shared.serverURL.length ? CLDRegistry.shared.serverURL : CLDL(@"не задан — значки только локально"))
                                  tap:^{ [ws ownerAskServer]; }]];
        [rows addObject:[self linkRow:@"key" title:CLDL(@"Токен сервера")
                             subtitle:(CLDRegistry.shared.hasPublishToken
                                       ? [CLDL(@"автопубликация: ") stringByAppendingString:CLDRegistry.shared.publishStatus ?: CLDL(@"включена")]
                                       : CLDL(@"без него изменения видны только тебе"))
                                  tap:^{ [ws ownerAskToken]; }]];
        [rows addObject:[self linkRow:@"square.and.arrow.up" title:CLDL(@"Экспорт для всех") subtitle:CLDL(@"JSON общего списка в буфер")
                                  tap:^{ [ws ownerExport]; }]];
        [self addSection:(isOwner ? @"Админ-панель" : @"Админ-панель · developer") rows:rows];
    }

    CLDRowView *nickRow = [CLDRegistry.shared currentUID]
        ? [self valueRow:@"paintpalette" title:CLDL(@"Цвет ника") value:[self myColorName] tap:^{ [ws pickMyColor]; }] : nil;

    CLDRowView *tgToggle = nil;
    NSString *patcherUID = [CLDSettings.shared objectForKey:@"patcher.accountUID"];
    if ([patcherUID isKindOfClass:NSString.class] && [patcherUID isEqualToString:[CLDRegistry.shared currentUID] ?: @""]) {
        tgToggle = [[CLDRowView alloc] initWithSymbol:@"paperplane" title:CLDL(@"Кнопка Telegram в профиле")
                                                         subtitle:CLDL(@"видят все; Telegram привязывается в настройках профиля") trailing:CLDTrailingToggle];
        tgToggle.on = ![CLDSettings.shared boolForKey:@"tg.hidden"];
        __weak CLDRowView *wt = tgToggle;
        tgToggle.onToggle = ^(BOOL on) {
            CLDTelegramSetHidden(!on, ^(BOOL ok, NSString *msg) {
                if (ok) return;
                wt.on = !on;
                if (!ws.page) [ws redrawControlTab];
                [CLDSheet showActionsFrom:ws title:CLDL(@"Не получилось") subtitle:msg actions:@[CLDL(@"Понятно")]
                                  symbols:@[@"exclamationmark.triangle"] destructive:-1 onPick:^(__unused NSInteger i) {}];
            });
        };
    }

    NSString *me = [CLDRegistry.shared currentUID];
    NSArray<CLDBadgeDef *> *myDefs = me ? [CLDRegistry.shared badgeDefsForUID:me] : @[];
    NSArray *noxRows = [self noxCosmeticRows:me];
    if (myDefs.count || noxRows.count) {
        NSMutableArray *badgeRows = [noxRows mutableCopy];
        BOOL hasCustom = NO;
        for (CLDBadgeDef *d in myDefs) if (d.custom) hasCustom = YES;
        CLDRowView *customRow = hasCustom ? [self linkRow:@"seal" title:CLDL(@"Мой кастомный бейдж") subtitle:CLDL(@"название, описание и картинка — видят все")
                                                      tap:^{ [ws editMyCustom]; }] : nil;
        BOOL hasOwner = NO;
        for (CLDBadgeDef *d in myDefs) if ([d.bid isEqualToString:@"owner"]) hasOwner = YES;
        CLDRowView *ownerRow = hasOwner ? [self linkRow:@"crown" title:CLDL(@"Градиент бейджа создателя") subtitle:CLDL(@"два своих цвета, видят все")
                                                    tap:^{ [ws editOwnerGradient]; }] : nil;
        if (myDefs.count > 1) {
            [badgeRows addObject:[self linkRow:@"arrow.up.arrow.down" title:CLDL(@"Порядок бейджей")
                                     subtitle:CLDL(@"перетащи значки в нужном порядке — видят все") tap:^{ [ws pickMyOrder]; }]];
        }
        if (customRow) [badgeRows addObject:customRow];
        if (ownerRow) [badgeRows addObject:ownerRow];
        if (badgeRows.count) {
            if ([self.page isEqualToString:@"Мои бейджи"]) [self.stack addArrangedSubview:[self sectionLabel:CLDL(@"Мои")]];
            [self addSection:@"Мои бейджи" rows:badgeRows];
        }
    }
    if ([self.page isEqualToString:@"Мои бейджи"]) {
        NSMutableDictionary<NSString *, CLDBadgeDef *> *owned = [NSMutableDictionary dictionary];
        for (CLDBadgeDef *badge in myDefs) owned[badge.bid] = badge;
        NSArray<NSString *> *keys = @[@"team", @"contribution", @"community"];
        NSArray<NSString *> *headings = @[
            CLDLocalized(@"Project team", @"Команда проекта", @"運営チーム"),
            CLDLocalized(@"Contributions", @"За вклад", @"貢献"),
            CLDLocalized(@"Community", @"Сообщество", @"コミュニティ"),
        ];
        [self.stack addArrangedSubview:[self sectionLabel:CLDLocalized(@"Badge catalog", @"Каталог бейджей", @"バッジ一覧")]];
        UISegmentedControl *filter = [[UISegmentedControl alloc] initWithItems:@[
            CLDLocalized(@"All", @"Все", @"すべて"), CLDLocalized(@"My badges", @"Мои бейджи", @"所持バッジ"),
        ]];
        filter.selectedSegmentIndex = self.badgeCatalogOwnedOnly ? 1 : 0;
        filter.selectedSegmentTintColor = CLDTheme.shared.accentPillBg;
        __weak UISegmentedControl *weakFilter = filter;
        [filter addAction:[UIAction actionWithHandler:^(__unused UIAction *action) {
            ws.badgeCatalogOwnedOnly = weakFilter.selectedSegmentIndex == 1;
            [ws rebuild];
        }] forControlEvents:UIControlEventValueChanged];
        [self.stack addArrangedSubview:filter];
        [filter.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;

        NSMutableArray<CLDBadgeDef *> *catalog = [NSMutableArray array];
        for (NSString *group in keys) {
            for (NSString *bid in [CLDRegistry.shared catalogIDs]) {
                CLDBadgeDef *badge = owned[bid] ?: [CLDRegistry.shared badgeForID:bid];
                if ([badge.group isEqualToString:group] && (!self.badgeCatalogOwnedOnly || owned[bid])) [catalog addObject:badge];
            }
        }
        if (self.badgeCatalogOwnedOnly)
            for (CLDBadgeDef *badge in myDefs) if (badge.custom) [catalog addObject:badge];
        NSArray<CLDBadgeDef *> *visibleCatalog = [catalog copy];
        NSMutableArray<CLDRowView *> *customRows = [NSMutableArray array];
        for (NSUInteger groupIndex = 0; groupIndex < keys.count; groupIndex++) {
            NSMutableArray<CLDRowView *> *rows = [NSMutableArray array];
            [visibleCatalog enumerateObjectsUsingBlock:^(CLDBadgeDef *badge, NSUInteger index, __unused BOOL *stop) {
                if (![badge.group isEqualToString:keys[groupIndex]] && !(badge.custom && groupIndex == keys.count - 1)) return;
                NSString *status = owned[badge.bid]
                    ? CLDLocalized(@"Awarded", @"У тебя есть", @"所持しています")
                    : CLDLocalized(@"Awaiting award", @"Ещё не выдан", @"まだ授与されていません");
                CLDRowView *row = [self linkRow:badge.symbol title:badge.title subtitle:status
                    tap:^{ [CLDBadgeCard showBadges:visibleCatalog startingAt:index]; }];
                [row setIconImage:CLDBadgeSymbol(badge, 19)];
                [(badge.custom ? customRows : rows) addObject:row];
            }];
            if (rows.count) {
                [self.stack addArrangedSubview:[self sectionLabel:headings[groupIndex]]];
                [self addGroupedRows:rows];
            }
        }
        if (customRows.count) {
            [self.stack addArrangedSubview:[self sectionLabel:CLDLocalized(@"Custom badges", @"Кастомные бейджи", @"カスタムバッジ")]];
            [self addGroupedRows:customRows];
        }
        if (!visibleCatalog.count)
            [self.stack addArrangedSubview:[self sectionLabel:CLDLocalized(@"No badges awarded yet", @"Тебе пока не выдали бейджи", @"まだバッジが授与されていません")]];
    }

    [self addSection:@"Оформление" rows:@[
        [self groupRow:@"Язык"],
        [self valueRow:@"globe" title:CLDL(@"Язык") value:[self languageName] tap:^{
            NSArray *codes = @[@"auto", @"en", @"ru", @"ja"];
            NSUInteger at = [codes indexOfObject:CLDPreferredLanguageMode()];
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Язык") options:@[CLDL(@"Как в TikTok"), @"English", @"Русский", @"日本語"] swatches:nil
                             selected:at == NSNotFound ? 0 : (NSInteger)at onPick:^(NSInteger i) {
                if (i < 0 || (NSUInteger)i >= codes.count) return;
                NSString *previous = CLDLang();
                [CLDSettings.shared setObject:codes[(NSUInteger)i] forKey:@"app.language"];
                if ([previous isEqualToString:CLDLang()]) [ws rebuild];
            }];
        }],
        [self groupRow:@"Детали интерфейса"],
        [self choiceRow:@"waveform.path" title:CLDLocalized(@"Japanese header pattern", @"Японский узор в шапке", @"見出しの和柄")
                    key:@"ui.pattern" labels:@[
            CLDLocalized(@"Plain", @"Без узора", @"無地"),
            CLDLocalized(@"Seigaiha waves", @"Волны сэйгайха", @"青海波"),
            CLDLocalized(@"Asanoha leaves", @"Листья асаноха", @"麻の葉")]],
        [self toggleRow:@"speaker.wave.2.fill" title:CLDL(@"Звуки интерфейса") subtitle:CLDL(@"мягкие звуки при лайках и нажатиях") key:@"ui.customSounds"],
        [self groupRow:@"Акцент"],
        [self linkRow:@"paintpalette" title:CLDL(@"Обмен темами") subtitle:CLDL(@"палитры из каталога и по коду")
                  tap:^{ CLDSharedThemesShow(ws, ^{ [ws rebuild]; [ws applyChrome]; }); }],
        [self valueRow:@"circle.lefthalf.filled" title:CLDLocalized(@"Accent style", @"Режим акцента", @"アクセントの種類")
                  value:CLDAccentModeTitle() tap:^{ CLDPresentAccentEditor(ws, ^{ [ws rebuild]; [ws applyChrome]; }); }],
        [self accentTilesRow],
        [self valueRow:@"dial.medium" title:CLDL(@"Насыщенность") value:[NSString stringWithFormat:@"%ld%%", (long)lround([CLDTheme accentSaturation] * 100)] tap:^{
            [CLDSheet showSliderFrom:ws title:CLDL(@"Насыщенность акцента") min:0 max:200 step:10 value:[CLDTheme accentSaturation] * 100
                              format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f%%", v]; }
                            onChange:^(float v) {
                [CLDSettings.shared setObject:@(v / 100.0) forKey:@"accent.saturation"];
                [ws rebuild]; [ws applyChrome];
            }];
        }],
        [self toggleRow:@"heart" title:CLDL(@"Лайк в цвет акцента") subtitle:CLDL(@"кнопка лайка и его анимации в тонах акцента") key:@"like.accent"],
        [self toggleRow:@"square.on.square" title:CLDL(@"Цвет акцента на все фоны")
               subtitle:CLDL(@"фоны, плашки, кнопки и чипы TikTok в тонах акцента") key:@"feature.accentSurfaces"],
    ]];

    [self addSection:@"Навигация" rows:@[
        [self groupRow:@"Нижняя панель"],
        [self phonePreviewRow],
        [self toggleRow:@"dock.rectangle" title:CLDL(@"Новый таббар")
               subtitle:CLDLocalized(@"Custom tab bar · takes effect after a restart", @"Настраиваемая панель · после перезапуска", @"カスタムナビゲーションバー・再起動後に適用") key:@"feature.m3TabBar"],
        [self choiceRow:@"circle.circle" title:CLDLocalized(@"Glass indicator", @"Стеклянный индикатор", @"ガラスのインジケーター")
                    key:@"tabbar.glassMotion" labels:@[
            CLDLocalized(@"Traveling", @"С движением", @"スライド"),
            CLDLocalized(@"Stationary", @"Без движения", @"移動なし")]],
        [self linkRow:@"slider.horizontal.3" title:CLDL(@"Редактор нижней панели")
               subtitle:CLDL(@"Порядок, подписи, иконки и предпросмотр") tap:^{
            CLDPresentTabBarEditor(ws, ^(BOOL restart) {
                [ws rebuild];
                if (!restart) return;
                [CLDSheet showActionsFrom:ws title:CLDL(@"Нужен перезапуск")
                                 subtitle:CLDL(@"Закрой TikTok и открой снова, чтобы включить нижнюю панель.")
                                  actions:@[CLDL(@"Перезагрузить"), CLDL(@"Позже")] symbols:@[@"arrow.clockwise", @"clock"]
                              destructive:-1 onPick:^(NSInteger i) { if (i == 0) [ws relaunchApp]; }];
            });
        }],
        [self valueRow:@"plus.app" title:CLDL(@"Кнопка «+»") value:[self plusModeName] tap:^{
            NSMutableArray *pics = [NSMutableArray array];
            for (NSInteger m = 0; m < 4; m++) [pics addObject:[ws plusPreviewImage:m]];
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Кнопка «+»") options:[ws plusModeNames] images:pics
                             selected:[CLDSettings.shared integerForKey:@"tabbar.plus"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"tabbar.plus"];
                [ws rebuild];
            }];
        }],
    ]];

    [self addSection:@"Профиль" rows:@[
        [self groupRow:@"Вид профиля"],
        [self fn:[self toggleRow:@"person.crop.rectangle" title:CLDL(@"Новый вид профиля")
                        subtitle:CLDL(@"плашки, кнопки-капсулы, сторона аватарки") key:@"feature.m3Profile"]
             key:@"feature.m3Profile" options:@[
            [self groupRow:@"Аватарка"],
            [self valueRow:@"rectangle.lefthalf.inset.filled" title:CLDL(@"Сторона аватарки") value:[self nameIn:[self avatarSideNames] at:[self avatarSide]] tap:^{
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Сторона аватарки") options:[ws avatarSideNames] swatches:nil
                                 selected:[ws avatarSide] onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:i forKey:@"profile.avatarSide"];
                    [ws rebuild];
                }];
            }],
            [self choiceRow:@"rectangle.split.3x1" title:CLDLocalized(@"Profile tab indicator", @"Индикатор вкладок профиля", @"プロフィールのタブ表示")
                         key:@"profile.tabsStyle" labels:@[
                CLDLocalized(@"Glide", @"Скольжение", @"スライド"), CLDLocalized(@"Still", @"Без движения", @"静止"),
                CLDLocalized(@"Accent line", @"Линия акцента", @"アクセントライン"), CLDLocalized(@"TikTok", @"TikTok", @"TikTok標準")]],
        ]],
    ]];
    [self addSection:@"Профиль" rows:[self profileBannerRows]];

    [self addSection:@"Воспроизведение" rows:@[
        [self groupRow:@"Видео"],
        [self fn:[self toggleRow:@"arrow.down.circle" title:CLDL(@"Загрузки") subtitle:CLDL(@"Поделиться → Скачать: видео или аудио") key:kFlagDownloads]
             key:kFlagDownloads options:@[
            [self groupRow:@"Качество видео"],
            [self choiceRow:@"rectangle.expand.vertical" title:CLDL(@"Разрешение") key:@"download.res" labels:@[CLDL(@"Макс."), @"1080p", @"720p", @"540p"]],
            [self choiceRow:@"speedometer" title:CLDL(@"Частота кадров") key:@"download.fps" labels:@[CLDL(@"Как в видео"), @"60", @"30"]],
            [self choiceRow:@"gauge.with.dots.needle.50percent" title:CLDL(@"Битрейт") key:@"download.bitrate" labels:@[CLDL(@"Макс."), CLDL(@"Средний"), CLDL(@"Экономный")]],
        ]],
        [self fn:[self toggleRow:@"rays" title:CLDLocalized(@"Ambient light", @"Эмбиент-подсветка", @"アンビエントライト")
                       subtitle:CLDLocalized(@"Soft lighting around videos and photo slides", @"Мягкий свет вокруг видео и фотослайдов", @"動画や写真スライドの周囲をやわらかく照らす")
                            key:@"video.ambient"] key:@"video.ambient" options:@[
            [self phonePreviewRow],
            [self choiceRow:@"paintpalette" title:CLDLocalized(@"Color source", @"Источник цвета", @"色の種類") key:@"video.ambient.palette"
                     labels:@[CLDLocalized(@"Frame edges", @"Края кадра", @"フレームの端"),
                              CLDLocalized(@"Average color", @"Средний цвет", @"平均色"),
                              CLDLocalized(@"Jade", @"Нефрит", @"翡翠")]],
            [self choiceRow:@"sun.max" title:CLDLocalized(@"Glow intensity", @"Яркость подсветки", @"光の強さ") key:@"video.ambient.strength"
                     labels:@[CLDLocalized(@"Medium", @"Средняя", @"中"),
                              CLDLocalized(@"Soft", @"Мягкая", @"弱"),
                              CLDLocalized(@"Bright", @"Яркая", @"強")]],
            [self choiceRow:@"arrow.up.left.and.arrow.down.right" title:CLDLocalized(@"Glow spread", @"Радиус подсветки", @"光の広がり") key:@"video.ambient.spread"
                     labels:@[CLDLocalized(@"Medium", @"Средний", @"標準"),
                              CLDLocalized(@"Narrow", @"Узкий", @"狭い"),
                              CLDLocalized(@"Wide", @"Широкий", @"広い")]],
            [self choiceRow:@"speedometer" title:CLDLocalized(@"Transition speed", @"Скорость перехода", @"切り替え速度") key:@"video.ambient.response"
                     labels:@[CLDLocalized(@"Smooth", @"Плавный", @"なめらか"),
                              CLDLocalized(@"Fast", @"Быстрый", @"速い"),
                              CLDLocalized(@"Slow", @"Медленный", @"ゆっくり")]],
            [self choiceRow:@"battery.75" title:CLDLocalized(@"Power mode", @"Режим питания", @"電力設定") key:@"video.ambient.power"
                     labels:@[CLDLocalized(@"Auto", @"Авто", @"自動"),
                              CLDLocalized(@"Battery saver", @"Экономный", @"省電力"),
                              CLDLocalized(@"Always on", @"Всегда включена", @"常にオン")]],
        ]],
        [self fn:[self toggleRow:@"sun.max.trianglebadge.exclamationmark" title:CLDL(@"Анти-HDR")
                         subtitle:CLDLocalized(@"Control HDR video and brightness adjustments", @"Режим HDR и изменение яркости видео", @"HDR動画と明るさの変更を制御")
                              key:@"video.antiHDR"] key:@"video.antiHDR" options:@[
            [self choiceRow:@"sun.max" title:CLDLocalized(@"HDR policy", @"Режим HDR", @"HDRの扱い") key:@"video.antiHDR.mode"
                     labels:@[CLDLocalized(@"Always prefer SDR", @"Всегда выбирать SDR", @"常にSDRを優先"),
                              CLDLocalized(@"SDR in Low Power Mode", @"SDR в режиме энергосбережения", @"低電力モード時にSDRを優先"),
                              CLDLocalized(@"Block video brightness changes", @"Запретить видео менять яркость", @"動画による明るさ変更を防ぐ")]],
        ]],
        [self fn:[self toggleRow:@"sparkles" title:CLDL(@"Подложка под описанием") subtitle:CLDL(@"читаемый тёмный остров за текстом видео") key:@"video.descBlurIsland"]
             key:@"video.descBlurIsland" options:@[
            [self choiceRow:@"circle.lefthalf.filled" title:CLDLocalized(@"Caption surface", @"Фон описания", @"説明文の背景") key:@"video.descBlurIsland.style"
                     labels:@[CLDLocalized(@"Glass", @"Стекло", @"ガラス"),
                              CLDLocalized(@"High contrast", @"Высокий контраст", @"高コントラスト")]],
        ]],
        [self fn:[self toggleRow:@"clock.badge" title:CLDLocalized(@"Post date and region", @"Дата и регион публикации", @"投稿日と地域")
                           subtitle:CLDLocalized(@"Beside the post author", @"Рядом с именем автора", @"投稿者名の横に表示")
                                key:@"feature.videoMeta"]
             key:@"feature.videoMeta" options:@[
            [self groupRow:@"Формат даты"],
            [self choiceRow:@"calendar.badge.clock" title:CLDL(@"Формат даты") key:@"videoMeta.format"
                     labels:@[CLDLocalized(@"Time ago", @"Сколько назад", @"経過時間"),
                              CLDLocalized(@"Compact date", @"Короткая дата", @"短い日付"),
                              CLDLocalized(@"Local date and time", @"Местные дата и время", @"現地の日付と時刻"),
                              CLDLocalized(@"Date and time in UTC", @"Дата и время UTC", @"UTCの日付と時刻")]],
            [self toggleRow:@"flag" title:CLDLocalized(@"Show video region", @"Показывать регион видео", @"動画の地域を表示")
                       subtitle:nil key:@"videoMeta.region"],
            [self choiceRow:@"globe" title:CLDLocalized(@"Region style", @"Формат региона", @"地域の表示形式")
                         key:@"videoMeta.regionStyle" labels:@[
                CLDLocalized(@"Flag", @"Флаг", @"国旗"),
                CLDLocalized(@"Country code", @"Код страны", @"国コード"),
                CLDLocalized(@"Country name", @"Название страны", @"国名")]],
        ]],
        [self fn:[self toggleRow:@"calendar" title:CLDL(@"Точные даты") subtitle:CLDL(@"истории и репосты: «12 нояб., 14:35» вместо «2 дня назад»") key:@"feature.exactDates"]
             key:@"feature.exactDates" options:@[
            [self choiceRow:@"clock" title:CLDLocalized(@"Time zone", @"Часовой пояс", @"タイムゾーン") key:@"videoMeta.exactZone"
                     labels:@[CLDLocalized(@"Local", @"Местный", @"現在地の時刻"), @"UTC"]],
        ]],
        [self fn:[self toggleRow:@"gauge.with.dots.needle.33percent"
                            title:CLDLocalized(@"Playback speed", @"Скорость воспроизведения", @"再生速度")
                         subtitle:CLDLocalized(@"Keep the last speed or choose a preset", @"Последняя скорость или фиксированное значение", @"前回の速度または指定の速度を使う")
                              key:@"speed.remember"] key:@"speed.remember" options:@[
            [self choiceRow:@"speedometer" title:CLDLocalized(@"Starting speed", @"Скорость при запуске", @"再生開始時の速度")
                         key:@"speed.startMode" labels:@[
                CLDLocalized(@"Last used", @"Последняя", @"前回の速度"), @"0.75×", @"1×", @"1.25×", @"1.5×", @"2×"]],
        ]],
        [self fn:[self toggleRow:@"waveform.path" title:CLDLocalized(@"Playback progress style", @"Оформление шкалы видео", @"再生バーのスタイル")
                         subtitle:CLDLocalized(@"Wave or line", @"Волна или линия", @"波形またはライン")
                              key:@"feature.seekWave"] key:@"feature.seekWave" options:@[
            [self choiceRow:@"waveform" title:CLDLocalized(@"Track style", @"Стиль шкалы", @"バーの外観") key:@"seekWave.style"
                     labels:CLDTrackOptions()],
            [self toggleRow:@"ruler" title:CLDLocalized(@"Quarter marks", @"Отметки четвертей", @"4分割の目盛り")
                       subtitle:nil key:@"seekWave.ticks"],
        ]],
        [self toggleRow:@"pip" title:CLDLocalized(@"Picture-in-Picture handoff", @"Передача мини-плеера", @"ピクチャ・イン・ピクチャの引き継ぎ")
                   subtitle:CLDLocalized(@"Offer to continue PiP on the next video", @"Предлагать продолжить в мини-плеере на следующем видео", @"次の動画を小窓で続けるボタンを表示")
                        key:@"pip.keep"],
        [self fn:[self toggleRow:@"waveform.path" title:CLDL(@"Вибрация в такт")
                         subtitle:CLDLocalized(@"Haptics follow the audio already playing", @"Отклик следует за уже воспроизводимым звуком", @"再生中の音声に合わせて振動")
                              key:@"vibe.beat"] key:@"vibe.beat" options:@[
            [self choiceRow:@"waveform" title:CLDLocalized(@"Intensity", @"Интенсивность", @"強さ") key:@"vibe.intensity"
                     labels:@[CLDLocalized(@"Balanced", @"Сбалансированная", @"標準"),
                              CLDLocalized(@"Subtle", @"Мягкая", @"弱め"),
                              CLDLocalized(@"Strong", @"Сильная", @"強め")]],
            [self toggleRow:@"battery.25" title:CLDLocalized(@"Allow in Low Power Mode", @"Разрешить при энергосбережении", @"低電力モードでも使用")
                       subtitle:nil key:@"vibe.allowLowPower"],
            [self linkRow:@"iphone.radiowaves.left.and.right" title:CLDLocalized(@"Preview haptic", @"Проверить отклик", @"振動を試す")
                    subtitle:nil tap:^{ CLDBeatPreview(); }],
        ]],
        [self fn:[self toggleRow:@"info.circle" title:CLDLocalized(@"Video description", @"Описание видео", @"動画の説明文")
                         subtitle:CLDLocalized(@"Choose how to read captions", @"Выбери, как читать описания", @"説明文の読み方を選択")
                              key:@"feature.descInfo"] key:@"feature.descInfo" options:@[
            [self choiceRow:@"text.alignleft" title:CLDLocalized(@"Reading mode", @"Режим чтения", @"表示モード") key:@"video.descriptionMode"
                     labels:@[CLDLocalized(@"Tap to reveal", @"По нажатию", @"タップで表示"),
                              CLDLocalized(@"Reader sheet", @"Окно чтения", @"閲覧シート"),
                              CLDLocalized(@"Caption + reader", @"Текст и кнопка", @"本文＋閲覧")]],
        ]],
        [self fn:[self toggleRow:@"arrow.up.left.and.arrow.down.right"
                            title:CLDLocalized(@"Fill with portrait video", @"Заполнение вертикальным видео", @"縦動画で画面を埋める")
                         subtitle:CLDLocalized(@"Set how much may be cropped", @"Настрой предел обрезки", @"切り抜きの上限を設定")
                              key:@"feature.fillVideo"] key:@"feature.fillVideo" options:@[
            [self choiceRow:@"crop" title:CLDLocalized(@"Framing", @"Кадрирование", @"クロップ") key:@"video.fillMode"
                     labels:@[CLDLocalized(@"Smart · 14%", @"Умное · 14%", @"自動 · 14%"),
                              CLDLocalized(@"Gentle · 6%", @"Мягкое · 6%", @"控えめ · 6%"),
                              CLDLocalized(@"Fill · 30%", @"Заполнение · 30%", @"全画面 · 30%")]],
        ]],
        [self toggleRow:@"repeat.1" title:CLDL(@"Не зацикливать видео") subtitle:CLDL(@"ролик не повторяется сам после окончания") key:@"video.noLoop"],
    ]];

    [self addSection:@"Лента" rows:@[
        [self groupRow:@"Фильтры ленты"],
        [self linkRow:@"slider.horizontal.3" title:CLDL(@"Пресеты ленты") subtitle:CLDL(@"Экономный, Кино и свой пресет") tap:^{ [ws showFeedPresets]; }],
        [self fn:[self toggleRow:@"forward.end.alt" title:CLDL(@"Пропуск спонсоров") subtitle:CLDL(@"рекламные вставки в видео пропускаются сами, по звуку") key:@"sponsor.skip"]
             key:@"sponsor.skip" options:@[
            [self groupRow:@"Спонсоры"],
            [self valueRow:@"list.bullet.rectangle" title:CLDL(@"Какие спонсоры") value:[self sponsorsSummary] tap:^{ [ws pickSponsors]; }],
            [self linkRow:@"text.badge.plus" title:CLDL(@"Свои спонсоры") subtitle:CLDL(@"названия других рекламных вставок") tap:^{ [ws editSponsorWords]; }],
            [self groupRow:@"Фразы"],
            [self linkRow:@"text.quote" title:CLDL(@"Фразы для пропуска") subtitle:[self sponsorPhrasesSummary] tap:^{ [ws editSponsorPhrases]; }],
            [self toggleRow:@"waveform" title:CLDL(@"Слушать речь")
                   subtitle:CLDSponsorSpeechPossible([self sponsorPhrases]) ? CLDL(@"фразы ищутся и в речи видео, на самом телефоне, без интернета")
                                                                            : CLDL(@"на этом телефоне нет распознавания речи без интернета")
                        key:@"sponsor.speech"],
            [self valueRow:@"goforward" title:CLDL(@"Пропуск после фразы") value:[NSString stringWithFormat:CLDL(@"%ld с"), (long)[self sponsorPhraseStep]] tap:^{
                NSArray<NSNumber *> *steps = @[@10, @15, @20, @30];
                NSMutableArray *names = [NSMutableArray array];
                for (NSNumber *n in steps) [names addObject:[NSString stringWithFormat:CLDL(@"%ld с"), (long)n.integerValue]];
                NSUInteger sel = [steps indexOfObject:@([ws sponsorPhraseStep])];
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Пропуск после фразы") options:names swatches:nil selected:sel == NSNotFound ? 1 : (NSInteger)sel onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:steps[(NSUInteger)i].integerValue forKey:@"sponsor.phraseSkip"];
                    [ws rebuild];
                }];
            }],
        ]],
        [self toggleRow:@"nosign" title:CLDLocalized(@"Hide paid placements", @"Скрывать рекламные размещения", @"広告配信を非表示")
                   subtitle:CLDLocalized(@"Paid TikTok placements, including tagged videos and carousels", @"Платные размещения TikTok, включая помеченные ролики и карусели", @"広告タグ付きの動画やカルーセルを非表示にする") key:kFlagHideAds],
        [self toggleRow:@"megaphone" title:CLDLocalized(@"Hide disclosed sponsorships", @"Скрывать отмеченные интеграции", @"提携を明示した投稿を非表示")
                   subtitle:CLDLocalized(@"Posts with TikTok’s brand partnership signal in the feed", @"Публикации в ленте с отметкой TikTok о партнёрстве", @"TikTokでブランド提携が明示されたフィード投稿を対象にする") key:@"feature.hideBrandedContent"],
        [self valueRow:@"square.stack.3d.down.right" title:CLDL(@"Анимация листания")
                 value:CLDScrollAnimName([CLDSettings.shared storedIntegerForKey:@"feed.scrollAnim"]) tap:^{
            CLDShowScrollAnimPicker(ws, [CLDSettings.shared storedIntegerForKey:@"feed.scrollAnim"], ^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"feed.scrollAnim"];
                [ws rebuild];
            });
        }],
        [self toggleRow:@"dot.radiowaves.left.and.right" title:CLDL(@"Без LIVE") subtitle:CLDL(@"прямые эфиры не попадают в ленту") key:@"feature.hideLive"],
        [self toggleRow:@"sparkles" title:CLDL(@"Без ИИ-видео") subtitle:CLDL(@"созданные ИИ — по метке TikTok") key:@"feature.hideAI"],
        [self fn:[self toggleRow:@"number" title:CLDL(@"Фильтр хэштегов") subtitle:CLDL(@"видео с этими хэштегами не попадают в ленту") key:@"feature.hashtagFilter"]
             key:@"feature.hashtagFilter" options:@[
            [self groupRow:@"Хэштеги"],
            [self valueRow:@"list.bullet" title:CLDL(@"Хэштеги") value:[self hashtagsSummary] tap:^{ [ws editHashtags]; }],
        ]],
        [self valueRow:@"person.crop.circle.badge.xmark" title:CLDL(@"Скрытые авторы") value:[self handlesSummary:@"feed.blockedAuthors"]
                   tap:^{ [ws editHandles:@"feed.blockedAuthors" title:CLDL(@"Скрытые авторы через пробел")]; }],
        [self valueRow:@"text.badge.xmark" title:CLDL(@"Стоп-слова в ленте") value:[self handlesSummary:@"feed.stopWords"]
                   tap:^{ [ws editHandles:@"feed.stopWords" title:CLDL(@"Стоп-слова через пробел")]; }],
        [self fn:[self toggleRow:@"link.badge.plus" title:CLDL(@"Очищать ссылки")
                         subtitle:CLDLocalized(@"Remove known tracking tags when copying TikTok links", @"Удаляет известные метки отслеживания при копировании ссылок TikTok", @"TikTokリンクのコピー時に既知の追跡パラメータを削除")
                              key:@"links.cleanShare"] key:@"links.cleanShare" options:@[
            [self toggleRow:@"square.and.arrow.up" title:CLDLocalized(@"Also clean shared text", @"Также очищать текст при отправке", @"共有テキストもクリーンアップ")
                       subtitle:nil key:@"links.cleanShareWide"],
            [self linkRow:@"magnifyingglass" title:CLDLocalized(@"Check a link", @"Проверить ссылку", @"リンクを確認")
                    subtitle:nil tap:^{ CLDPresentShareLinkCleaner(ws); }],
        ]],
        [self toggleRow:@"circle.lefthalf.filled" title:CLDLocalized(@"Adaptive contrast", @"Адаптивный контраст", @"自動コントラスト")
               subtitle:CLDLocalized(@"Darken the area behind the description on bright videos", @"Затемнять фон под описанием на светлых роликах", @"明るい映像で説明文の背景を暗くする") key:@"feed.autoContrast"],
        [self toggleRow:@"hand.point.up.left" title:CLDLocalized(@"Focus mode", @"Режим без кнопок", @"集中モード")
               subtitle:CLDLocalized(@"Hold with two fingers, tap to return", @"Удерживай двумя пальцами, коснись для возврата", @"2本指で長押し、タップで戻る") key:@"feed.holdToFocus"],
        [self linkRow:@"rectangle.dashed" title:CLDLocalized(@"Hide controls for this video", @"Скрыть кнопки на этом ролике", @"この動画の操作ボタンを隠す")
             subtitle:CLDLocalized(@"Tap the video to restore", @"Коснись видео для возврата", @"タップで戻る") tap:^{
            [ws dismissViewControllerAnimated:YES completion:^{ CLDFeedStartFocus(); }];
        }],
        [self choiceRow:@"forward.end" title:CLDLocalized(@"Two-finger seek", @"Перемотка двумя пальцами", @"2本指でシーク")
            key:@"feed.swipeSeek" labels:@[CLDL(@"Выключено"),@"5 s",@"10 s",@"15 s",@"30 s"]],
        [self toggleRow:@"gobackward" title:CLDLocalized(@"Remember playback position", @"Запоминать позицию", @"再生位置を記憶")
               subtitle:CLDLocalized(@"On this device only", @"Только на этом устройстве", @"このデバイスのみ") key:@"video.resume"],
        [self toggleRow:@"square.stack" title:CLDL(@"Без подборок") subtitle:CLDL(@"видео из подборок не попадают в ленту") key:@"feed.hideMixes"],
        [self toggleRow:@"arrow.clockwise.icloud" title:CLDL(@"Без Pull-to-Refresh") subtitle:CLDL(@"случайный свайп вверх не обновляет ленту") key:@"feed.noPullRefresh"],
        [self fn:[self toggleRow:@"play.rectangle" title:CLDLocalized(@"Auto-scroll", @"Автолистание", @"自動スクロール")
                      subtitle:CLDLocalized(@"Tap the feed control to start or pause", @"Запуск и пауза кнопкой в ленте", @"フィード内のボタンで開始・一時停止")
                           key:@"feature.autoScroll"] key:@"feature.autoScroll" options:@[
            [self choiceRow:@"clock" title:CLDLocalized(@"Scroll when", @"Когда листать", @"切り替えるタイミング") key:@"autoScroll.mode"
                     labels:@[CLDLocalized(@"Fixed delay", @"По таймеру", @"タイマー"),
                              CLDLocalized(@"End of video", @"После видео", @"動画の終了時")]],
            [self valueRow:@"timer" title:CLDLocalized(@"Time per video", @"Время на видео", @"動画の表示時間")
                     value:[self autoScrollSummary] tap:^{ [ws editAutoScrollDelayForPhotos:NO]; }],
            [self toggleRow:@"photo.on.rectangle" title:CLDLocalized(@"Scroll photo posts", @"Листать фото", @"写真投稿を自動で送る")
                       subtitle:nil key:@"autoScroll.photos"],
            [self valueRow:@"timer" title:CLDLocalized(@"Time per photo", @"Время на фото", @"写真の表示時間")
                     value:[self autoPhotoSummary] tap:^{ [ws editAutoScrollDelayForPhotos:YES]; }],
            [self toggleRow:@"hourglass" title:CLDLocalized(@"Show countdown", @"Показывать таймер", @"残り時間を表示")
                       subtitle:nil key:@"autoScroll.countdown"],
        ]],
        [self toggleRow:@"heart.text.square" title:CLDL(@"Подтверждать лайк") subtitle:CLDL(@"спрашивает перед постановкой или снятием лайка") key:@"feature.confirmLike"],
        [self toggleRow:@"person.badge.shield.checkmark" title:CLDL(@"Подтверждать подписку") subtitle:CLDL(@"защита от случайной подписки на автора") key:@"feature.confirmFollow"],
        [self toggleRow:@"arrow.2.squarepath" title:CLDL(@"Подтверждать репост") subtitle:CLDL(@"спрашивает перед репостом видео") key:@"feature.confirmRepost"],
        [self toggleRow:@"sparkles" title:CLDL(@"Лепестки сакуры при лайке") subtitle:CLDL(@"анимация лепестков при нажатии лайка") key:@"like.sakuraParticles"],
        [self fn:[self toggleRow:@"timer" title:CLDL(@"Фильтр длительности") subtitle:CLDL(@"пропускает слишком короткие или длинные видео") key:@"feature.durationFilter"]
             key:@"feature.durationFilter" options:@[
            [self groupRow:@"Длительность"],
            [self valueRow:@"hourglass.bottomhalf.filled" title:CLDL(@"Минимум (сек)")
                     value:[NSString stringWithFormat:@"%ld", (long)[CLDSettings.shared integerForKey:@"feed.minDuration"]] tap:^{
                NSArray<NSNumber *> *vals = @[@0, @3, @5, @10, @15, @30];
                NSMutableArray *names = [NSMutableArray array];
                for (NSNumber *n in vals) [names addObject:n.integerValue ? [NSString stringWithFormat:CLDL(@"%ld с"), (long)n.integerValue] : CLDL(@"нет")];
                NSUInteger sel = [vals indexOfObject:@([CLDSettings.shared integerForKey:@"feed.minDuration"])];
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Минимальная длительность") options:names swatches:nil selected:sel == NSNotFound ? 2 : (NSInteger)sel onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:vals[(NSUInteger)i].integerValue forKey:@"feed.minDuration"];
                    [ws rebuild];
                }];
            }],
            [self valueRow:@"hourglass.tophalf.filled" title:CLDL(@"Максимум (сек)")
                     value:[CLDSettings.shared integerForKey:@"feed.maxDuration"] > 0 ? [NSString stringWithFormat:@"%ld", (long)[CLDSettings.shared integerForKey:@"feed.maxDuration"]] : CLDL(@"нет") tap:^{
                NSArray<NSNumber *> *vals = @[@0, @30, @60, @120, @180, @300];
                NSMutableArray *names = [NSMutableArray array];
                for (NSNumber *n in vals) [names addObject:n.integerValue ? [NSString stringWithFormat:CLDL(@"%ld с"), (long)n.integerValue] : CLDL(@"нет")];
                NSUInteger sel = [vals indexOfObject:@([CLDSettings.shared integerForKey:@"feed.maxDuration"])];
                [CLDSheet showOptionsFrom:ws title:CLDL(@"Максимальная длительность") options:names swatches:nil selected:sel == NSNotFound ? 0 : (NSInteger)sel onPick:^(NSInteger i) {
                    [CLDSettings.shared setInteger:vals[(NSUInteger)i].integerValue forKey:@"feed.maxDuration"];
                    [ws rebuild];
                }];
            }],
        ]],
    ]];
    [self addSection:@"Комментарии" rows:@[
        [self groupRow:@"Комментарии"],
        [self choiceRow:@"rectangle.on.rectangle" title:CLDLocalized(@"Comment panel surface", @"Фон панели комментариев", @"コメントパネルの背景")
                    key:@"comments.surfaceStyle" labels:@[
            CLDLocalized(@"By theme", @"По теме", @"テーマに合わせる"),
            CLDLocalized(@"Solid", @"Сплошной", @"単色"),
            CLDLocalized(@"TikTok", @"TikTok", @"TikTok標準")]],
        [self toggleRow:@"text.alignleft" title:CLDL(@"Полные комменты") subtitle:CLDL(@"комментарии сразу целиком, без «…ещё»") key:@"comments.expandAll"],
        [self valueRow:@"photo.on.rectangle.angled" title:CLDL(@"Фон комментариев")
                 value:[[CLDSettings.shared objectForKey:@"comments.bg"] length] ? CLDL(@"свой") : CLDL(@"нет") tap:^{ [ws pickCommentBackground]; }],
        [self valueRow:@"circle.lefthalf.filled" title:CLDLocalized(@"Background dimming", @"Затемнение фона", @"背景の暗さ")
                 value:[self commentShadeLabel] tap:^{ [ws changeCommentShade]; }],
        [self choiceRow:@"photo.stack" title:CLDLocalized(@"Background motion", @"Движение фона", @"背景の動き") key:@"comments.bgMotion"
                   labels:@[CLDLocalized(@"Adaptive", @"Адаптивно", @"自動"),
                            CLDLocalized(@"Still", @"Статичный", @"静止"),
                            CLDLocalized(@"Animate", @"Анимация", @"アニメーション")]],
        [self toggleRow:@"face.smiling" title:CLDL(@"Круглые стикеры") subtitle:CLDL(@"стикеры и картинки в комментариях и чатах") key:@"stickers.round"],
        [self choiceRow:@"timer" title:CLDLocalized(@"Sticker tooltip", @"Подсказка стикера", @"ステッカーのヒント")
                    key:@"stickers.tooltipDuration" labels:@[
            CLDLocalized(@"6 s or more", @"От 6 с", @"6秒以上"),
            CLDLocalized(@"TikTok default", @"Как в TikTok", @"TikTok標準"),
            CLDLocalized(@"9 s or more", @"От 9 с", @"9秒以上")]],
        [self fn:[self toggleRow:@"character.bubble" title:CLDL(@"Перевод комментариев") subtitle:CLDL(@"двойной тап по комментарию переводит текст") key:@"feature.translateComments"]
             key:@"feature.translateComments" options:@[
            [self choiceRow:@"globe" title:CLDLocalized(@"Translate into", @"Переводить на", @"翻訳先の言語")
                        key:@"comments.translationLanguage" labels:@[
                CLDLocalized(@"KyoTok language", @"Язык KyoTok", @"KyoTokの言語"), @"English", @"Русский", @"日本語"]],
        ]],
    ]];

    [self addSection:@"Чаты" rows:@[
        [self groupRow:@"Входящие"],
        [self fn:[self toggleRow:@"checkmark.circle" title:CLDLocalized(@"Mark as read", @"Отметить прочитанным", @"既読にする")
                         subtitle:CLDLocalized(@"Hold Inbox to choose what to mark", @"Удерживай «Входящие», чтобы выбрать, что отметить", @"受信トレイを長押しして既読にする項目を選択")
                              key:@"feature.readAll"] key:@"feature.readAll" options:@[
            [self readAllScopeRow],
        ]],
        [self choiceRow:@"bubble.left.and.bubble.right" title:CLDLocalized(@"Chat appearance", @"Оформление переписки", @"チャットの外観")
                    key:@"chat.appearance" labels:@[
            CLDLocalized(@"Jade", @"Нефрит", @"翡翠"),
            CLDLocalized(@"High contrast", @"Контраст", @"高コントラスト"),
            CLDLocalized(@"TikTok", @"Как в TikTok", @"TikTokの外観"),
            CLDLocalized(@"Ink OLED", @"Тушь · OLED", @"墨・OLED"), @"Nox"]],
        [self toggleRow:@"heart.slash" title:CLDL(@"Без лайков") subtitle:CLDL(@"в «Активности» не видно лайков") key:@"notices.hideLikes"],
        [self toggleRow:@"text.bubble" title:CLDL(@"Без комментариев") subtitle:CLDL(@"в «Активности» не видно комментариев") key:@"notices.hideComments"],
        [self toggleRow:@"person.badge.plus" title:CLDL(@"Без подписчиков") subtitle:CLDL(@"в «Активности» не видно новых подписчиков") key:@"notices.hideFollows"],
        [self toggleRow:@"at" title:CLDL(@"Без упоминаний") subtitle:CLDL(@"в «Активности» не видно упоминаний") key:@"notices.hideMentions"],
        [self toggleRow:@"person.3" title:CLDL(@"Без групп") subtitle:CLDL(@"групповые чаты не показываются во «Входящих»") key:@"inbox.hideGroups"],
        [self fn:[self toggleRow:@"clock" title:CLDLocalized(@"Message timestamps", @"Время сообщений", @"メッセージの時刻")
                         subtitle:CLDLocalized(@"Show the send time on individual messages", @"Показывать время отправки у отдельных сообщений", @"各メッセージの送信時刻を表示")
                              key:@"chat.exactTime"] key:@"chat.exactTime" options:@[
            [self choiceRow:@"clock.badge.checkmark" title:CLDLocalized(@"Time format", @"Формат времени", @"時刻の形式")
                         key:@"chat.exactTimeFormat" labels:@[
                CLDLocalized(@"With seconds", @"До секунды", @"秒まで"),
                CLDLocalized(@"With minutes", @"До минуты", @"分まで"),
                CLDLocalized(@"iOS format", @"Как в iOS", @"iOSの時刻形式")]],
            [self choiceRow:@"list.bullet" title:CLDLocalized(@"Show time on", @"Где показывать время", @"時刻を表示する場所")
                         key:@"chat.exactTimeScope" labels:@[
                CLDLocalized(@"All messages", @"Все сообщения", @"すべてのメッセージ"),
                CLDLocalized(@"TikTok timestamps", @"Метки времени TikTok", @"TikTokの時刻ラベル")]],
        ]],
        [self linkRow:@"folder" title:CLDLocalized(@"Chat folders", @"Папки чатов", @"チャットフォルダ")
             subtitle:CLDLocalized(@"Organize conversations and show unread chats", @"Группировка диалогов и фильтр непрочитанных", @"会話を整理して未読のチャットを表示")
                  tap:^{ CLDChatFolderManage(ws); }],
    ]];
    [self addSection:@"Лента" rows:@[
        [self groupRow:@"Обложки"],
        [self fn:[self toggleRow:@"rectangle.roundedtop" title:CLDL(@"Обложки") subtitle:CLDL(@"обложки видео в профилях и списках") key:@"feature.roundCovers"]
             key:@"feature.roundCovers" options:@[
            [self choiceRow:@"square.on.circle" title:CLDLocalized(@"Corners", @"Углы", @"角の形") key:@"covers.style"
                     labels:@[CLDLocalized(@"Continuous", @"Плавные", @"なめらか"),
                              CLDLocalized(@"Circular", @"Круглые", @"丸い"),
                              CLDLocalized(@"Cut corners", @"Срезанные", @"面取り")]],
            [self choiceRow:@"rectangle.grid.2x2" title:CLDLocalized(@"Apply to", @"Где применять", @"適用先") key:@"covers.scope"
                     labels:@[CLDLocalized(@"All covers", @"Все обложки", @"すべて"),
                              CLDLocalized(@"Profiles", @"Профили", @"プロフィール"),
                              CLDLocalized(@"Other lists", @"Другие списки", @"その他の一覧")]],
            [self valueRow:@"square.dashed" title:CLDL(@"Скругление") value:[NSString stringWithFormat:@"%ld pt", (long)lround([self coverRadius])] tap:^{
                [CLDSheet showSliderFrom:ws title:CLDL(@"Скругление обложек") min:4 max:24 step:1 value:[ws coverRadius]
                                  format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f pt", v]; }
                                onChange:^(float v) {
                    [CLDSettings.shared setObject:@(v) forKey:@"covers.radius"];
                    [CLDSettings.shared setBool:YES forKey:@"feature.roundCovers"];
                    [ws rebuild];
                }];
            }],
        ]],
    ]];

    [self addSection:@"Оформление" rows:@[
        [self groupRow:@"Экран"],
        [self toggleRow:@"paintpalette" title:CLDLocalized(@"Adaptive accent", @"Адаптивный акцент", @"自動アクセント")
                subtitle:CLDLocalized(@"Match videos, photos and profile covers", @"Под цвет видео, фото и обложки профиля", @"動画・写真・プロフィールの色に合わせる")
                     key:@"appearance.mediaAccent"],
        [self toggleRow:@"rectangle.compress.vertical" title:CLDL(@"Компактный OLED") subtitle:CLDL(@"плотнее строки меню") key:@"cld.compactOLED"],
        [self toggleRow:@"speedometer" title:CLDL(@"Режим производительности") subtitle:CLDL(@"выключает тяжёлые эффекты, лёгкие анимации остаются") key:@"perf.mode"],
        [self toggleRow:@"speedometer" title:CLDL(@"ProMotion · 120 Гц") subtitle:CLDL(@"принудительно 120 кадров в секунду · после перезапуска") key:@"fun.proMotion"],
        [self fn:[self toggleRow:@"circle.lefthalf.filled" title:CLDLocalized(@"OLED pixel shift", @"OLED-сдвиг", @"OLEDピクセルシフト")
                         subtitle:CLDLocalized(@"Subtle shift of feed content", @"Небольшой сдвиг содержимого ленты", @"フィードの内容をわずかに移動")
                              key:kFlagOLED] key:kFlagOLED options:@[
            [self choiceRow:@"timer" title:CLDLocalized(@"Shift interval", @"Интервал сдвига", @"移動の間隔") key:@"oled.interval"
                     labels:@[CLDLocalized(@"20 s", @"20 с", @"20秒"),
                              CLDLocalized(@"45 s", @"45 с", @"45秒"), CLDLocalized(@"90 s", @"90 с", @"90秒")]],
            [self valueRow:@"arrow.up.and.down.and.arrow.left.and.right"
                           title:CLDLocalized(@"Shift distance", @"Амплитуда сдвига", @"移動距離")
                           value:[NSString stringWithFormat:@"%ld pt", (long)[self oledLevel]] tap:^{
                [CLDSheet showSliderFrom:ws title:CLDLocalized(@"Shift distance", @"Амплитуда сдвига", @"移動距離")
                                     min:1 max:4 step:1 value:(float)[ws oledLevel]
                                  format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f pt", v]; }
                                onChange:^(float v) {
                    [CLDSettings.shared setInteger:(NSInteger)lroundf(v) forKey:@"oled.intensity"];
                    [ws rebuild];
                }];
            }],
        ]],
    ]];

    BOOL lockSet = CLDLockIsSet();
    [self addSection:@"Приватность" rows:@[
        [self fn:[self toggleRow:@"eye.slash" title:CLDL(@"Призрак")
                         subtitle:CLDLocalized(@"Read receipts, typing and viewing reports", @"Прочтение, печать и отчёты о просмотрах", @"既読・入力中・閲覧の通知")
                              key:@"feature.ghost"]
             key:@"feature.ghost" options:@[
            [self groupRow:@"Что скрыть"],
            [self valueRow:@"slider.horizontal.3" title:CLDL(@"Что скрыть") value:[self ghostSummary] tap:^{ [ws pickGhostKinds]; }],
            [self linkRow:@"rectangle.stack" title:CLDLocalized(@"Privacy presets", @"Пресеты приватности", @"プライバシープリセット")
                    subtitle:nil tap:^{ [ws pickGhostPreset]; }],
        ]],
        [self valueRow:@"lock.fill" title:CLDL(@"Пароль на TikTok") value:lockSet ? CLDL(@"включён") : CLDL(@"нет") tap:^{ [ws editAppLock]; }],
        [self fn:[self toggleRow:@"hand.raised.fill" title:CLDL(@"Защита данных")
                         subtitle:CLDLocalized(@"Choose which device data to restrict", @"Выбери, доступ к каким данным ограничить", @"アクセスを制限する端末データを選択")
                              key:@"privacy.protect"] key:@"privacy.protect" options:@[
            [self toggleRow:@"person.crop.rectangle" title:CLDLocalized(@"Block contact access", @"Блокировать доступ к контактам", @"連絡先へのアクセスを遮断")
                       subtitle:nil key:@"privacy.contacts"],
            [self toggleRow:@"location.slash" title:CLDLocalized(@"Block location requests", @"Блокировать запросы геопозиции", @"位置情報の要求を遮断")
                       subtitle:nil key:@"privacy.location"],
            [self toggleRow:@"apps.iphone" title:CLDLocalized(@"Limit app discovery", @"Ограничить проверку установленных приложений", @"インストール済みアプリの照会を制限")
                       subtitle:nil key:@"privacy.appQueries"],
        ]],
        [self toggleRow:@"trash.slash" title:CLDL(@"Отменённые сообщения") subtitle:CLDL(@"отменённые собеседником остаются в чате, полупрозрачные") key:@"feature.keepDeleted"],
    ]];
    [self addSection:@"Чаты" rows:@[
        [self groupRow:@"Ввод текста"],
        [self fn:[self linkRow:@"character.cursor.ibeam" title:CLDL(@"Анимация печати")
                      subtitle:[NSString stringWithFormat:@"%@ · %.2g×", [self nameIn:[self typingNames] at:[CLDSettings.shared integerForKey:@"typing.style"]], [self typingSpeed]] tap:nil]
             key:nil options:@[
        [self valueRow:@"character.cursor.ibeam" title:CLDL(@"Стиль") value:[self nameIn:[self typingNames] at:[CLDSettings.shared integerForKey:@"typing.style"]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Анимация печати") options:[ws typingNames] swatches:nil
                             selected:[CLDSettings.shared integerForKey:@"typing.style"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"typing.style"];
                [ws rebuild];
            }];
        }],
        [self valueRow:@"speedometer" title:CLDL(@"Скорость") value:[NSString stringWithFormat:@"%.2g×", [ws typingSpeed]] tap:^{
            [CLDSheet showSliderFrom:ws title:CLDL(@"Скорость анимации") min:0.5 max:2.0 step:0.25 value:[ws typingSpeed]
                              format:^NSString *(float v) { return [NSString stringWithFormat:@"%.2g×", v]; }
                            onChange:^(float v) { [CLDSettings.shared setObject:@(v) forKey:@"typing.speed"]; [ws rebuild]; }];
        }],
        [self valueRow:@"trash" title:CLDL(@"Удаление") value:[self nameIn:[self typingDeleteNames] at:[self typingDeleteMode]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Удаление текста") options:[ws typingDeleteNames] swatches:nil
                             selected:[ws typingDeleteMode] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"typing.delete"];
                [ws rebuild];
            }];
        }],
        [self fn:[self toggleRow:@"character.cursor.ibeam" title:CLDLocalized(@"Custom caret", @"Своя каретка", @"カーソルの外観")
                         subtitle:CLDLocalized(@"Style of the insertion point", @"Оформление курсора при наборе", @"入力位置の表示スタイル")
                              key:@"typing.caret"] key:@"typing.caret" options:@[
            [self choiceRow:@"character.cursor.ibeam" title:CLDLocalized(@"Caret style", @"Стиль каретки", @"カーソルスタイル") key:@"typing.caretStyle"
                     labels:@[CLDLocalized(@"Glide", @"Плавная", @"スライド"),
                              CLDLocalized(@"Wide", @"Широкая", @"太い縦線"),
                              CLDLocalized(@"Underline", @"Подчёркнутая", @"下線")]],
        ]],
        ]],
    ]];

    [self addSection:@"Лента" rows:@[
        [self groupRow:@"Регион"],
        [self toggleRow:@"antenna.radiowaves.left.and.right" title:CLDL(@"Регион") subtitle:CLDL(@"регион TikTok, оператор и часовой пояс · после перезапуска") key:@"feature.regionSpoof"],
        [self valueRow:@"globe" title:CLDL(@"Страна") value:[self regionName] tap:^{
            NSMutableArray *names = [NSMutableArray array];
            for (int i = 0; i < CLDRegionCount(); i++) [names addObject:CLDRegionNameAt(i)];
            if (!names.count) return;
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Страна") options:names swatches:nil
                             selected:[CLDSettings.shared integerForKey:@"region.index"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"region.index"];
                [ws rebuild];
            }];
        }],
    ]];

    CLDStreak *streak = CLDStreak.shared;
    [self addSection:@"Чаты" rows:@[
        [self groupRow:@"Огоньки"],
        [self linkRow:@"flame" title:CLDL(@"Огоньки")
             subtitle:CLDStreakClosed() ? CLDL(@"На ремонте") : CLDL(@"продление огоньков")
                  tap:^{ [ws openSection:@"Огонёк" from:nil]; }],
    ]];
    if (!CLDStreakClosed()) [self addSection:@"Огонёк" rows:@[
        [self toggleRow:@"flame" title:CLDL(@"Автоогонёк") subtitle:CLDL(@"сразу, как огонёк ждёт твоё сообщение") key:@"feature.streak"],
        [self valueRow:@"person.2.wave.2" title:CLDL(@"Кому продлевать")
                 value:[NSString stringWithFormat:CLDL(@"%lu из %lu"), (unsigned long)streak.consentCount, (unsigned long)streak.liveUIDs.count]
                   tap:^{ [ws showStreakPeople]; }],
        [self valueRow:@"clock" title:CLDL(@"Время продления")
                 value:streak.anyTime ? CLDL(@"любое время") : [NSString stringWithFormat:@"%02ld:%02ld", (long)streak.scheduledHour, (long)streak.scheduledMinute] tap:^{
            [CLDTimeWheel showFrom:ws done:^{ [ws rebuild]; }];
        }],
        [self valueRow:@"face.smiling.inverse" title:CLDL(@"Что отправлять") value:[self streakContentName] tap:^{ [ws pickStreakContent]; }],
        [self valueRow:@"text.bubble" title:CLDL(@"Текст") value:[CLDSettings.shared objectForKey:@"streak.text"] ?: @"🔥" tap:^{
            [CLDSheet showTextFieldFrom:ws title:CLDL(@"Текст огонька") placeholder:CLDL(@"варианты через | — выбирается случайный")
                                   text:[CLDSettings.shared objectForKey:@"streak.text"] onDone:^(NSString *text) {
                NSString *t = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                [CLDSettings.shared setObject:(t.length ? t : @"🔥") forKey:@"streak.text"];
                [ws rebuild];
            }];
        }],
        [self linkRow:@"paperplane" title:CLDL(@"Тест отправки") subtitle:CLDL(@"всем, с кем огонёк — проверить, что продление работает")
                  tap:^{ [CLDStreak.shared sendTestMessageFrom:ws]; }],
        [self valueRow:@"list.bullet.rectangle" title:CLDL(@"Журнал и логи")
                 value:[NSString stringWithFormat:@"%lu", (unsigned long)streak.journalLines.count]
                   tap:^{ [ws showStreakJournal]; }],
    ]];

    [self addSection:@"Профиль" rows:@[
        [self groupRow:@"Аватар"],
        [self avatarPreviewRow],
        [self fn:[self toggleRow:@"person.crop.circle" title:CLDL(@"Форма аватара") subtitle:CLDL(@"у всех аватарок — только на этом устройстве") key:kFlagAvatarShape]
             key:kFlagAvatarShape options:@[
            [self groupRow:@"Форма"],
            [self shapeTilesRow],
            [self groupRow:@"Вращение"],
            [self toggleRow:@"arrow.triangle.2.circlepath" title:CLDL(@"Вращение формы") subtitle:CLDL(@"крутятся аватарка, рамка и кольцо истории") key:@"avatar.spin"],
            [self valueRow:@"speedometer" title:CLDL(@"Скорость вращения") value:[NSString stringWithFormat:CLDL(@"%.0f с на оборот"), [self spinSeconds]] tap:^{
                [CLDSheet showSliderFrom:ws title:CLDL(@"Секунд на оборот") min:2 max:30 step:1 value:(float)[ws spinSeconds]
                                  format:^NSString *(float v) { return [NSString stringWithFormat:CLDL(@"%.0f с"), v]; }
                                onChange:^(float v) { [CLDSettings.shared setObject:@(v) forKey:@"avatar.spinSpeed"]; [ws rebuild]; }];
            }],
        ]],
    ]];

    [self addSection:@"Оформление" rows:@[
        [self groupRow:@"Иконка приложения"],
        [self iconTilesRow],
        [self linkRow:@"photo.on.rectangle" title:CLDL(@"Своё изображение") subtitle:CLDL(@"ярлык на экран «Домой» с твоей картинкой")
                  tap:^{ [ws pickCustomIconImage]; }],
        [self fn:[self toggleRow:@"progress.indicator" title:CLDLocalized(@"Loading indicator", @"Индикатор загрузки", @"読み込み表示")
                         subtitle:nil key:@"feature.loader"] key:@"feature.loader" options:@[
            [self choiceRow:@"sparkles" title:CLDLocalized(@"Indicator style", @"Стиль индикатора", @"表示スタイル") key:@"loader.style"
                     labels:@[CLDLocalized(@"Sumi petals", @"Лепестки Суми", @"墨の花びら"),
                              CLDLocalized(@"Jade orbit", @"Нефритовая орбита", @"翡翠の軌道")]],
        ]],
    ]];

    NSMutableArray<CLDRowView *> *fontRows = [@[
        [self groupRow:@"Шрифт"],
        [self fontToggleRow],
        [self fontPreviewRow],
        [self fontFamilyRow],
        [self linkRow:@"textformat.alt" title:CLDL(@"Шрифты KyoTok") subtitle:nil tap:^{
            NSArray<NSString *> *fonts = CLDBundledFontNames();
            if (!fonts.count) {
                [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"В сборке нет встроенных шрифтов")];
                return;
            }
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Шрифты KyoTok") options:fonts swatches:nil selected:-1 onPick:^(NSInteger i) {
                if (i < 0 || i >= (NSInteger)fonts.count) return;
                [ws previewEditorForFontFamily:4 bundled:fonts[i] imported:nil];
            }];
        }],
        [self valueRow:@"textformat.size" title:CLDL(@"Размер") value:[NSString stringWithFormat:@"%ld%%", (long)[self fontScalePct]] tap:^{
            NSInteger family = MAX(0, MIN(4, [CLDSettings.shared integerForKey:@"font.family"]));
            [ws previewEditorForFontFamily:family bundled:nil imported:nil];
        }],
        [self valueRow:@"face.smiling" title:CLDL(@"Шрифт эмодзи") value:[self emojiName] tap:^{ [ws pickEmojiFont]; }],
        [self linkRow:@"books.vertical" title:CLDLocalized(@"Imported fonts", @"Мои шрифты", @"取り込んだフォント") subtitle:nil
                  tap:^{ [ws showFontLibrary]; }],
        [self linkRow:@"square.and.arrow.down" title:CLDL(@"Импорт шрифта") subtitle:CLDL(@".ttf / .otf из Файлов")
                  tap:^{ [ws importFont]; }],
        [self linkRow:@"arrow.clockwise" title:CLDL(@"Перезагрузить") subtitle:CLDL(@"закрыть TikTok, чтобы применить шрифт")
                  tap:^{ [ws relaunchApp]; }],
    ] mutableCopy];
    if ([self customFontName].length) {
        [fontRows addObject:[self linkRow:@"trash" title:CLDL(@"Удалить свой шрифт") subtitle:nil tap:^{ [ws removeCustomFont]; }]];
    }
    [self addSection:@"Оформление" rows:fontRows];

    CLDRowView *dots = [self toggleRow:@"car.fill" title:CLDL(@"Против укачивания") subtitle:CLDL(@"точки по краям двигаются вместе с машиной, как на iPhone") key:@"fun.motionCues"];
    CLDRowView *takoRow = [self toggleRow:@"sparkle.magnifyingglass" title:CLDL(@"Скрыть Tako") subtitle:CLDL(@"кнопка ИИ-помощника в ленте") key:@"hide.tako"];
    takoRow.preview = CLDTakoPreview();
    NSUInteger nHidden = 0;
    for (NSString *identifier in CLDTopTabsKnown()) if (CLDTopTabHidden(identifier)) nHidden++;
    CLDRowView *tabsRow = [self valueRow:@"rectangle.split.3x1" title:CLDL(@"Вкладки сверху")
                                   value:nHidden ? [NSString stringWithFormat:CLDL(@"скрыто %lu"), (unsigned long)nHidden] : CLDL(@"все")
                                     tap:^{ [ws showTopTabsPicker]; }];
    tabsRow.preview = CLDTopTabsPreview();
    CLDRowView *newTabs = [self fn:[self toggleRow:@"capsule"
                                              title:CLDLocalized(@"Feed tab indicator", @"Индикатор вкладок ленты", @"フィードのタブ表示")
                                           subtitle:CLDLocalized(@"Highlights the selected native feed tab", @"Подсвечивает выбранную вкладку ленты", @"選択中のフィードタブを強調")
                                                key:@"topTabs.new"] key:@"topTabs.new" options:@[
        [self choiceRow:@"capsule" title:CLDLocalized(@"Indicator style", @"Стиль индикатора", @"表示スタイル")
                     key:@"topTabs.indicatorStyle" labels:@[
            CLDLocalized(@"Jade capsule", @"Нефритовая капсула", @"翡翠のカプセル"),
            CLDLocalized(@"Jade outline", @"Нефритовый контур", @"翡翠の輪郭")]],
    ]];
    [self addSection:@"Лента" rows:@[ [self groupRow:@"Вкладки ленты"], takoRow, tabsRow, newTabs ]];

    CLDRowView *fxPress = [self toggleRow:@"hand.tap" title:CLDL(@"Желейные кнопки") subtitle:CLDL(@"любая кнопка мягко пружинит, как желе") key:@"fx.press"];
    fxPress.preview = CLDMotionFXPreview(0);

    [self addSection:@"Оформление" rows:@[
        [self groupRow:@"Движение"],
        [self toggleRow:@"figure.walk" title:CLDL(@"Меньше движения") subtitle:CLDL(@"спокойные переходы и декор") key:@"cld.reduceMotion"],
        fxPress,
        [self valueRow:@"heart.fill" title:CLDL(@"Анимация лайка") value:[self nameIn:@[CLDL(@"Печенье"), CLDL(@"Летит в кнопку")] at:[CLDSettings.shared integerForKey:@"like.anim"]] tap:^{
            [CLDSheet showOptionsFrom:ws title:CLDL(@"Анимация лайка") options:@[CLDL(@"Печенье — сердце в кнопке становится печеньем"), CLDL(@"Летит в кнопку — двойной тап, сердце летит к лайку")] swatches:nil
                             selected:[CLDSettings.shared integerForKey:@"like.anim"] onPick:^(NSInteger i) {
                [CLDSettings.shared setInteger:i forKey:@"like.anim"];
                [ws rebuild];
            }];
        }],
        [self fn:[self toggleRow:@"wind" title:CLDLocalized(@"Motion blur", @"Размытие в движении", @"モーションブラー")
                         subtitle:CLDLocalized(@"Adds a trail while scrolling", @"Шлейф при прокрутке", @"スクロールに残像を加える")
                              key:@"fun.motionBlur"] key:@"fun.motionBlur" options:@[
            [self choiceRow:@"slider.horizontal.3" title:CLDLocalized(@"Blur strength", @"Сила размытия", @"ぼかしの強さ")
                         key:@"motionBlur.strength" labels:@[
                CLDLocalized(@"Balanced", @"Сбалансированное", @"標準"),
                CLDLocalized(@"Soft", @"Мягкое", @"弱"),
                CLDLocalized(@"Strong", @"Сильное", @"強")]],
        ]],
        dots,
    ]];
    [self addSection:@"Профиль" rows:@[
        [self groupRow:@"Соцсети и подарки"],
        [self linkRow:@"paperplane.fill" title:CLDL(@"Telegram") subtitle:CLDL(@"Привязка аккаунта и импорт подарков") tap:^{
            [ws manageTelegram];
        }],
        [self linkRow:@"link" title:CLDL(@"Соцсети в профиле") subtitle:CLDL(@"Discord и ссылки в профиле") tap:^{
            [ws manageProfileLinks];
        }],
    ]];
    if (tgToggle) [self addSection:@"Профиль" rows:@[tgToggle]];
    [self addSection:@"Профиль" rows:@[
        [self groupRow:@"Репосты"],
        [self linkRow:@"arrow.2.squarepath" title:CLDL(@"Удалить репосты") subtitle:CLDL(@"по очереди, с двойным подтверждением; можно остановить")
                  tap:^{ CLDDeleteAllReposts(ws); }],
    ]];

    CLDRowView *party = [self linkRow:@"person.2.fill" title:@"Watch Party" subtitle:CLDL(@"выбирать видео вместе по коду комнаты")
                                 tap:^{ [CLDWatchPartyHelper presentFrom:ws awemeID:@""]; }];
    party.settingsIdentifier = CLDPartyControlID;
    [self addSection:@"Сообщество" rows:@[
        [self linkRow:@"bubble.left.and.bubble.right.fill" title:CLDL(@"Общий чат KyoTok") subtitle:CLDL(@"чат всех пользователей мода") tap:^{ [CLDGlobalChatVC presentFrom:ws]; }],
        party,
    ]];
    [self addSection:@"Профиль" rows:@[
        [self groupRow:@"Косметика"],
        [self linkRow:@"sparkles" title:CLDL(@"Гардероб")
              subtitle:CLDLocalized(@"Frames, badge visibility, nickname gradient", @"Рамки, видимость бейджей, градиент ника", @"フレーム、バッジの表示、名前のグラデーション")
                   tap:^{ [ws showWardrobe]; }],
        [self linkRow:@"star.circle" title:CLDL(@"Мои бейджи")
              subtitle:CLDLocalized(@"Catalog, badge order and editing", @"Каталог, порядок и редактирование бейджей", @"一覧、並び順、バッジの編集")
                  tap:^{ [ws openSection:@"Мои бейджи" from:nil]; }],
        [self linkRow:@"gift.fill" title:CLDLocalized(@"Redeem a badge code", @"Активировать код бейджа", @"バッジコードを使う")
              subtitle:CLDLocalized(@"Personal code from the Nox administrator", @"Персональный код от администратора Nox", @"Nox管理者が発行した個人コード")
                   tap:^{ [ws showAwardCode]; }],
    ]];
    if (nickRow) [self addSection:@"Профиль" rows:@[nickRow]];
    [self addSection:@"Данные и поддержка" rows:@[
        [self linkRow:@"paperplane" title:CLDLocalized(@"Questions and suggestions", @"Вопросы и предложения", @"ご質問・ご提案")
              subtitle:CLDLocalized(@"Nox by @stesnyaashka · Telegram", @"Автор Nox · @stesnyaashka", @"Nox 作者 · @stesnyaashka") tap:^{
            [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://t.me/stesnyaashka"] options:@{} completionHandler:nil];
        }],
        [self groupRow:@"Диагностика"],
        [self linkRow:@"flag.2.crossed" title:CLDL(@"Флаги TikTok") subtitle:CLDL(@"редактор A/B-флагов: скрытые функции TikTok") tap:^{ CLDShowFlagsEditor(ws); }],
        [self linkRow:@"ellipsis.circle" title:CLDL(@"Логи и совместимость") subtitle:nil tap:^{ [ws showMore]; }],
    ]];

    CLDRowView *exp = [self linkRow:@"square.and.arrow.up" title:CLDL(@"Экспорт") subtitle:CLDL(@"все настройки мода в файл JSON") tap:^{ [ws exportSettings]; }];
    exp.detail = CLDL(@"Сохраняет все настройки мода в файл kyotok-settings.json — его можно отправить себе или другу и загрузить через «Импорт настроек».");
    CLDRowView *imp = [self linkRow:@"square.and.arrow.down" title:CLDL(@"Импорт") subtitle:CLDL(@"загрузить из файла JSON") tap:^{ [ws importSettings]; }];
    imp.detail = CLDL(@"Загружает настройки из файла kyotok-settings.json. Текущие настройки с теми же названиями заменятся. Шрифт и таббар — после перезапуска.");
    NSFileManager *fm = NSFileManager.defaultManager;
    BOOL showCacheSize = [self.page isEqualToString:@"Данные и поддержка"];
    NSString *cacheSub = CLDLocalized(@"Temporary files and cache", @"Кэш и временные файлы", @"キャッシュと一時ファイル");
    CLDRowView *clr = [self linkRow:@"trash" title:CLDL(@"Очистить кэш") subtitle:cacheSub tap:^{
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSFileManager *dfm = NSFileManager.defaultManager;
            NSURL *cd = [dfm URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
            if (cd) for (NSURL *u in [dfm contentsOfDirectoryAtURL:cd includingPropertiesForKeys:nil options:0 error:nil]) [dfm removeItemAtURL:u error:nil];
            NSString *td = NSTemporaryDirectory();
            for (NSString *fn in [dfm contentsOfDirectoryAtPath:td error:nil]) [dfm removeItemAtPath:[td stringByAppendingPathComponent:fn] error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDL(@"Кэш очищен") subtitle:nil];
                [ws rebuild];
            });
        });
    }];
    if (showCacheSize) {
        if (!_sizeQueue) {
            _sizeQueue = [NSOperationQueue new];
            _sizeQueue.maxConcurrentOperationCount = 1;
            _sizeQueue.qualityOfService = NSQualityOfServiceUtility;
        }
        __weak CLDRowView *weakRow = clr;
        NSBlockOperation *op = [NSBlockOperation new];
        __weak NSBlockOperation *pending = op;
        [op addExecutionBlock:^{
            unsigned long long total = 0;
            NSURL *cache = [fm URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
            NSURL *tmp = fm.temporaryDirectory;
            for (NSURL *root in cache ? @[cache, tmp] : @[tmp]) {
                NSDirectoryEnumerator *files = [fm enumeratorAtURL:root includingPropertiesForKeys:@[NSURLFileSizeKey, NSURLIsRegularFileKey] options:0 errorHandler:nil];
                for (NSURL *file in files) @autoreleasepool {
                    if (pending.cancelled) return;
                    NSNumber *plain = nil, *size = nil;
                    [file getResourceValue:&plain forKey:NSURLIsRegularFileKey error:nil];
                    if (plain.boolValue) { [file getResourceValue:&size forKey:NSURLFileSizeKey error:nil]; total += size.unsignedLongLongValue; }
                }
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                NSString *size = [NSByteCountFormatter stringFromByteCount:total countStyle:NSByteCountFormatterCountStyleFile];
                [weakRow updateSubtitle:[NSString stringWithFormat:@"%@ · %@",cacheSub,size]];
            });
        }];
        [_sizeQueue addOperation:op];
    }
    CLDRowView *cloud = [self linkRow:@"icloud.and.arrow.up" title:CLDL(@"Облачный бэкап") subtitle:CLDL(@"сохранить или восстановить по TikTok UID") tap:^{
        NSString *uid = CLDRegistry.shared.currentUID;
        if (!uid.length) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Войдите в аккаунт TikTok")];
            return;
        }
        CLDVerifyPresent(ws, ^(BOOL verified) {
            NSString *proof = CLDVerifyToken(uid);
            if (!verified || !proof.length || ![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
            [ws whenNoSheet:^{
                [CLDSheet showActionsFrom:ws title:CLDL(@"Облачный бэкап") subtitle:[NSString stringWithFormat:@"UID %@", uid]
                                  actions:@[CLDL(@"Сохранить в облако"), CLDL(@"История облачных копий")]
                                  symbols:@[@"icloud.and.arrow.up", @"clock.arrow.circlepath"] destructive:-1 onPick:^(NSInteger idx) {
                    if (![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
                    if (idx == 1) {
                        [ws showCloudBackupHistory:uid proof:proof];
                        return;
                    }
                    if (idx != 0) return;
                    NSDictionary *all = [CLDSettings.shared exportAll];
                    CLDCloudBackupRequest(@"/account/backup", proof, @{@"uid": uid, @"settings": all ?: @{}, @"schemaVersion": @2}, ^(NSInteger status, __unused NSDictionary *result) {
                        CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
                        if (![CLDRegistry.shared.currentUID isEqual:uid]) return;
                        if (status == 200) {
                            BOOL counted = [result[@"acceptedCount"] isKindOfClass:NSNumber.class];
                            NSUInteger skipped = [result[@"skippedCount"] unsignedIntegerValue];
                            NSString *details = counted ? [NSString stringWithFormat:
                                CLDLocalized(@"Saved %lu · Skipped %lu", @"Сохранено %lu · Пропущено %lu", @"保存 %lu · 除外 %lu"),
                                (unsigned long)[result[@"acceptedCount"] unsignedIntegerValue], (unsigned long)skipped] :
                                CLDLocalized(@"Server did not confirm the field count", @"Сервер не подтвердил число параметров", @"項目数の確認なし");
                            [hud finishWithTitle:skipped ? CLDLocalized(@"Partial backup", @"Неполная копия", @"一部のみ保存") : CLDL(@"Бэкап сохранён в облако") subtitle:details];
                        }
                        else [hud failWithTitle:CLDL(@"Ошибка сохранения")];
                    });
                }];
            } tries:0];
        });
    }];
    [self addSection:@"Данные и поддержка" rows:@[ [self groupRow:@"Резервные копии и файлы"], cloud, exp, imp, clr ]];
    [self addSection:@"Данные и поддержка" rows:@[
        [self linkRow:@"waveform.path.ecg" title:CLDLocalized(@"Diagnostics", @"Диагностика", @"診断")
             subtitle:CLDLocalized(@"Build, connection and components", @"Сборка, подключение и компоненты", @"ビルド・通信・部品") tap:^{ CLDShowDiagnostics(ws); }]
    ]];
    NSString *scope = CLDRegistry.shared.currentUID;
    if ([CLDSettings.shared canUndoRestore:scope]) {
        [self addSection:@"Данные и поддержка" rows:@[
            [self linkRow:@"arrow.uturn.backward" title:CLDLocalized(@"Undo cloud restore", @"Отменить восстановление из облака", @"復元を取り消す")
                subtitle:CLDLocalized(@"Keep later edits", @"Сохранить более поздние изменения", @"その後の変更を保持") tap:^{
                if ([CLDRegistry.shared.currentUID isEqual:scope] && [CLDSettings.shared undoRestore:scope]) {
                    [ws rebuild]; [ws applyChrome];
                }
            }]
        ]];
    }
    if (!self.page && !_searchIndex) [self showControlTab];
    else if (!self.page) {
        [self updateControlBar];
        [self.stack addArrangedSubview:[self cardWithRows:_searchRows]];
    }
    if (self.page && CLDTheme.shared.design != CLDDesignMaterial) [self.stack addArrangedSubview:[self doneButton]];
    if ([self.page isEqualToString:@"Данные и поддержка"] && !self.subpage) [self.stack addArrangedSubview:[self signatureFooter]];
    [self applySearch];
}

- (UIView *)signatureFooter {
    CLDTheme *t = CLDTheme.shared;
    UILabel *l = [UILabel new];
    l.numberOfLines = 0;
    l.textAlignment = NSTextAlignmentCenter;
    l.font = [t bodyFontOfSize:11 weight:UIFontWeightMedium];
    l.textColor = t.textMuted;
    NSString *version = [NSString stringWithFormat:@"%@ (%@) · TikTok %@",
                         CLDUpdateName(), CLDVersionString(), CLDActualTikTokVersion()];
    l.text = version;
    l.alpha = 0.9;
    if (t.design == CLDDesignMaterial) l.font = [t bodyFontOfSize:12 weight:UIFontWeightRegular];
    return l;
}

#pragma mark - Поиск функций

- (void)searchChanged {
    if (self.search.markedTextRange) return;
    BOOL now = CLDFold(self.search.text ?: @"").length > 0;
    [self.scroll setContentOffset:CGPointZero animated:NO];
    if (now != _wasSearching) { _wasSearching = now; [self rebuild]; return; }
    [self applySearch];
}
- (void)searchDone {
    [self.search resignFirstResponder];
    [self searchChanged];
}

static NSString *CLDFold(NSString *s) {
    NSString *text = [s.precomposedStringWithCompatibilityMapping.lowercaseString
        stringByReplacingOccurrencesOfString:@"ё" withString:@"е"];
    if (!text.length) return @"";
    static NSCharacterSet *katakana, *separators;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        katakana = [NSCharacterSet characterSetWithRange:NSMakeRange(0x30A1, 0x5A)];
        NSMutableCharacterSet *letters = [NSCharacterSet.alphanumericCharacterSet mutableCopy];
        [letters formUnionWithCharacterSet:NSCharacterSet.nonBaseCharacterSet];
        separators = letters.invertedSet;
    });
    if ([text rangeOfCharacterFromSet:katakana].location != NSNotFound) {
        NSMutableString *kana = [text mutableCopy];
        CFStringTransform((__bridge CFMutableStringRef)kana, NULL, kCFStringTransformHiraganaKatakana, true);
        text = kana.precomposedStringWithCanonicalMapping;
    }
    NSMutableArray<NSString *> *words = [NSMutableArray array];
    for (NSString *word in [text componentsSeparatedByCharactersInSet:separators]) if (word.length) [words addObject:word];
    return [words componentsJoinedByString:@" "];
}

// Display ranges must be found in the original UTF-16 string. Search folding can compose kana and change length.
static void CLDHighlightResult(CLDRowView *row, NSArray<NSString *> *terms, UIColor *accent) {
    static char originalInkKey;
    for (UIView *part in row.subviews) {
        if (![part isKindOfClass:UILabel.class]) continue;
        UILabel *label = (UILabel *)part;
        NSString *text = label.text;
        if (!text.length) continue;
        UIColor *ink = objc_getAssociatedObject(label, &originalInkKey);
        if (!ink) {
            ink = label.textColor ?: CLDTheme.shared.textPrimary;
            objc_setAssociatedObject(label, &originalInkKey, ink, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        NSMutableAttributedString *paint = [[NSMutableAttributedString alloc] initWithString:text attributes:@{
            NSFontAttributeName:label.font, NSForegroundColorAttributeName:ink
        }];
        for (NSString *term in terms) {
            if (!term.length) continue;
            NSRange rest = NSMakeRange(0, text.length);
            while (rest.length) {
                NSRange match = [text rangeOfString:term options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch |
                                 NSWidthInsensitiveSearch range:rest];
                if (match.location == NSNotFound || !match.length) break;
                [paint addAttribute:NSForegroundColorAttributeName value:accent range:match];
                rest.location = NSMaxRange(match);
                rest.length = text.length - rest.location;
            }
        }
        label.attributedText = paint;
    }
}

- (void)applySearch {
    NSString *q = CLDFold(self.search.text);
    if (!_searchIndex || !q.length) { _searchStatus.hidden = YES; return; }
    const char *query = q.UTF8String;
    CLDTheme *theme = CLDTheme.shared;
    NSArray *terms = [q componentsSeparatedByString:@" "];
    NSMutableSet<NSString *> *results = [NSMutableSet set];
    NSMutableArray<CLDRowView *> *direct = [NSMutableArray array];
    NSArray<NSMutableArray *> *ranks = @[[NSMutableArray array], [NSMutableArray array],
        [NSMutableArray array], [NSMutableArray array], [NSMutableArray array]];
    for (CLDRowView *row in _searchRows) {
        NSString *identifier = row.settingsIdentifier;
        if (identifier && [results containsObject:identifier]) continue;
        NSString *fields = [_searchIndex objectForKey:row];
        NSString *names = CLDFold([CLDLocalizationVariants(row.titleText ?: @"") componentsJoinedByString:@" "]);
        int rank = CLDSettingsSearchRank(query, names.UTF8String, fields.UTF8String);
        if (rank < 0) continue;
        if (identifier) [results addObject:identifier];
        [ranks[rank] addObject:row];
        NSString *path = [_searchPaths objectForKey:row];
        if (path) {
            NSString *why = nil;
            if (rank >= 3)
                why = CLDLocalized(@"Related setting", @"По теме", @"関連項目");
            else if (!CLDSettingsSearchMatches(query, CLDFold(row.titleText).UTF8String))
                why = CLDLocalized(@"Translated title", @"В переводе", @"翻訳名");
            NSString *description = why ? [NSString stringWithFormat:@"%@ · %@", why, path] : path;
            if (![row.subtitleText isEqualToString:description]) [row updateSubtitle:description];
        }
        CLDHighlightResult(row, terms, theme.accentBright);
    }
    for (NSArray *matches in ranks) [direct addObjectsFromArray:matches];
    NSUInteger found = direct.count;
    // Keep only actual results in the stack. Hidden inline editors can otherwise fight their own height constraints.
    if (![_searchList.arrangedSubviews isEqualToArray:direct]) {
        for (UIView *view in _searchList.arrangedSubviews) [view removeFromSuperview];
        for (CLDRowView *row in direct) {
            row.showSeparator = _searchList.arrangedSubviews.count > 0;
            [_searchList addArrangedSubview:row];
        }
    }
    if (!_searchStatus) {
        _searchStatus = [UILabel new];
        _searchStatus.numberOfLines = 0;
        _searchStatus.accessibilityTraits = UIAccessibilityTraitHeader;
    }
    _searchStatus.textAlignment = found ? NSTextAlignmentNatural : NSTextAlignmentCenter;
    _searchStatus.text = found ? [NSString stringWithFormat:CLDLocalized(@"Results · %lu", @"Результаты · %lu", @"検索結果 · %lu"),
        (unsigned long)found] : CLDL(@"Ничего не найдено");
    _searchStatus.font = [theme bodyFontOfSize:13 weight:UIFontWeightMedium];
    _searchStatus.textColor = theme.textMuted;
    if (!_searchStatus.superview) [self.stack insertArrangedSubview:_searchStatus atIndex:0];
    _searchStatus.hidden = NO;
}

#pragma mark - Режим призрака: что скрывать (0.83)

- (NSArray<NSString *> *)ghostKinds { return @[@"read", @"typing", @"online", @"story", @"profile", @"views"]; }
- (NSArray<NSString *> *)ghostKindNames {
    return @[CLDL(@"Прочтение сообщений"), CLDL(@"«Печатает…»"), CLDL(@"«В сети»"), CLDL(@"Просмотр историй"), CLDL(@"Заход в профиль"),
             CLDL(@"Просмотр видео")];
}
- (BOOL)ghostKindOn:(NSString *)k {
    id v = [CLDSettings.shared objectForKey:[@"ghost." stringByAppendingString:k]];
    return ![v respondsToSelector:@selector(boolValue)] || [v boolValue];
}
- (NSString *)ghostSummary {
    NSUInteger on = 0;
    for (NSString *k in [self ghostKinds]) if ([self ghostKindOn:k]) on++;
    if (on == [self ghostKinds].count) return CLDL(@"всё");
    if (on == 0) return CLDL(@"ничего");
    return [NSString stringWithFormat:CLDL(@"%lu из %lu"), (unsigned long)on, (unsigned long)[self ghostKinds].count];
}
- (void)pickGhostKinds {
    NSArray<NSString *> *kinds = [self ghostKinds];
    NSMutableArray *states = [NSMutableArray array];
    for (NSString *k in kinds) [states addObject:@([self ghostKindOn:k])];
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDL(@"Что скрыть")
                        subtitle:CLDLocalized(@"Choose which activity reports to hold back while Ghost mode is on.",
                                              @"Выбери, какие сигналы активности ограничивать в режиме «Призрак».",
                                              @"ゴーストモード中に送信を抑えるアクティビティを選択します。")
                           items:[self ghostKindNames] states:states emptyText:nil onToggle:^(NSInteger i, BOOL on) {
        if (i < 0 || (NSUInteger)i >= kinds.count) return;
        [CLDSettings.shared setBool:on forKey:[@"ghost." stringByAppendingString:kinds[(NSUInteger)i]]];
        [ws rebuild];
    }];
}

- (void)pickGhostPreset {
    NSArray<NSString *> *kinds = [self ghostKinds];
    NSArray<NSSet<NSString *> *> *presets = @[
        [NSSet setWithArray:kinds],
        [NSSet setWithArray:@[@"read", @"typing", @"online"]],
        [NSSet setWithArray:@[@"story", @"profile", @"views"]],
    ];
    NSMutableSet<NSString *> *current = [NSMutableSet set];
    for (NSString *kind in kinds) if ([self ghostKindOn:kind]) [current addObject:kind];
    NSUInteger selection = [presets indexOfObject:current];
    __weak typeof(self) weakSelf = self;
    [CLDSheet showOptionsFrom:self
                        title:CLDLocalized(@"Privacy presets", @"Пресеты приватности", @"プライバシープリセット")
                      options:@[CLDLocalized(@"All activity", @"Вся активность", @"すべてのアクティビティ"),
                                CLDLocalized(@"Chats and online", @"Чаты и статус", @"チャットとオンライン状態"),
                                CLDLocalized(@"Stories, profiles and videos", @"Истории, профили и видео", @"ストーリー、プロフィール、動画")]
                     swatches:nil selected:selection == NSNotFound ? -1 : (NSInteger)selection onPick:^(NSInteger index) {
        if (index < 0 || (NSUInteger)index >= presets.count) return;
        NSSet<NSString *> *preset = presets[(NSUInteger)index];
        NSMutableDictionary<NSString *, NSNumber *> *changes = [NSMutableDictionary dictionaryWithCapacity:kinds.count];
        for (NSString *kind in kinds) changes[[@"ghost." stringByAppendingString:kind]] = @([preset containsObject:kind]);
        [CLDSettings.shared importAll:changes];
        [weakSelf rebuild];
    }];
}

#pragma mark - После закрытия листа

- (void)whenNoSheet:(void (^)(void))block tries:(int)n {
    UIViewController *p = self.presentedViewController;
    if (!p || n >= 30) {
        if (!p && self.isViewLoaded && self.view.window) block();
        else if (p) CLDLog(@"theme: still presenting %@, skipping the new sheet", NSStringFromClass(p.class));
        return;
    }
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [ws whenNoSheet:block tries:n + 1];
    });
}

#pragma mark - Импорт / экспорт настроек

- (void)exportSettings {
    NSDictionary *all = [CLDSettings.shared exportAll];
    NSData *json = [NSJSONSerialization dataWithJSONObject:@{ @"kyotok": CLDVersionString(), @"settings": all }
                                                   options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:nil];
    if (!json) return;
    [self saveDiagnostic:[[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding] name:@"kyotok-settings.json"];
    CLDLog(@"settings export: %lu keys", (unsigned long)all.count);
}

- (void)importSettings {
    _pickingEmoji = NO;
    _pickingSettings = YES;
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    p.delegate = self;
    p.allowsMultipleSelection = NO;
    [CLDPickerHost present:p from:self];
}

- (void)importSettingsFrom:(NSURL *)url {
    NSData *data = [NSData dataWithContentsOfURL:url];
    id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    NSDictionary *settings = nil;
    if ([obj isKindOfClass:NSDictionary.class]) settings = [obj[@"settings"] isKindOfClass:NSDictionary.class] ? obj[@"settings"] : obj;
    NSUInteger n = settings ? [CLDSettings.shared importAll:settings] : 0;
    CLDLog(@"settings import: %lu keys from %@", (unsigned long)n, url.lastPathComponent);
    [self rebuild];
    [self applyChrome];
    [CLDSheet showActionsFrom:self title:(n ? CLDL(@"Настройки загружены") : CLDL(@"Не получилось"))
                     subtitle:(n ? [NSString stringWithFormat:CLDL(@"применено настроек: %lu. Шрифт и таббар — после перезапуска."), (unsigned long)n]
                                 : CLDL(@"это не файл настроек kyotok"))
                      actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger i) {}];
}

- (void)applyChrome {
    CLDTheme *t = CLDTheme.shared;
    self.view.backgroundColor = t.bg;
    CLDInstallAccentBackdrop(self.view);
    self.glow.hidden = CLDMultiAccentEnabled();
    self.glow.colors = @[ (id)[t.glow colorWithAlphaComponent:0.28].CGColor, (id)t.bg.CGColor ];
    UINavigationBar *bar = self.navigationController.navigationBar;
    bar.tintColor = t.accentBright;
    NSDictionary *titleAttrs = @{
        NSForegroundColorAttributeName: t.textPrimary,
        NSFontAttributeName: [t displayFontOfSize:17 weight:UIFontWeightHeavy],
    };
    UINavigationBarAppearance *top = [UINavigationBarAppearance new];
    [top configureWithTransparentBackground];
    top.titleTextAttributes = titleAttrs;
    UINavigationBarAppearance *a = [UINavigationBarAppearance new];
    [a configureWithDefaultBackground];
    BOOL light = t.nothingLight;
    a.backgroundEffect = [UIBlurEffect effectWithStyle:light ? UIBlurEffectStyleSystemChromeMaterialLight : UIBlurEffectStyleSystemChromeMaterialDark];
    a.backgroundColor = [t.bg colorWithAlphaComponent:t.design == CLDDesignGlass ? 0.25 : 0.55];
    bar.tintColor = t.design == CLDDesignNothing ? t.textPrimary : t.accentBright;
    self.overrideUserInterfaceStyle = light ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark;
    a.shadowColor = UIColor.clearColor;
    a.titleTextAttributes = titleAttrs;
    bar.standardAppearance = a;
    bar.scrollEdgeAppearance = top;
    bar.compactAppearance = a;
    bar.compactScrollEdgeAppearance = top;
    self.extendedLayoutIncludesOpaqueBars = YES;
    self.edgesForExtendedLayout = UIRectEdgeAll;
    if (@available(iOS 15.0, *)) [self setContentScrollView:self.scroll forEdge:NSDirectionalRectEdgeTop];
    self.scroll.backgroundColor = UIColor.clearColor;
    self.search.backgroundColor = t.usesBlur ? [UIColor colorWithWhite:1 alpha:0.08] : t.surface2;
    self.search.textColor = t.textPrimary;
    self.search.tintColor = t.accentBright;
    self.search.keyboardAppearance = t.nothingLight ? UIKeyboardAppearanceLight : UIKeyboardAppearanceDark;
    self.search.tintColor = t.design == CLDDesignNothing ? t.textPrimary : t.accentBright;
    self.search.layer.borderWidth = t.design == CLDDesignMaterial && !t.hub ? 0 : 1;
    self.search.layer.borderColor = (_searchIndex ? [t.accentBright colorWithAlphaComponent:.5] : t.hairline).CGColor;
    self.search.font = [t bodyFontOfSize:16 weight:UIFontWeightRegular];
    self.search.layer.cornerRadius = t.hub ? 14 : 22;
    self.search.layer.cornerCurve = kCACornerCurveContinuous;
    self.search.clipsToBounds = YES;
    self.search.attributedPlaceholder = [[NSAttributedString alloc] initWithString:CLDL(@"Поиск по настройкам")
        attributes:@{NSForegroundColorAttributeName: t.textMuted}];
    if (self.search.rightView.tag == 4242) self.search.rightView = nil;
    self.search.rightViewMode = UITextFieldViewModeNever;
    self.search.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.search.leftView.tintColor = t.textMuted;
}

#pragma mark - Панель владельца

- (void)ownerAskUID {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"UID аккаунта TikTok") placeholder:CLDL(@"например 6912345678901234567") text:nil onDone:^(NSString *text) {
        NSString *uid = [CLDRegistry normalizeUID:text];
        if (uid) [ws ownerEditUID:uid name:nil];
    }];
}

- (void)ownerAskServer {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Сервер значков")
                    placeholder:@"https://kyotok.site/badges.json" text:CLDRegistry.shared.serverURL onDone:^(NSString *text) {
        [CLDRegistry.shared setServerURL:text];
        [ws rebuild];
    }];
}

- (void)ownerAskToken {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Токен записи сервера")
                    placeholder:CLDL(@"токен из WRITE_TOKENS — пусто, чтобы удалить") text:nil onDone:^(NSString *text) {
        [CLDRegistry.shared setPublishToken:text];
        [ws rebuild];
    }];
}

- (NSString *)labelForUID:(NSString *)uid {
    NSString *n = [CLDRegistry.shared nameForUID:uid];
    return n ? [NSString stringWithFormat:@"@%@ · %@", n, uid] : uid;
}

- (void)ownerShowGrantedPage:(NSInteger)page {
    NSArray<NSString *> *uids = CLDRegistry.shared.allUIDs;
    NSInteger pages = MAX(1, ((NSInteger)uids.count + kGrantedPage - 1) / kGrantedPage);
    page = MIN(MAX(page, 0), pages - 1);
    NSRange r = NSMakeRange((NSUInteger)(page * kGrantedPage), MIN((NSUInteger)kGrantedPage, uids.count - (NSUInteger)(page * kGrantedPage)));
    NSArray<NSString *> *slice = uids.count ? [uids subarrayWithRange:r] : @[];
    NSMutableArray *titles = [NSMutableArray array], *symbols = [NSMutableArray array];
    for (NSString *u in slice) {
        NSString *by = [CLDRegistry.shared granterSummaryForUID:u];
        NSString *n = [CLDRegistry.shared nameForUID:u];
        NSString *who = n ? [@"@" stringByAppendingString:n] : u;
        [titles addObject:by ? [NSString stringWithFormat:@"%@ — %@", who, by] : who];
        [symbols addObject:@"person.crop.circle"];
    }
    BOOL prev = page > 0, next = page < pages - 1;
    if (next) { [titles addObject:CLDL(@"Следующая страница")]; [symbols addObject:@"chevron.right"]; }
    if (prev) { [titles addObject:CLDL(@"Предыдущая страница")]; [symbols addObject:@"chevron.left"]; }
    __weak typeof(self) ws = self;
    NSString *sub = uids.count ? [NSString stringWithFormat:CLDL(@"Страница %ld из %ld · всего %lu"), (long)page + 1, (long)pages, (unsigned long)uids.count]
                               : CLDL(@"Пока никому не выдано.");
    [CLDSheet showActionsFrom:self title:CLDL(@"Выданные") subtitle:sub actions:titles symbols:symbols destructive:-1 onPick:^(NSInteger i) {
        if (i >= 0 && i < (NSInteger)slice.count) [ws ownerEditUID:slice[i] name:nil];
        else if (next && i == (NSInteger)slice.count) [ws ownerShowGrantedPage:page + 1];
        else if (prev) [ws ownerShowGrantedPage:page - 1];
    }];
}

- (NSString *)nickForUID:(NSString *)u {
    NSDictionary *seen = CLDRegistry.shared.lastViewed;
    return [seen[@"uid"] isEqualToString:u] ? seen[@"nick"] : nil;
}

- (void)ownerEditUID:(NSString *)u name:(NSString *)name {
    NSMutableArray *titles = [NSMutableArray array];
    for (CLDBadgeDef *d in [CLDRegistry.shared badgeDefsForUID:u]) [titles addObject:d.grantedBy ? [NSString stringWithFormat:CLDL(@"%@ (выдал @%@)"), d.title, d.grantedBy] : d.title];
    NSString *summary = [CLDL(@"Бейджи: ") stringByAppendingString:titles.count ? [titles componentsJoinedByString:@", "] : CLDL(@"нет")];
    BOOL owner = CLDRegistry.shared.canCreateCustom;
    NSMutableArray *actions = [@[CLDL(@"Бейджи")] mutableCopy], *symbols = [@[@"star.circle"] mutableCopy];
    NSArray<CLDBadgeDef *> *customs = owner ? [CLDRegistry.shared customDefsForUID:u] : @[];
    if (owner) {
        [actions addObjectsFromArray:@[CLDL(@"Создать кастомный бейдж"), CLDL(@"Удалить всё")]];
        [symbols addObjectsFromArray:@[@"seal", @"trash"]];
        if (customs.count) { [actions addObject:CLDL(@"Картинка кастомного бейджа")]; [symbols addObject:@"photo"]; }
    }
    __weak typeof(self) ws = self;
    NSString *title = name ? [NSString stringWithFormat:@"@%@ · %@", name, u] : [self labelForUID:u];
    [CLDSheet showActionsFrom:self title:title subtitle:summary actions:actions symbols:symbols
                  destructive:(owner ? 2 : -1) onPick:^(NSInteger i) {
        if (i == 0) [ws ownerPickBadges:u name:name];
        else if (i == 1) [ws ownerCreateCustomFor:u name:name];
        else if (i == 2) { [CLDRegistry.shared removeUID:u]; [ws rebuild]; }
        else if (i == 3) [ws ownerPickPictureFor:u among:customs];
    }];
}

- (void)ownerPickPictureFor:(NSString *)u among:(NSArray<CLDBadgeDef *> *)customs {
    if (customs.count == 1) { [self pickBadgePicture:customs.firstObject.bid uid:u]; return; }
    NSMutableArray *names = [NSMutableArray array], *syms = [NSMutableArray array];
    for (CLDBadgeDef *d in customs) { [names addObject:d.title]; [syms addObject:@"seal"]; }
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Какой бейдж") subtitle:nil actions:names symbols:syms destructive:-1 onPick:^(NSInteger i) {
        if (i >= 0 && i < (NSInteger)customs.count) [ws pickBadgePicture:customs[i].bid uid:u];
    }];
}

- (void)pickBadgePicture:(NSString *)cid uid:(NSString *)u {
    self.pickingBadge = @[u, cid];
    __weak typeof(self) ws = self;
    CLDPickPhoto(self, ^(UIImage *img) { [ws uploadBadgePicture:img]; });
}

- (void)uploadBadgePicture:(UIImage *)img {
    NSArray<NSString *> *pb = self.pickingBadge;
    self.pickingBadge = nil;
    if (pb.count != 2) return;
    __weak typeof(self) ws = self;
    [CLDRegistry.shared setImage:img forCustomBadge:pb[1] uid:pb[0] done:^(BOOL ok, NSString *msg) {
        [[UINotificationFeedbackGenerator new] notificationOccurred:ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
        [CLDSheet showActionsFrom:ws title:(ok ? CLDL(@"Готово") : CLDL(@"Не получилось")) subtitle:msg actions:@[CLDL(@"Ок")] symbols:@[@"checkmark"]
                      destructive:-1 onPick:^(__unused NSInteger i) {}];
        [ws rebuild];
    }];
}

- (void)ownerCreateCustomFor:(NSString *)u name:(NSString *)name {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Название бейджа") placeholder:CLDL(@"до 32 символов") text:nil onDone:^(NSString *title) {
        NSString *t = [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!t.length || !ws) return;
        [CLDSheet showTextFieldFrom:ws title:CLDL(@"Описание") placeholder:CLDL(@"за что выдан") text:nil onDone:^(NSString *desc) {
            NSString *cid = [CLDRegistry.shared createCustomBadgeTitled:t desc:desc forUID:u name:name nick:[ws nickForUID:u]];
            [ws rebuild];
            if (!cid) return;
            [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
            [CLDSheet showActionsFrom:ws title:CLDL(@"Картинка бейджа") subtitle:CLDL(@"своя картинка вместо значка-печати (квадрат, 96 px)")
                              actions:@[CLDL(@"Выбрать картинку"), CLDL(@"Без картинки")] symbols:@[@"photo", @"xmark"]
                          destructive:-1 onPick:^(NSInteger i) {
                if (i == 0) [ws pickBadgePicture:cid uid:u];
            }];
        }];
    }];
}

- (void)ownerExport {
    UIPasteboard.generalPasteboard.string = [CLDRegistry.shared exportJSON];
    NSString *sub = CLDRegistry.shared.hasPublishToken
        ? CLDL(@"JSON скопирован. Автопубликация включена — вручную ничего делать не нужно.")
        : CLDL(@"JSON скопирован. Загрузи его на сервер значков — у всех обновится при следующем запуске.");
    [CLDSheet showActionsFrom:self title:CLDL(@"Экспорт") subtitle:sub actions:@[CLDL(@"Готово")] symbols:@[@"checkmark"]
                  destructive:-1 onPick:^(__unused NSInteger i) {}];
}

- (void)ownerPickBadges:(NSString *)u name:(NSString *)name {
    NSMutableArray<NSString *> *ids = [NSMutableArray array];
    NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
    NSArray<NSString *> *cur = [CLDRegistry.shared badgesForUID:u];
    for (NSString *bid in CLDRegistry.shared.catalogIDs) {
        if (![CLDRegistry.shared canGrant:bid]) continue;
        [ids addObject:bid];
        [names addObject:[CLDRegistry.shared badgeForID:bid].title ?: bid];
        [states addObject:@([cur containsObject:bid])];
    }
    for (CLDBadgeDef *d in [CLDRegistry.shared badgeDefsForUID:u]) {
        if (!d.custom || ![CLDRegistry.shared canGrant:d.bid]) continue;
        [ids addObject:d.bid];
        [names addObject:[d.title stringByAppendingString:CLDL(@" (кастомный)")]];
        [states addObject:@YES];
    }
    __weak typeof(self) ws = self;
    NSString *sub = CLDRegistry.shared.canCreateCustom ? CLDL(@"градиент ника приходит вместе с бейджем")
                                                       : CLDL(@"developer не выдаёт Owner, Developer и кастомные");
    [CLDSheet showSwitchListFrom:self title:[CLDL(@"Бейджи ") stringByAppendingString:[self labelForUID:u]] subtitle:sub
                           items:names states:states emptyText:CLDL(@"Нечего выдавать.") onToggle:^(NSInteger i, BOOL on) {
        [CLDRegistry.shared setBadge:ids[i] granted:on forUID:u name:name nick:[ws nickForUID:u]];
        [ws rebuild];
    }];
}

#pragma mark - Мои значки

- (void)pickMyGradient {
    NSString *uid = [CLDRegistry.shared currentUID];
    NSArray<CLDBadgeDef *> *defs = [CLDRegistry.shared nicknamePalettesForUID:uid];
    if (!defs.count) return;
    NSMutableArray *options = [@[CLDLocalized(@"Automatic", @"Автоматически", @"自動"),
                                  CLDLocalized(@"Off", @"Выключить", @"オフ")] mutableCopy];
    NSMutableArray *images = [@[CLDGradSwatch(0x47A76A, 0xA9DEB7), CLDGradSwatch(0x333333, 0x333333)] mutableCopy];
    BOOL enabled = CLDRegistry.shared.nickGradientOn;
    NSString *pick = [CLDRegistry.shared pickedGradient];
    NSInteger sel = enabled ? 0 : 1;
    for (CLDBadgeDef *d in defs) {
        if (enabled && [d.bid isEqualToString:pick]) sel = (NSInteger)options.count;
        [options addObject:d.title];
        [images addObject:CLDGradSwatch(d.c1, d.c2)];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:CLDL(@"Градиент ника") options:options images:images selected:sel onPick:^(NSInteger i) {
        if (![uid isEqualToString:CLDRegistry.shared.currentUID] || i < 0 || (NSUInteger)i >= options.count) return;
        NSString *palette = i >= 2 ? defs[(NSUInteger)i - 2].bid : i == 1 ? pick : nil;
        [CLDRegistry.shared setNicknamePalette:palette enabled:i != 1];
        [ws rebuild];
        [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
    }];
}

#pragma mark - Иконка приложения

- (NSArray<NSString *> *)appIconIDs {
    return @[@"", @"sumi_ink", @"sumi_sakura", @"sumi_moon", @"sumi_gold", @"sumi_porcelain"];
}
- (NSArray<NSString *> *)appIconNames {
    return @[@"Nox", CLDLocalized(@"Titanium", @"Титан", @"チタン"),
             CLDLocalized(@"Rose", @"Роза", @"ローズ"), CLDLocalized(@"Ember", @"Жар", @"残り火"),
             CLDLocalized(@"Gold", @"Золото", @"ゴールド"), CLDLocalized(@"Frost", @"Иней", @"霜")];
}

- (NSString *)currentIconID {
    __block NSString *current;
    CLDWithInstalledBundleIdentity(^{ current = UIApplication.sharedApplication.alternateIconName ?: @""; });
    return [[self appIconIDs] containsObject:current] ? current : @"";
}

- (NSString *)appIconName {
    return [self appIconNames][[[self appIconIDs] indexOfObject:[self currentIconID]]];
}

- (NSArray<UIImage *> *)iconPreviewsOfSize:(CGFloat)side {
    NSMutableArray<UIImage *> *images = [NSMutableArray arrayWithCapacity:[self appIconIDs].count];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
    for (NSString *identifier in [self appIconIDs]) {
        NSString *name = identifier.length ? [@"cld_icon_" stringByAppendingString:identifier] : @"cld_logo";
        UIImage *image = [UIImage imageNamed:name] ?: [UIImage systemImageNamed:@"seal"];
        [images addObject:[renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
            CGRect bounds = CGRectMake(0, 0, side, side);
            [[UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:side * 0.225] addClip];
            [image drawInRect:bounds];
        }]];
    }
    return images;
}

- (void)applyAppIconAtIndex:(NSInteger)index {
    NSArray<NSString *> *identifiers = [self appIconIDs];
    if (_iconChangePending || index < 0 || (NSUInteger)index >= identifiers.count) return;
    UIApplication *app = UIApplication.sharedApplication;
    NSString *identifier = identifiers[(NSUInteger)index];
    if ([[self currentIconID] isEqualToString:identifier]) return;
    _iconChangePending = YES;
    __weak typeof(self) weakSelf = self;
    void (^completion)(NSError *) = ^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) ws = weakSelf;
            if (!ws) return;
            ws->_iconChangePending = NO;
            [ws rebuild];
            if (!error) return;
            CLDLog(@"app icon: %@", error);
            NSString *title = CLDLocalized(@"Could not change the icon", @"Не удалось сменить иконку", @"アイコンを変更できませんでした");
            NSString *message = CLDLocalized(@"iOS kept the current Home Screen icon.", @"iOS сохранила текущую иконку на экране «Домой».", @"ホーム画面のアイコンは変更されていません。");
            [ws whenNoSheet:^{
                [CLDSheet showActionsFrom:ws title:title subtitle:message actions:@[CLDL(@"Понятно")]
                                    symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger option) {}];
            } tries:0];
        });
    };
    CLDWithInstalledBundleIdentity(^{
        [app setAlternateIconName:identifier.length ? identifier : nil completionHandler:completion];
    });
}

- (void)pickAppIcon {
    if (!CLDAppSupportsAlternateIcons()) {
        NSString *message = CLDLocalized(@"This installation does not include alternate icons. Download the latest ready-made IPA from the KyoTok release page.",
                                         @"В этой установке нет альтернативных иконок. Скачай готовый IPA со страницы загрузок KyoTok.",
                                         @"このインストールには追加のアイコンが含まれていません。KyoTokの配布ページで最新のIPAを入手してください。");
        [CLDSheet showActionsFrom:self title:CLDL(@"Иконки недоступны") subtitle:message
                          actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger i) {}];
        return;
    }
    NSString *cur = [self currentIconID];
    __weak typeof(self) ws = self;
    if (CLDTheme.shared.hub) {
        CLDShowIconGallery(self, [self appIconNames], [self iconPreviewsOfSize:92],
                           (NSInteger)[[self appIconIDs] indexOfObject:cur], ^(NSInteger i) {
            [ws whenNoSheet:^{ [ws applyAppIconAtIndex:i]; } tries:0];
        });
        return;
    }
    [CLDSheet showOptionsFrom:self title:CLDL(@"Иконка приложения") options:[self appIconNames] images:[self iconPreviewsOfSize:30]
                     selected:(NSInteger)[[self appIconIDs] indexOfObject:cur] onPick:^(NSInteger i) {
        [ws whenNoSheet:^{ [ws applyAppIconAtIndex:i]; } tries:0];
    }];
}

- (void)pickCustomIconImage {
    __weak typeof(self) ws = self;
    CLDPickPhoto(self, ^(UIImage *img) { [ws shareIconProfileWithImage:img]; });
}

static char CLDReportPhotoCompletionKey;

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    void (^reportPhoto)(UIImage *) = objc_getAssociatedObject(picker, &CLDReportPhotoCompletionKey);
    if (reportPhoto) {
        NSItemProvider *provider = results.firstObject.itemProvider;
        [picker dismissViewControllerAnimated:YES completion:^{
            if (!provider) return;
            if (![provider canLoadObjectOfClass:UIImage.class]) { reportPhoto(nil); return; }
            [provider loadObjectOfClass:UIImage.class completionHandler:^(id value, __unused NSError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{ reportPhoto([value isKindOfClass:UIImage.class] ? value : nil); });
            }];
        }];
        return;
    }
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *ip = results.firstObject.itemProvider;
    BOOL badge = self.pickingBadge != nil;
    if (![ip canLoadObjectOfClass:UIImage.class]) { self.pickingBadge = nil; return; }
    __weak typeof(self) ws = self;
    [ip loadObjectOfClass:UIImage.class completionHandler:^(id obj, __unused NSError *e) {
        if (![obj isKindOfClass:UIImage.class]) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (badge) [ws uploadBadgePicture:obj];
            else [ws shareIconProfileWithImage:obj];
        });
    }];
}

static int CLDServeOnce(NSData *body, NSString *type) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return 0;
    int yes = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof yes);
    struct sockaddr_in a = {0};
    a.sin_len = sizeof a;
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    a.sin_port = 0;
    socklen_t len = sizeof a;
    if (bind(fd, (struct sockaddr *)&a, sizeof a) != 0 || listen(fd, 4) != 0 || getsockname(fd, (struct sockaddr *)&a, &len) != 0) { close(fd); return 0; }
    int port = ntohs(a.sin_port);
    UIApplication *app = UIApplication.sharedApplication;
    __block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithName:@"cld.iconProfile" expirationHandler:^{ close(fd); }];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + 60;
        int served = 0;
        while (CFAbsoluteTimeGetCurrent() < until && served < 3) {
            fd_set set; FD_ZERO(&set); FD_SET(fd, &set);
            struct timeval tv = { 1, 0 };
            if (select(fd + 1, &set, NULL, NULL, &tv) <= 0) continue;
            int c = accept(fd, NULL, NULL);
            if (c < 0) break;
            char buf[2048];
            (void)recv(c, buf, sizeof buf, 0);
            NSString *head = [NSString stringWithFormat:@"HTTP/1.1 200 OK\r\nContent-Type: %@\r\nContent-Length: %lu\r\nContent-Disposition: attachment; filename=\"kyotok-icon.mobileconfig\"\r\nConnection: close\r\n\r\n",
                              type, (unsigned long)body.length];
            NSData *h = [head dataUsingEncoding:NSUTF8StringEncoding];
            send(c, h.bytes, h.length, 0);
            send(c, body.bytes, body.length, 0);
            close(c);
            served++;
        }
        close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{ [app endBackgroundTask:task]; task = UIBackgroundTaskInvalid; });
    });
    return port;
}

- (void)shareIconProfileWithImage:(UIImage *)img {
    CGFloat side = MIN(img.size.width, img.size.height);
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = 1;
    UIImage *icon = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(180, 180) format:f] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        CGFloat k = 180.0 / side;
        [img drawInRect:CGRectMake(-(img.size.width - side) / 2.0 * k, -(img.size.height - side) / 2.0 * k, img.size.width * k, img.size.height * k)];
    }];
    NSData *png = UIImagePNGRepresentation(icon);
    if (!png) return;
    NSString *clipUUID = NSUUID.UUID.UUIDString, *rootUUID = NSUUID.UUID.UUIDString;
    NSDictionary *profile = @{
        @"PayloadType": @"Configuration", @"PayloadVersion": @1,
        @"PayloadIdentifier": [@"com.kyotok.icon." stringByAppendingString:rootUUID],
        @"PayloadUUID": rootUUID, @"PayloadDisplayName": CLDL(@"kyotok — своя иконка"),
        @"PayloadDescription": CLDL(@"Ярлык на экран «Домой», открывает TikTok."),
        @"PayloadRemovalDisallowed": @NO,
        @"PayloadContent": @[ @{
            @"PayloadType": @"com.apple.webClip.managed", @"PayloadVersion": @1,
            @"PayloadIdentifier": [@"com.kyotok.icon.clip." stringByAppendingString:clipUUID],
            @"PayloadUUID": clipUUID, @"PayloadDisplayName": @"kyotok",
            @"Label": @"kyotok", @"URL": @"snssdk1233://", @"Icon": png,
            @"IsRemovable": @YES, @"FullScreen": @YES, @"Precomposed": @YES, @"IgnoreManifestScope": @YES,
        } ],
    };
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:profile format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (!data) return;
    [CLDSheet showActionsFrom:self title:CLDL(@"Своя иконка")
                     subtitle:CLDL(@"iOS меняет иконку приложения только на встроенные, поэтому твоя картинка станет ярлыком TikTok на экране «Домой». Нажми «Установить»: откроется Safari и загрузит профиль, затем Настройки → «Профиль загружен» → Установить. Старую иконку можно убрать в Библиотеку приложений.")
                      actions:@[CLDL(@"Установить"), CLDL(@"Отмена")] symbols:@[@"square.and.arrow.down", @"xmark"]
                  destructive:-1 onPick:^(NSInteger i) {
        if (i != 0) return;
        int port = CLDServeOnce(data, @"application/x-apple-aspen-config");
        if (!port) { CLDLog(@"icon profile: no local port"); return; }
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/kyotok-icon.mobileconfig", port]];
        [UIApplication.sharedApplication openURL:u options:@{} completionHandler:nil];
    }];
}

#pragma mark - Огонёк

- (NSInteger)streakTimeIndex {
    NSInteger m = [CLDSettings.shared integerForKey:@"streak.sendMinute"];
    NSArray *mins = @[@0, @360, @540, @720, @900, @1080, @1260];
    NSUInteger i = [mins indexOfObject:@(m)];
    return i == NSNotFound ? 0 : (NSInteger)i;
}

- (NSString *)streakTimeName {
    NSArray *names = @[CLDL(@"В любое время"), @"06:00", @"09:00", @"12:00", @"15:00", @"18:00", @"21:00"];
    return names[[self streakTimeIndex]];
}

- (void)showStreakPeople {
    __weak typeof(self) ws = self;
    [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(NSArray<CLDStreakContactEntry *> *entries, __unused BOOL ok) {
        CLDStreak *streak = CLDStreak.shared;
        NSMutableArray<NSString *> *uids = [NSMutableArray array];
        NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
        for (CLDStreakContactEntry *e in entries) {
            if (!e.uid.length || [uids containsObject:e.uid]) continue;
            if (e.status == CLDStreakDialogStatusExpired || e.days <= 0) continue;
            [uids addObject:e.uid];
            NSString *who = e.username.length ? [@"@" stringByAppendingString:e.username]
                          : (e.nickname.length && ![e.nickname isEqualToString:e.uid] ? e.nickname : e.uid);
            [names addObject:[NSString stringWithFormat:@"%@ · 🔥 %ld", who, (long)e.days]];
            [states addObject:@([streak isConsented:e.uid])];
        }
        for (NSString *uid in (entries.count ? @[] : streak.knownUIDs)) {
            if ([uids containsObject:uid]) continue;
            id rec = [streak respondsToSelector:NSSelectorFromString(@"contacts")] ? [[streak valueForKey:@"contacts"] objectForKey:uid] : nil;
            if ([rec isKindOfClass:NSDictionary.class] && [rec[@"days"] integerValue] <= 0) continue;
            [uids addObject:uid];
            NSString *un = [rec isKindOfClass:NSDictionary.class] && [rec[@"username"] isKindOfClass:NSString.class] ? rec[@"username"] : nil;
            NSString *who = un.length ? [@"@" stringByAppendingString:un] : [streak nameForUID:uid];
            NSInteger d = [rec isKindOfClass:NSDictionary.class] ? [rec[@"days"] integerValue] : 0;
            [names addObject:d > 0 ? [NSString stringWithFormat:@"%@ · 🔥 %ld", who, (long)d] : who];
            [states addObject:@([streak isConsented:uid])];
        }
        typeof(self) ss = ws;
        if (!ss) return;
        [CLDSheet showSwitchListFrom:ss title:CLDL(@"Кому продлевать") subtitle:CLDL(@"вкл — продлевать огонёк этому человеку")
                               items:names states:states
                           emptyText:CLDL(@"Пусто. Человек появится здесь, когда TikTok покажет огонёк с ним в чате.")
                            onToggle:^(NSInteger i, BOOL on) {
            [CLDStreak.shared setConsented:on forUID:uids[i]];
            [ws rebuild];
        }];
    }];
}

- (NSString *)streakContentName {
    CLDStreak *st = CLDStreak.shared;
    if (st.contentType != CLDStreakContentTypeSticker) return CLDL(@"текст");
    for (CLDStreakStickerCandidate *c in st.ownStickers)
        if ([c.stickerID isEqualToString:st.selectedStickerID] && c.displayName.length) return c.displayName;
    return CLDL(@"стикер");
}
void CLDShowStickerPicker(UIViewController *host, void (^done)(void));
- (void)pickStreakContent {
    __weak typeof(self) ws = self;
    CLDShowStickerPicker(self, ^{ [ws rebuild]; });
}

- (void)showStreakJournal {
    NSArray<NSString *> *lines = CLDStreak.shared.journalLines;
    NSString *preview = lines.count ? [[lines subarrayWithRange:NSMakeRange(0, MIN(lines.count, (NSUInteger)6))]
                                       componentsJoinedByString:@"\n"]
                                    : CLDL(@"Пока пусто.");
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Журнал огонька") subtitle:preview
                      actions:@[CLDL(@"Собрать логи огонька"), CLDL(@"Скопировать журнал"), CLDL(@"Очистить журнал")]
                      symbols:@[@"ladybug", @"doc.on.doc", @"trash"] destructive:2 onPick:^(NSInteger i) {
        if (i == 0) {
            [CLDStreak.shared reloadAllStreaksWithPagination:NO completion:^(__unused NSArray *e, __unused BOOL ok) {
                [ws saveDiagnostic:[CLDStreak.shared diagnosticReport] name:@"kyotok-streak.txt"];
            }];
        } else if (i == 1) UIPasteboard.generalPasteboard.string = [lines componentsJoinedByString:@"\n"];
        else if (i == 2) { [CLDStreak.shared clearJournal]; [ws rebuild]; }
    }];
}

- (void)showAwardCode {
    NSString *uid = CLDRegistry.shared.currentUID;
    NSString *verificationNeeded = CLDLocalized(@"Verify your TikTok profile first", @"Сначала подтверди профиль TikTok", @"先にTikTokプロフィールを認証してください");
    if (!uid.length || !CLDVerifyToken(uid).length) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:verificationNeeded];
        return;
    }

    NSString *title = CLDLocalized(@"Personal badge code", @"Персональный код бейджа", @"バッジの個人コード");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
        message:CLDLocalized(@"Use the code issued for this TikTok profile.",
                            @"Введи код, выданный для этого профиля TikTok.",
                            @"このTikTokプロフィールに発行されたコードを入力してください。")
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"KYO-XXXXXX-XXXXXX";
        field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Redeem", @"Активировать", @"使う")
                        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *code = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].uppercaseString;
        NSString *current = CLDRegistry.shared.currentUID;
        NSString *proof = CLDVerifyToken(current);
        if (![uid isEqualToString:current] || !proof.length) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:verificationNeeded];
            return;
        }
        NSString *invalid = CLDLocalized(@"Code unavailable for this profile", @"Код недоступен для этого профиля", @"このプロフィールではコードを使用できません");
        if (!code.length || [code rangeOfString:@"^[A-Z0-9-]{4,24}$" options:NSRegularExpressionSearch].location == NSNotFound) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:invalid];
            return;
        }
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(@"/account/redeem")]];
        request.HTTPMethod = @"POST";
        [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [request setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
        request.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"uid": uid, @"code": code} options:0 error:nil];
        CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *response, __unused NSError *error) {
            NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            id value = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSDictionary *result = [value isKindOfClass:NSDictionary.class] ? value : nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
                CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
                if (status == 200 && [result[@"ok"] isEqual:@YES]) {
                    [CLDRegistry.shared refreshShared];
                    NSString *success = [result[@"alreadyOwned"] isEqual:@YES]
                        ? CLDLocalized(@"Badge already in your wardrobe", @"Бейдж уже в гардеробе", @"バッジはすでにワードローブにあります")
                        : CLDLocalized(@"Badge added to your wardrobe", @"Бейдж добавлен в гардероб", @"バッジがワードローブに追加されました");
                    [hud finishWithTitle:success subtitle:nil];
                } else if (status == 401) [hud failWithTitle:verificationNeeded];
                else if (status == 409) [hud failWithTitle:CLDLocalized(@"Code already used", @"Код уже использован", @"コードは使用済みです")];
                else if (status == 404 || status == 400) [hud failWithTitle:invalid];
                else [hud failWithTitle:CLDLocalized(@"Could not redeem the code", @"Не удалось активировать код", @"コードを使用できませんでした")];
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showTopTabsPicker {
    NSArray<NSString *> *keys = CLDTopTabsKnown();
    NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
    for (NSString *k in keys) {
        [names addObject:CLDTopTabTitle(k) ?: k];
        [states addObject:@(!CLDTopTabHidden(k))];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDLocalized(@"Feed categories and actions", @"Категории и кнопки ленты", @"フィードのカテゴリとボタン")
                        subtitle:CLDLocalized(@"The active category stays visible. You can still swipe between categories.",
                                              @"Активная категория остаётся видимой. Между категориями можно переключаться свайпом.",
                                              @"選択中のカテゴリは表示されます。カテゴリ間はスワイプで移動できます。")
                           items:names states:states
                       emptyText:CLDL(@"Открой ленту — вкладки появятся здесь.")
                        onToggle:^(NSInteger i, BOOL on) {
        if (i < 0 || (NSUInteger)i >= keys.count) return;
        CLDSetTopTabHidden(keys[(NSUInteger)i], !on);
        [ws rebuild];
    }];
}

- (CLDRowView *)readAllScopeRow {
    NSArray<NSString *> *labels = @[
        CLDLocalized(@"Ask every time", @"Спрашивать каждый раз", @"毎回確認する"),
        CLDLocalized(@"Chats and activity", @"Чаты и уведомления", @"チャットと通知"),
        CLDLocalized(@"Chats only", @"Только чаты", @"チャットのみ"),
        CLDLocalized(@"Activity only", @"Только уведомления", @"通知のみ"),
        CLDLocalized(@"Chats on this device", @"Чаты на этом устройстве", @"この端末内のチャット"),
    ];
    NSString *title = CLDLocalized(@"Default selection", @"Выбор по умолчанию", @"既定の選択");
    NSInteger mode = [CLDSettings.shared integerForKey:@"inbox.readAllScope"];
    if (mode < 0 || (NSUInteger)mode >= labels.count) mode = 0;
    __weak typeof(self) ws = self;
    return [self valueRow:@"list.bullet" title:title value:labels[(NSUInteger)mode] tap:^{
        [CLDSheet showOptionsFrom:ws title:title options:labels swatches:nil selected:mode onPick:^(NSInteger i) {
            if (i < 0 || (NSUInteger)i >= labels.count) return;
            [CLDSettings.shared setInteger:i forKey:@"inbox.readAllScope"];
            [ws rebuild];
        }];
    }];
}

#pragma mark - Дополнительно

- (void)showMore {
    BOOL flex = [CLDSettings.shared boolForKey:@"debug.flex"];
    NSArray *actions = @[CLDL(@"Совместимость"), flex ? CLDL(@"Флекс: выключить") : CLDL(@"Флекс: включить"),
                         CLDL(@"Очистить логи")];
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Логи и совместимость") subtitle:nil
                      actions:actions symbols:@[@"checkmark.shield", @"scope", @"trash"] destructive:2 onPick:^(NSInteger i) {
        if (i == 0) [ws whenNoSheet:^{ [ws showCompatibility]; } tries:0];
        else if (i == 1) {
            [CLDSettings.shared setBool:!flex forKey:@"debug.flex"];
            if (!flex) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [CLDSheet showActionsFrom:ws title:CLDL(@"Флекс включён")
                                 subtitle:CLDL(@"Нажми кружок, потом любой элемент — появится его адрес, «Копировать» — и пришли его. Удержи кружок — журнал мода и сеть. Кружок можно перетаскивать.")
                                  actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger j) {}];
            });
        }
        else if (i == 2) [CLDLogger clear];
    }];
}

- (void)showCompatibility {
    NSArray *classes = @[@"TTVideoEngine", @"AWENewFeedTableViewController", @"AWEIMUserMessageCellView"];
    NSArray *titles = @[CLDL(@"Подсветка видео"), CLDL(@"Автоскролл"), CLDL(@"Вращение аватарок")];
    NSMutableArray *status = [NSMutableArray arrayWithObject:[NSString stringWithFormat:@"TikTok %@ · %@", CLDActualTikTokVersion(), CLD_RELEASE_ID]];
    for (NSUInteger i = 0; i < classes.count; i++) {
        BOOL available = NSClassFromString(classes[i]) != Nil;
        [status addObject:[NSString stringWithFormat:@"%@ · %@", titles[i], available ? CLDL(@"Класс найден") : CLDL(@"Класс отсутствует")]];
    }
    [CLDSheet showActionsFrom:self title:CLDL(@"Совместимость") subtitle:[status componentsJoinedByString:@"\n"]
                       actions:@[CLDL(@"Закрыть")] symbols:nil destructive:-1 onPick:^(__unused NSInteger i) {}];
}

- (NSString *)developerReportText {
    NSMutableString *diagnostics = [[self logReport] mutableCopy];
    [diagnostics appendString:@"\n\n==== UI layout ====\n"];
    [diagnostics appendString:self.uiSnapshot ?: CLDUIDump()];
    [diagnostics appendString:@"\n==== IM / streak compatibility ====\n"];
    [diagnostics appendString:CLDRuntimeDiagnosticReport()];
    NSString *report = diagnostics;
    NSArray *rules = @[
        @"(?im)^.*(?:authorization|bearer|token|cookie|social\\.secret|password|пароль|токен).*$",
        @"(?im)^.*(?:profile badges: nick=|flex:).*$",
        @"(?i)https?://[^\\s,<>]+",
        @"(?i)[a-z0-9._%+-]+@[a-z0-9.-]+\\.[a-z]{2,}",
        @"(?i)@[a-z0-9_.]{2,}",
        @"\\b(?:\\d{1,3}\\.){3}\\d{1,3}\\b",
        @"\\b[0-9]{10,}\\b",
        @"(?i)\\b[0-9a-f]{24,}\\b",
    ];
    for (NSString *rule in rules)
        report = [report stringByReplacingOccurrencesOfString:rule withString:CLDL(@"[скрыто]") options:NSRegularExpressionSearch range:NSMakeRange(0, report.length)];
    return [NSString stringWithFormat:@"%@ · %@ · %@\n%@\n%@\n\n%@", CLDVersionString(), CLD_RELEASE_ID, CLDActualTikTokVersion(), CLDL(@"Шаги для повторения:"), CLDL(@"1. Что ты делал(а)?\n2. Что ожидалось?\n3. Что произошло?"), report];
}
static BOOL CLDIsOurs(UIView *v) {
    if ([NSStringFromClass(v.class) hasPrefix:@"CLD"]) return v.bounds.size.height > 150;
    UIResponder *r = v.nextResponder;
    if ([r isKindOfClass:UINavigationController.class]) r = ((UINavigationController *)r).viewControllers.firstObject;
    return [r isKindOfClass:UIViewController.class] && [NSStringFromClass(r.class) hasPrefix:@"CLD"];
}

static NSString *CLDHexCG(CGColorRef c) {
    if (!c) return @"-";
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![[UIColor colorWithCGColor:c] getRed:&r green:&g blue:&b alpha:&a]) return @"?";
    return [NSString stringWithFormat:@"%02X%02X%02X/%.2f", (int)lround(r * 255), (int)lround(g * 255), (int)lround(b * 255), a];
}

static void CLDDumpLayer(CALayer *l, int depth, NSMutableString *out, NSUInteger *lines) {
    if (*lines > 1900 || depth > 70) return;
    CGRect w = [l convertRect:l.bounds toLayer:nil];
    NSString *who = [l.delegate isKindOfClass:UIView.class] ? NSStringFromClass([(id)l.delegate class]) : NSStringFromClass(l.class);
    NSMutableString *line = [NSMutableString stringWithFormat:@"%*sL %@%@ (%.0f,%.0f %.0fx%.0f)", depth, "", who,
                             l.name.length ? [NSString stringWithFormat:@" [%@]", l.name] : @"", w.origin.x, w.origin.y, w.size.width, w.size.height];
    if (l.hidden) [line appendString:@" HIDDEN"];
    if (l.opacity < 1) [line appendFormat:@" op=%.2f", l.opacity];
    if (l.backgroundColor && CGColorGetAlpha(l.backgroundColor) > 0) [line appendFormat:@" bg=%@", CLDHexCG(l.backgroundColor)];
    if (l.borderWidth > 0) [line appendFormat:@" border=%.1f/%@", l.borderWidth, CLDHexCG(l.borderColor)];
    if (l.cornerRadius > 0) [line appendFormat:@" r=%.0f%@", l.cornerRadius, l.masksToBounds ? @"c" : @""];
    if (l.contents) [line appendString:@" CONTENTS"];
    if ([l isKindOfClass:CAShapeLayer.class]) {
        CAShapeLayer *sh = (CAShapeLayer *)l;
        CGRect pb = sh.path ? CGPathGetBoundingBox(sh.path) : CGRectZero;
        [line appendFormat:@" path=%.0fx%.0f fill=%@ stroke=%@ lw=%.1f end=%.2f", pb.size.width, pb.size.height,
            CLDHexCG(sh.fillColor), CLDHexCG(sh.strokeColor), sh.lineWidth, sh.strokeEnd];
    }
    if ([l isKindOfClass:CAGradientLayer.class]) {
        NSMutableArray *cs = [NSMutableArray array];
        for (id c in ((CAGradientLayer *)l).colors) [cs addObject:CLDHexCG((__bridge CGColorRef)c)];
        [line appendFormat:@" colors=%@", [cs componentsJoinedByString:@","]];
    }
    if (l.mask) {
        CALayer *m = l.mask;
        CGRect pb = [m isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)m).path ? CGPathGetBoundingBox(((CAShapeLayer *)m).path) : CGRectZero;
        [line appendFormat:@" MASK=%@%@ path=%.0fx%.0f", NSStringFromClass(m.class), m.name.length ? [NSString stringWithFormat:@"[%@]", m.name] : @"",
            pb.size.width, pb.size.height];
    }
    [out appendFormat:@"%@\n", line];
    (*lines)++;
    for (CALayer *sub in l.sublayers) CLDDumpLayer(sub, depth + 1, out, lines);
}

static int gLayerDumps;

static void CLDDumpView(UIView *v, int depth, CGFloat top, NSMutableString *out, NSUInteger *lines) {
    {
        if (*lines > 1500 || depth > 45 || CLDIsOurs(v)) return;
        CGRect w = [v convertRect:v.bounds toView:nil];
        if (CGRectGetMaxY(w) < top || w.size.width < 1 || w.size.height < 1) return;
        CGFloat r = 0, g = 0, b = 0, a = 0;
        NSString *bg = [v.backgroundColor getRed:&r green:&g blue:&b alpha:&a]
            ? [NSString stringWithFormat:@" bg=%02X%02X%02X/%.2f", (int)(r * 255), (int)(g * 255), (int)(b * 255), a] : @"";
        NSString *fontNote = @"";
        @try {
            id font = nil;
            id layout = [v respondsToSelector:NSSelectorFromString(@"textLayout")] ? [v valueForKey:@"textLayout"] : nil;
            NSAttributedString *at = [layout respondsToSelector:@selector(text)] ? [layout valueForKey:@"text"] : nil;
            if ([at isKindOfClass:NSAttributedString.class] && at.length) {
                font = [at attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
            }
            if (!font && [v respondsToSelector:@selector(font)]) font = [(id)v font];
            if ([font isKindOfClass:UIFont.class])
                fontNote = [NSString stringWithFormat:@" font=%@/%.0f", ((UIFont *)font).fontName, ((UIFont *)font).pointSize];
        } @catch (__unused NSException *e) {}
        [out appendFormat:@"%*s%@ (%.0f,%.0f %.0fx%.0f)%@%@%@%@%@%@\n", depth, "", NSStringFromClass(v.class),
            w.origin.x, w.origin.y, w.size.width, w.size.height,
            v.hidden ? @" HIDDEN" : @"", v.alpha < 1 ? [NSString stringWithFormat:@" a=%.2f", v.alpha] : @"", bg,
            v.layer.mask ? @" MASK" : @"",
            v.layer.cornerRadius > 0 ? [NSString stringWithFormat:@" r=%.0f%@", v.layer.cornerRadius, v.layer.masksToBounds ? @"c" : @""] : @"", fontNote];
        (*lines)++;
        if (v.hidden) return;
        NSString *cls = NSStringFromClass(v.class);
        if (gLayerDumps < 6 && ([cls isEqualToString:@"TTKStoryAvatarView"] || [cls containsString:@"AvatarRingView"])) {
            gLayerDumps++;
            CLDDumpLayer(v.layer, depth + 1, out, lines);
            return;
        }
        for (UIView *s in v.subviews) CLDDumpView(s, depth + 1, top, out, lines);
    }
}

NSString *CLDUIDump(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"kyotok UI dump (whole screen)\n"];
    CGFloat top = 0;
    NSUInteger lines = 0;
    gLayerDumps = 0;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *win in ((UIWindowScene *)s).windows) {
            [out appendFormat:@"== %@ level=%.0f%@\n", NSStringFromClass(win.class), win.windowLevel, win.hidden ? @" HIDDEN" : @""];
            if (!win.hidden) CLDDumpView(win, 0, top, out, &lines);
        }
    }
    return out;
}

- (NSString *)logReport {
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    NSMutableString *r = [NSMutableString stringWithFormat:@"kyotok log · TikTok %@ (%@) · iOS %@ · %@\n",
        info[@"CFBundleShortVersionString"], info[@"CFBundleVersion"],
        UIDevice.currentDevice.systemVersion, UIDevice.currentDevice.model];
    CLDSettings *settings = CLDSettings.shared;
    NSURL *api = [NSURL URLWithString:CLDServerBaseURL()];
    [r appendFormat:@"API endpoint: %@:%@\nLow Power Mode: %d · Reduce Motion: %d · VoiceOver: %d\n",
        api.host ?: @"?", api.port ?: @443, NSProcessInfo.processInfo.isLowPowerModeEnabled,
        UIAccessibilityIsReduceMotionEnabled(), UIAccessibilityIsVoiceOverRunning()];
    [r appendFormat:@"Effective: ambient=%d · performance=%d\n\n==== Settings ====\n",
        [settings boolForKey:@"video.ambient"], settings.perfMode];
    NSDictionary *all = [settings exportAll];
    for (NSString *key in [all.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        id value = all[key];
        if ([value isKindOfClass:NSNumber.class]) [r appendFormat:@"%@=%@\n", key, value];
        else if ([value isKindOfClass:NSArray.class]) [r appendFormat:@"%@ (%lu items)\n", key, (unsigned long)[value count]];
    }
    [r appendString:@"\n==== Mod log ====\n"];
    [r appendString:[CLDLogger dump]];
    NSString *crashes = CLDCrashReportText(3);
    if (crashes) { [r appendString:CLDL(@"\n==== прошлые вылеты ====\n")]; [r appendString:crashes]; }
    return r;
}

- (void)shareDeveloperReport {
    [self whenNoSheet:^{
        CLDTheme *theme = CLDTheme.shared;
        UIViewController *preview = [UIViewController new];
        preview.title = CLDL(@"Предпросмотр отчёта");
        preview.view.backgroundColor = theme.bg;
        UITextView *text = [UITextView new];
        text.translatesAutoresizingMaskIntoConstraints = NO;
        text.text = [self developerReportText];
        text.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
        text.backgroundColor = theme.surface;
        text.textColor = theme.textPrimary;
        text.layer.cornerRadius = 14;
        text.textContainerInset = UIEdgeInsetsMake(14, 14, 14, 14);
        text.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
        [preview.view addSubview:text];
        UILayoutGuide *safe = preview.view.safeAreaLayoutGuide;
        [NSLayoutConstraint activateConstraints:@[
            [text.topAnchor constraintEqualToAnchor:safe.topAnchor constant:10],
            [text.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
            [text.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
            [text.bottomAnchor constraintEqualToAnchor:preview.view.keyboardLayoutGuide.topAnchor constant:-10],
        ]];
        __block UIImage *attachment = nil;
        __block NSUInteger attachmentGeneration = 0;
        __weak UIViewController *weakPreview = preview;
        void (^acceptScreenshot)(UIImage *) = ^(UIImage *edited) {
            attachment = edited;
            weakPreview.title = CLDL(@"Отчёт со снимком");
        };
        UIAction *close = [UIAction actionWithTitle:CLDL(@"Закрыть") image:[UIImage systemImageNamed:@"xmark"] identifier:nil handler:^(__unused UIAction *action) {
            [weakPreview dismissViewControllerAnimated:YES completion:nil];
        }];
        UIAction *photo = [UIAction actionWithTitle:CLDL(@"Приложить снимок") image:[UIImage systemImageNamed:@"photo"] identifier:nil handler:^(__unused UIAction *action) {
            UIViewController *vc = weakPreview;
            if (!vc) return;
            NSUInteger generation = ++attachmentGeneration;
            PHPickerConfiguration *configuration = [PHPickerConfiguration new];
            configuration.selectionLimit = 1;
            configuration.filter = PHPickerFilter.imagesFilter;
            PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:configuration];
            picker.delegate = self;
            void (^selected)(UIImage *) = ^(UIImage *image) {
                UIViewController *current = weakPreview;
                if (!current.view.window || current.presentedViewController || generation != attachmentGeneration) return;
                if (image) CLDEditReportScreenshot(current, image, ^(UIImage *edited) {
                    if (generation == attachmentGeneration) acceptScreenshot(edited);
                });
                else [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Не удалось подготовить снимок")];
            };
            objc_setAssociatedObject(picker, &CLDReportPhotoCompletionKey, selected, OBJC_ASSOCIATION_COPY_NONATOMIC);
            [CLDPickerHost present:picker from:vc];
        }];
        UIAction *edit = [UIAction actionWithTitle:CLDL(@"Добавить скрытие") image:[UIImage systemImageNamed:@"rectangle.dashed"]
            identifier:nil handler:^(__unused UIAction *action) {
            NSUInteger generation = ++attachmentGeneration;
            CLDEditReportScreenshot(weakPreview, attachment, ^(UIImage *edited) {
                if (generation == attachmentGeneration) acceptScreenshot(edited);
            });
        }];
        UIAction *remove = [UIAction actionWithTitle:CLDL(@"Убрать снимок") image:[UIImage systemImageNamed:@"trash"]
            identifier:nil handler:^(__unused UIAction *action) {
            attachmentGeneration++;
            attachment = nil;
            weakPreview.title = CLDL(@"Предпросмотр отчёта");
        }];
        UIAction *share = [UIAction actionWithTitle:CLDL(@"Поделиться") image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil handler:^(__unused UIAction *action) {
            UIViewController *vc = weakPreview;
            if (!vc) return;
            NSFileManager *fm = NSFileManager.defaultManager;
            NSURL *directory = [fm.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
            NSURL *file = [directory URLByAppendingPathComponent:@"kyotok-diagnostics.txt"];
            NSError *error = nil;
            if (![fm createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:&error] ||
                ![(text.text ?: @"") writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
                [fm removeItemAtURL:directory error:nil];
                [CLDSheet showActionsFrom:vc title:CLDL(@"Ошибка сохранения") subtitle:error.localizedDescription
                                  actions:@[CLDL(@"Скопировать текст"), CLDL(@"Закрыть")] symbols:nil destructive:-1 onPick:^(NSInteger i) {
                    if (i == 0) UIPasteboard.generalPasteboard.string = text.text;
                }];
                return;
            }
            UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
            sheet.completionWithItemsHandler = ^(__unused UIActivityType type, __unused BOOL completed, __unused NSArray *items, __unused NSError *failure) {
                [fm removeItemAtURL:directory error:nil];
            };
            [CLDPickerHost present:sheet from:vc];
        }];
        UIAction *submit = [UIAction actionWithTitle:CLDL(@"Отправить краткий отчёт в KyoTok") image:[UIImage systemImageNamed:@"paperplane"] identifier:nil handler:^(__unused UIAction *action) {
            UIViewController *vc = weakPreview;
            if (vc) CLDPresentReleaseReport(vc, attachment);
        }];
        UIDeferredMenuElement *actions = [UIDeferredMenuElement elementWithUncachedProvider:^(void (^done)(NSArray<UIMenuElement *> *)) {
            done(attachment ? @[photo, edit, remove, submit] : @[photo, submit]);
        }];
        UIBarButtonItem *more = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"]
                                                                menu:[UIMenu menuWithTitle:@"" children:@[actions]]];
        more.accessibilityLabel = CLDL(@"Дополнительно");
        preview.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:close];
        preview.navigationItem.rightBarButtonItems = @[[[UIBarButtonItem alloc] initWithPrimaryAction:share], more];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:preview];
        nav.overrideUserInterfaceStyle = theme.nothingLight ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark;
        UINavigationBarAppearance *appearance = [UINavigationBarAppearance new];
        [appearance configureWithOpaqueBackground];
        appearance.backgroundColor = theme.bg;
        appearance.shadowColor = UIColor.clearColor;
        appearance.titleTextAttributes = @{NSForegroundColorAttributeName: theme.textPrimary,
                                           NSFontAttributeName: [theme displayFontOfSize:17 weight:UIFontWeightHeavy]};
        nav.navigationBar.tintColor = theme.textPrimary;
        nav.navigationBar.standardAppearance = appearance;
        nav.navigationBar.scrollEdgeAppearance = appearance;
        nav.navigationBar.compactAppearance = appearance;
        nav.navigationBar.compactScrollEdgeAppearance = appearance;
        [self presentViewController:nav animated:YES completion:nil];
    } tries:0];
}

- (void)saveDiagnostic:(NSString *)text name:(NSString *)name {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSError *err = nil;
    NSURL *tmpDir = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"kyotok-export"] isDirectory:YES];
    [fm createDirectoryAtURL:tmpDir withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *file = [tmpDir URLByAppendingPathComponent:name];
    [fm removeItemAtURL:file error:nil];
    BOOL saved = [text writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&err];
    if (!saved) {
        [CLDSheet showActionsFrom:self title:CLDL(@"Ошибка сохранения") subtitle:err.localizedDescription
                          actions:@[CLDL(@"Скопировать текст"), CLDL(@"Закрыть")] symbols:nil destructive:-1 onPick:^(NSInteger i) {
            if (i == 0) UIPasteboard.generalPasteboard.string = text;
        }];
        return;
    }
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
    picker.shouldShowFileExtensions = YES;
    CLDLog(@"export: opening Files to save %@", name);
    [CLDPickerHost present:picker from:self];
}
#pragma mark - Обложки и конаты

- (NSString *)languageName {
    NSDictionary *n = @{@"en": @"English", @"ru": @"Русский", @"ja": @"日本語"};
    NSString *name = n[CLDLang()] ?: @"English";
    if ([CLDPreferredLanguageMode() isEqualToString:@"auto"]) return [NSString stringWithFormat:@"%@ · %@", CLDL(@"как в TikTok"), name];
    return name;
}


- (NSArray<NSString *> *)plusModeNames {
    return @[CLDL(@"В таббаре"), CLDL(@"Скрыть"), CLDL(@"Сверху слева"), CLDL(@"Сверху справа")];
}
- (NSString *)plusModeName { return [self nameIn:[self plusModeNames] at:[CLDSettings.shared integerForKey:@"tabbar.plus"]]; }

- (UIImage *)plusPreviewImage:(NSInteger)mode {
    CLDTheme *t = CLDTheme.shared;
    CGSize sz = CGSizeMake(40, 56);
    return [[[UIGraphicsImageRenderer alloc] initWithSize:sz] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        UIColor *acc = t.accentBright, *muted = [t.textMuted colorWithAlphaComponent:0.6];
        CGRect phone = CGRectMake(2, 1, sz.width - 4, sz.height - 2);
        [[UIColor colorWithWhite:0 alpha:0.35] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:phone cornerRadius:7] fill];
        [[t.textMuted colorWithAlphaComponent:0.45] setStroke];
        UIBezierPath *edge = [UIBezierPath bezierPathWithRoundedRect:phone cornerRadius:7];
        edge.lineWidth = 1; [edge stroke];
        [muted setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6, 6, 3.5, 3.5)] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(12, 6.5, 6, 2.5) cornerRadius:1.2] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(20, 6.5, 8, 2.5) cornerRadius:1.2] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(sz.width - 9.5, 6, 3.5, 3.5)] fill];
        CGRect cap = CGRectMake(5, sz.height - 11, sz.width - 10, 7);
        [t.surface2 setFill];
        [[UIBezierPath bezierPathWithRoundedRect:cap cornerRadius:3.5] fill];
        NSInteger n = mode == 0 ? 5 : 4;
        CGFloat step = cap.size.width / n;
        for (NSInteger i = 0; i < n; i++) {
            CGFloat x = cap.origin.x + step * (i + 0.5);
            if (mode == 0 && i == 2) {
                [acc setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x - 3, cap.origin.y + 0.5, 6, 6) cornerRadius:2] fill];
                continue;
            }
            [muted setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 1.4, cap.origin.y + 2.1, 2.8, 2.8)] fill];
        }
        if (mode >= 2) {
            CGFloat x = mode == 2 ? 5 : sz.width - 13;
            [acc setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, 12.5, 8, 8)] fill];
            [t.bg setFill];
            [[UIBezierPath bezierPathWithRect:CGRectMake(x + 3.4, 14, 1.2, 5)] fill];
            [[UIBezierPath bezierPathWithRect:CGRectMake(x + 1.5, 15.9, 5, 1.2)] fill];
        }
    }];
}

extern NSInteger CLDBadgeFrameKind(NSString *bid);
- (NSArray<NSNumber *> *)frameKinds {
    NSMutableArray *k = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self frameNames].count; i++) [k addObject:@(i)];
    NSString *me = [CLDRegistry.shared currentUID];
    for (NSString *bid in me ? [CLDRegistry.shared badgesForUID:me] : @[]) {
        NSInteger kind = CLDBadgeFrameKind(bid);
        if (kind) [k addObject:@(kind)];
    }
    return k;
}
- (NSString *)frameNameFor:(NSInteger)kind {
    if (kind > 100) {
        NSArray *ids = CLDRegistry.shared.catalogIDs;
        NSString *bid = kind - 101 < (NSInteger)ids.count ? ids[(NSUInteger)(kind - 101)] : nil;
        CLDBadgeDef *d = [CLDRegistry.shared badgeForID:bid];
        return [NSString stringWithFormat:CLDL(@"За бейдж «%@»"), d.title ?: bid ?: @"?"];
    }
    return [self nameIn:[self frameNames] at:kind];
}
- (NSString *)autoPhotoSummary {
    if (![CLDSettings.shared boolForKey:@"autoScroll.photos"]) return CLDL(@"не листать");
    double v = [[CLDSettings.shared objectForKey:@"autoScroll.photoSeconds"] doubleValue] ?: 3;
    return [NSString stringWithFormat:CLDLocalized(@"%.1f s", @"%.1f с", @"%.1f秒"), v];
}
- (NSString *)autoScrollSummary {
    double v = [[CLDSettings.shared objectForKey:@"autoScroll.seconds"] doubleValue] ?: 15;
    return [NSString stringWithFormat:CLDL(@"%.0f с"), v];
}
- (void)editAutoScrollDelayForPhotos:(BOOL)photos {
    NSString *key = photos ? @"autoScroll.photoSeconds" : @"autoScroll.seconds";
    NSString *title = photos ? CLDLocalized(@"Time per photo", @"Время на фото", @"写真の表示時間")
                             : CLDLocalized(@"Time per video", @"Время на видео", @"動画の表示時間");
    float current = [[CLDSettings.shared objectForKey:key] floatValue] ?: (photos ? 3 : 15);
    __weak typeof(self) weakSelf = self;
    [CLDSheet showSliderFrom:self title:title min:photos ? 1.5 : 3 max:photos ? 30 : 120
                       step:photos ? 0.5 : 1 value:current format:^NSString *(float value) {
        return [NSString stringWithFormat:CLDLocalized(@"%g s", @"%g с", @"%g秒"), value];
    } onChange:^(float value) {
        [CLDSettings.shared setObject:@(value) forKey:key];
        [weakSelf rebuild];
    }];
}
- (NSArray<NSString *> *)frameNames {
    return @[CLDL(@"Без рамки"), CLDL(@"Без рамки"), CLDL(@"Мэй Мэй"), CLDL(@"Юи Хирасава"), CLDL(@"Бойкиссер")];
}

- (NSString *)styleName { return CLDTheme.shared.designName; }
- (NSString *)myColorName {
    CLDUserStyle *style = [CLDRegistry.shared styleForUID:CLDRegistry.shared.currentUID];
    return style.hasNickColor ? [NSString stringWithFormat:@"#%06X", style.nickHex] : CLDL(@"Обычный");
}

- (void)saveNoxPresentation:(NSDictionary *)fields uid:(NSString *)uid {
    if (!uid.length || ![uid isEqualToString:CLDRegistry.shared.currentUID] || _noxAppearancePending) return;
    __weak typeof(self) ws = self;
    [self whenNoSheet:^{
        CLDVerifyPresent(ws, ^(BOOL ok) {
            __strong typeof(ws) owner = ws;
            if (!owner || !ok || owner->_noxAppearancePending || ![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
            owner->_noxAppearancePending = YES;
            CLDSocialPublishMe(fields, ^(BOOL saved, NSString *message) {
                __strong typeof(ws) view = ws;
                if (!view) return;
                view->_noxAppearancePending = NO;
                if (![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
                if (saved) [CLDRegistry.shared refreshShared];
                [view socialDone:saved msg:message];
            });
        });
    } tries:0];
}

- (NSArray<CLDRowView *> *)noxCosmeticRows:(NSString *)uid {
    if (!uid.length) return @[];
    NSDictionary *items = [CLDRegistry.shared noxCosmeticsForUID:uid];
    NSDictionary *prefs = CLDSocialMe(uid);
    NSMutableArray *rows = [NSMutableArray array];
    __weak typeof(self) ws = self;
    for (NSString *key in @[@"nameEffects", @"namePalettes"]) {
        NSArray *given = items[key];
        if (![given isKindOfClass:NSArray.class] || !given.count) continue;
        BOOL effect = [key isEqual:@"nameEffects"];
        NSString *field = effect ? @"nameEffectPick" : @"namePalettePick";
        NSString *title = effect ? CLDLocalized(@"Name effect", @"Эффект ника", @"名前のエフェクト")
                                 : CLDLocalized(@"Nox palette", @"Палитра Nox", @"Nox パレット");
        NSDictionary *names = @{
            @"silver": CLDLocalized(@"Silver", @"Серебро", @"シルバー"),
            @"aurora": CLDLocalized(@"Aurora", @"Северное сияние", @"オーロラ"),
            @"prism": CLDLocalized(@"Prism", @"Призма", @"プリズム"),
            @"ember": CLDLocalized(@"Embers", @"Угли", @"残り火"),
            @"wave": CLDLocalized(@"Wave", @"Волна", @"波"),
            @"stars": CLDLocalized(@"Stars", @"Звёзды", @"星空"),
            @"solid": CLDLocalized(@"Solid", @"Однотонный", @"単色"),
            @"gradient": CLDLocalized(@"Gradient", @"Градиент", @"グラデーション"),
            @"sakura": CLDLocalized(@"Sakura", @"Сакура", @"桜"),
            @"moon": CLDLocalized(@"Moon", @"Луна", @"月"),
            @"gold": CLDLocalized(@"Gold", @"Золото", @"ゴールド"),
        };
        NSDictionary *swatches = @{@"solid":@[@0x47A76A,@0x47A76A], @"gradient":@[@0x47A76A,@0xA9DEB7],
            @"sakura":@[@0xD66A91,@0xF7DCE4], @"moon":@[@0x8AA9CC,@0xDBECFF], @"gold":@[@0xCF9B58,@0xFFE2A9]};
        NSMutableArray *ids = [NSMutableArray array];
        NSMutableArray *labels = [NSMutableArray arrayWithObject:effect ? CLDL(@"Выключено") : CLDLocalized(@"Default", @"По умолчанию", @"デフォルト")];
        NSMutableArray *images = [NSMutableArray arrayWithObject:CLDGradSwatch(0x28282B,0x84848A)];
        NSUInteger selected = 0;
        NSString *choice = prefs[field];
        if (![choice isKindOfClass:NSString.class] || !choice.length) choice = items[effect ? @"nameEffect" : @"namePalette"];
        if (effect && [prefs[@"nameEffectHidden"] isEqual:@YES]) choice = nil;
        for (NSString *identifier in effect ? CLDNoxEffectIDs() : @[@"solid",@"gradient",@"sakura",@"moon",@"gold"]) {
            if (![given containsObject:identifier]) continue;
            NSArray *colors = effect ? CLDNoxStops(identifier) : swatches[identifier];
            [ids addObject:identifier]; [labels addObject:names[identifier]];
            [images addObject:CLDGradSwatch([colors.firstObject unsignedIntValue], [colors.lastObject unsignedIntValue])];
            if ([identifier isEqual:choice]) selected = ids.count;
        }
        if (!ids.count) continue;
        [rows addObject:[self linkRow:effect ? @"sparkles" : @"paintpalette" title:title subtitle:labels[selected] tap:^{
            [CLDSheet showOptionsFrom:ws title:title options:labels images:images selected:(NSInteger)selected onPick:^(NSInteger i) {
                if (i < 0 || (NSUInteger)i > ids.count) return;
                NSMutableDictionary *change = [NSMutableDictionary dictionary];
                if (effect) change[@"nameEffectHidden"] = @(i == 0);
                if (i > 0) change[field] = ids[(NSUInteger)i-1];
                else if (!effect) change[field] = NSNull.null;
                if (!effect || i > 0) change[@"grad"] = @YES;
                if (!effect) {
                    change[@"gp"] = @"";
                    if ([items[@"nameEffects"] isKindOfClass:NSArray.class] && [items[@"nameEffects"] count]) change[@"nameEffectHidden"] = @YES;
                }
                [ws saveNoxPresentation:change uid:uid];
            }];
        }]];
    }
    for (NSString *key in @[@"displayName", @"noxVerified"]) {
        NSString *field = [key stringByAppendingString:@"Hidden"];
        BOOL hidden = [prefs[field] isEqual:@YES];
        if (!items[key] && !hidden) continue;
        BOOL alias = [key isEqual:@"displayName"];
        NSString *title = alias ? CLDLocalized(@"Nox display name", @"Визуальный ник Nox", @"Nox 表示名")
                                : CLDLocalized(@"Nox verification", @"Отметка Nox", @"Nox 認証");
        NSString *value = hidden ? CLDL(@"Выключено") : (alias ? CLDNoxDisplayName(items[key]) : CLDL(@"Включено"));
        CLDRowView *toggle = [[CLDRowView alloc] initWithSymbol:alias ? @"textformat" : @"checkmark.seal" title:title
            subtitle:value trailing:CLDTrailingToggle];
        toggle.on = !hidden;
        __weak CLDRowView *weakRow = toggle;
        toggle.onToggle = ^(BOOL enabled) {
            weakRow.on = !hidden;
            [ws saveNoxPresentation:@{field:@(!enabled)} uid:uid];
        };
        [rows addObject:toggle];
    }
    return rows;
}

- (void)socialDone:(BOOL)ok msg:(NSString *)msg {
    __weak typeof(self) ws = self;
    if (!ok && CLDSocialNeedsVerify()) {
        CLDVerifyPresent(self, ^(__unused BOOL v) { [ws rebuild]; });
        return;
    }
    [[UINotificationFeedbackGenerator new] notificationOccurred:ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
    if (!ok && CLDSocialLastWasOtherDevice()) {
        [CLDSheet showActionsFrom:self title:CLDL(@"Аккаунт на другом устройстве") subtitle:msg
                          actions:@[CLDL(@"Попросить перепривязку"), CLDL(@"Ввести код с другого устройства"), CLDL(@"Закрыть")]
                          symbols:@[@"arrow.triangle.2.circlepath", @"keyboard", @"xmark"] destructive:-1 onPick:^(NSInteger i) {
            if (i == 1) { [ws enterTransferCode]; return; }
            if (i != 0) return;
            CLDSocialRequestRebind(^(BOOL sent, NSString *m) {
                [CLDSheet showActionsFrom:ws title:sent ? CLDL(@"Запрос отправлен") : CLDL(@"Не получилось")
                                 subtitle:sent ? CLDLocalized(@"The Nox team will review your request. Try the change again after approval. For help, open @stesnyaashka.",
                                                               @"Команда Nox проверит запрос. После одобрения повтори изменение. За помощью можно обратиться в @stesnyaashka.",
                                                               @"Noxの運営が申請を確認します。承認されたら変更をやり直してください。サポートは @stesnyaashka で受け付けています。") : m
                                  actions:@[CLDL(@"Понятно")] symbols:@[sent ? @"paperplane" : @"exclamationmark.triangle"] destructive:-1 onPick:^(__unused NSInteger k) {}];
            });
        }];
    } else if (!ok) [CLDSheet showActionsFrom:self title:CLDL(@"Не получилось") subtitle:msg actions:@[CLDL(@"Ок")] symbols:@[@"exclamationmark.triangle"]
                                  destructive:-1 onPick:^(__unused NSInteger i) {}];
    [self rebuild];
}

- (void)pickMyColor {
    [CLDSheet showActionsFrom:self title:CLDL(@"Цвет ника") subtitle:CLDL(@"Цвет ника вручную выдаёт администратор за донат или заслуги.")
                      actions:@[CLDL(@"Понятно")] symbols:@[@"checkmark"] destructive:-1 onPick:^(__unused NSInteger index) {}];
}

- (void)pickMyOrder {
    NSString *uid = [CLDRegistry.shared.currentUID copy];
    NSArray<CLDBadgeDef *> *defs = [CLDRegistry.shared badgeDefsForUID:uid];
    if (defs.count < 2) return;
    NSArray *have = CLDSocialMe(uid)[@"order"];
    if ([have isKindOfClass:NSArray.class])
        defs = [defs sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(CLDBadgeDef *a, CLDBadgeDef *b) {
            NSUInteger ia = [have indexOfObject:a.bid], ib = [have indexOfObject:b.bid];
            return ia == ib ? NSOrderedSame : ia < ib ? NSOrderedAscending : NSOrderedDescending;
        }];
    __weak typeof(self) ws = self;
    CLDShowBadgeOrder(self, defs, ^(NSArray<NSString *> *order) {
        if (![uid isEqualToString:CLDRegistry.shared.currentUID]) return;
        NSMutableArray *vis = [NSMutableArray array];
        for (NSString *b in CLDLookGrantedOrder(order, [CLDRegistry.shared badgesForUID:uid]))
            if (![CLDRegistry.shared isBadgeHidden:b]) [vis addObject:b];
        [vis addObject:@"_v"];
        CLDSocialPublishMe(@{@"order": vis}, ^(BOOL ok, NSString *msg) {
            if ([uid isEqualToString:CLDRegistry.shared.currentUID]) [ws socialDone:ok msg:msg];
        });
    });
}

- (void)editOwnerGradient {
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:CLDL(@"Градиент бейджа создателя") subtitle:CLDL(@"Облачко, ник и частицы бейджа создателя в двух твоих цветах. Видят все.")
                      actions:@[CLDL(@"Выбрать два цвета"), CLDL(@"Как было"), CLDL(@"Закрыть")]
                      symbols:@[@"paintpalette", @"arrow.uturn.backward", @"xmark"] destructive:-1 onPick:^(NSInteger i) {
        if (i == 0) {
            ws.gradFirst = nil;
            [ws whenNoSheet:^{ [ws pickColorForKey:@"_ownerGrad" title:CLDL(@"Первый цвет градиента")]; } tries:0];
        } else if (i == 1) {
            CLDSocialPublishMe(@{@"ownerGrad": NSNull.null}, ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
        }
    }];
}

- (void)editMyCustom {
    NSString *me = [CLDRegistry.shared currentUID];
    NSArray<CLDBadgeDef *> *customs = me ? [CLDRegistry.shared customDefsForUID:me] : @[];
    if (!customs.count) {
        [CLDSheet showActionsFrom:self title:CLDL(@"Мой кастомный бейдж") subtitle:CLDL(@"Кастомный бейдж выдаёт создатель kyotok. Когда он у тебя появится, здесь можно будет поменять его название, описание и картинку.")
                          actions:@[CLDL(@"Понятно")] symbols:@[@"info.circle"] destructive:-1 onPick:^(__unused NSInteger i) {}];
        return;
    }
    CLDBadgeDef *d = customs.firstObject;
    __weak typeof(self) ws = self;
    [CLDSheet showActionsFrom:self title:d.title subtitle:CLDL(@"Кастомный бейдж: видят все. Нельзя назвать его как обычные бейджи.")
                      actions:@[CLDL(@"Название и описание"), CLDL(@"Картинка"), CLDL(@"Градиент из двух цветов"), CLDL(@"Закрыть")]
                      symbols:@[@"pencil", @"photo", @"paintpalette", @"xmark"]
                  destructive:-1 onPick:^(NSInteger i) {
        if (i == 2) {
            ws.gradBadge = d;
            ws.gradFirst = nil;
            [ws whenNoSheet:^{ [ws pickColorForKey:@"_badgeGrad" title:CLDL(@"Первый цвет градиента")]; } tries:0];
            return;
        }
        if (i == 0) {
            [CLDSheet showTextFieldFrom:ws title:CLDL(@"Название бейджа") placeholder:CLDL(@"до 32 символов") text:d.title onDone:^(NSString *title) {
                [CLDSheet showTextFieldFrom:ws title:CLDL(@"Описание") placeholder:CLDL(@"за что выдан") text:d.desc onDone:^(NSString *desc) {
                    CLDSocialPublishMe(@{@"custom": @{d.bid: @{@"title": title ?: @"", @"desc": desc ?: @""}}},
                                       ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
                }];
            }];
        } else if (i == 1) {
            [ws whenNoSheet:^{ [ws pickCustomBadgePicture:d]; } tries:0];
        }
    }];
}

- (void)pickCustomBadgePicture:(CLDBadgeDef *)d {
    __weak typeof(self) ws = self;
    BOOL lift = NSClassFromString(@"VNGenerateForegroundInstanceMaskRequest") != nil;
    NSMutableArray *acts = [NSMutableArray arrayWithArray:@[CLDL(@"Из галереи"), CLDL(@"PNG из «Файлов»")]];
    NSMutableArray *syms = [NSMutableArray arrayWithArray:@[@"photo", @"doc"]];
    if (lift) { [acts addObject:CLDL(@"Из галереи без фона")]; [syms addObject:@"person.crop.square.filled.and.at.rectangle"]; }
    [CLDSheet showActionsFrom:self title:CLDL(@"Картинка бейджа")
                     subtitle:CLDL(@"Прозрачный фон сохраняется (PNG). «Без фона» вырезает главный объект с фото прямо на телефоне.")
                      actions:acts symbols:syms destructive:-1 onPick:^(NSInteger k) {
        void (^publish)(UIImage *) = ^(UIImage *img) { [ws publishCustomBadge:d image:img]; };
        if (k == 0) CLDPickPhoto(ws, publish);
        else if (k == 1) [ws whenNoSheet:^{
            CLDPickLocalFile(ws, CLDL(@"Картинка бейджа"), @[@"png", @"webp", @"heic", @"jpg", @"jpeg"], ^(NSURL *u) {
                UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:u]];
                if (img) publish(img);
            }, nil);
        } tries:0];
        else if (k == 2) CLDPickPhoto(ws, ^(UIImage *img) {
            CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
            [hud setTitle:CLDL(@"Картинка бейджа") subtitle:CLDL(@"убираю фон…")];
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                UIImage *cut = CLDLiftSubject(img);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!cut) { [hud failWithTitle:CLDL(@"Не нашёл объект на фото")]; return; }
                    [hud finishWithTitle:CLDL(@"Картинка бейджа") subtitle:CLDL(@"фон убран")];
                    publish(cut);
                });
            });
        });
    }];
}

static BOOL CLDHasAlpha(UIImage *img) {
    CGImageAlphaInfo a = CGImageGetAlphaInfo(img.CGImage);
    return a != kCGImageAlphaNone && a != kCGImageAlphaNoneSkipFirst && a != kCGImageAlphaNoneSkipLast;
}

- (void)publishCustomBadge:(CLDBadgeDef *)d image:(UIImage *)img {
    if (!img) return;
    __weak typeof(self) ws = self;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = 1;
    f.opaque = NO;
    BOOL alpha = CLDHasAlpha(img);
    CGFloat S = 96;
    UIImage *sq = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(S, S) format:f] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        CGFloat w = img.size.width, h = img.size.height;
        if (alpha) {
            CGFloat k = S / MAX(w, h);
            [img drawInRect:CGRectMake((S - w * k) / 2, (S - h * k) / 2, w * k, h * k)];
        } else {
            CGFloat side = MIN(w, h), k = S / side;
            [img drawInRect:CGRectMake(-(w - side) / 2.0 * k, -(h - side) / 2.0 * k, w * k, h * k)];
        }
    }];
    NSString *png = [UIImagePNGRepresentation(sq) base64EncodedStringWithOptions:0];
    if (!png) return;
    CLDLog(@"badge picture: %@ %.0fx%.0f → 96 px PNG (%lu B)", alpha ? @"transparent" : @"opaque", img.size.width, img.size.height, (unsigned long)png.length * 3 / 4);
    CLDSocialPublishMe(@{@"custom": @{d.bid: @{@"title": d.title ?: @"", @"desc": d.desc ?: @"", @"png": png}}},
                       ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
}

- (void)ownerRecommend:(NSString *)uid name:(NSString *)name {
    __weak typeof(self) ws = self;
    if (CLDSocialRec(uid)) {
        [CLDSheet showConfirmFrom:self title:[NSString stringWithFormat:CLDL(@"Убрать рекомендацию у @%@?"), name ?: uid] message:nil
                     confirmTitle:CLDL(@"Убрать") cancelTitle:CLDL(@"Отмена") onConfirm:^{
            CLDSocialSetRec(uid, NO, nil, ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
        }];
        return;
    }
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Причина рекомендации") placeholder:CLDL(@"например: делает классные видео") text:nil onDone:^(NSString *reason) {
        CLDSocialSetRec(uid, YES, reason, ^(BOOL ok, NSString *msg) { [ws socialDone:ok msg:msg]; });
    }];
}

- (void)ownerShowRecs {
    NSArray<NSString *> *uids = CLDSocialRecUIDs();
    if (!uids.count) {
        [CLDSheet showActionsFrom:self title:CLDL(@"Рекомендованные") subtitle:CLDL(@"Пока никого.") actions:@[CLDL(@"Ок")] symbols:@[@"checkmark"]
                      destructive:-1 onPick:^(__unused NSInteger i) {}];
        return;
    }
    NSMutableArray *names = [NSMutableArray array];
    for (NSString *u in uids) {
        NSString *n = [CLDRegistry.shared nameForUID:u];
        NSDictionary *r = CLDSocialRec(u);
        [names addObject:[NSString stringWithFormat:@"%@ — %@", n ? [@"@" stringByAppendingString:n] : u, r[@"byName"] ? [@"@" stringByAppendingString:r[@"byName"]] : @"?"]];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showOptionsFrom:self title:CLDL(@"Рекомендованные · нажми, чтобы убрать") options:names swatches:nil selected:-1 onPick:^(NSInteger i) {
        NSString *u = uids[(NSUInteger)i];
        [ws ownerRecommend:u name:[CLDRegistry.shared nameForUID:u]];
    }];
}

- (double)spinSeconds {
    double v = [[CLDSettings.shared objectForKey:@"avatar.spinSpeed"] doubleValue];
    return v >= 1 && v <= 30 ? v : 8;
}

- (NSArray<NSString *> *)hashtags {
    id v = [CLDSettings.shared objectForKey:@"feed.hashtags"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}

- (NSString *)sponsorsSummary {
    NSUInteger on = 0;
    for (NSString *sid in CLDSponsorIDs()) if (![[CLDSettings.shared objectForKey:[@"sponsor.off." stringByAppendingString:sid]] boolValue]) on++;
    id extra = [CLDSettings.shared objectForKey:@"sponsor.extra"];
    NSUInteger ex = [extra isKindOfClass:NSArray.class] ? [extra count] : 0;
    return ex ? [NSString stringWithFormat:CLDL(@"%lu + %lu своих"), (unsigned long)on, (unsigned long)ex] : [NSString stringWithFormat:@"%lu", (unsigned long)on];
}
- (void)pickSponsors {
    NSArray<NSString *> *ids = CLDSponsorIDs();
    NSMutableArray *names = [NSMutableArray array], *states = [NSMutableArray array];
    for (NSString *sid in ids) {
        [names addObject:CLDSponsorName(sid)];
        [states addObject:@(![[CLDSettings.shared objectForKey:[@"sponsor.off." stringByAppendingString:sid]] boolValue])];
    }
    __weak typeof(self) ws = self;
    [CLDSheet showSwitchListFrom:self title:CLDL(@"Какие спонсоры") subtitle:CLDL(@"узнаются по звуку вставки, свои названия по субтитрам TikTok")
                           items:names states:states emptyText:@"" onToggle:^(NSInteger i, BOOL on) {
        [CLDSettings.shared setBool:!on forKey:[@"sponsor.off." stringByAppendingString:ids[(NSUInteger)i]]];
        [ws rebuild];
    }];
}
- (void)showTransferCode {
    NSString *code = CLDSocialTransferCode();
    if (!code.length) { [CLDSheet showActionsFrom:self title:CLDL(@"Код для другого устройства") subtitle:CLDL(@"Сначала войди в аккаунт TikTok.") actions:@[CLDL(@"Понятно")] symbols:@[@"person.crop.circle.badge.exclamationmark"] destructive:-1 onPick:^(__unused NSInteger i) {}]; return; }
    [CLDSheet showActionsFrom:self title:CLDL(@"Код для другого устройства")
                     subtitle:[NSString stringWithFormat:CLDL(@"Введи его в KyoTok на другом устройстве с этим же аккаунтом. Никому больше не показывай: с ним можно менять твои бейджи. Код: %@"), code]
                      actions:@[CLDL(@"Скопировать"), CLDL(@"Закрыть")] symbols:@[@"doc.on.doc", @"xmark"] destructive:-1 onPick:^(NSInteger i) {
        if (i == 0) UIPasteboard.generalPasteboard.string = code;
    }];
}
- (void)enterTransferCode {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Код с другого устройства") placeholder:CLDL(@"вставь код") text:@"" onDone:^(NSString *text) {
        BOOL ok = CLDSocialAdoptCode(text);
        [CLDSheet showActionsFrom:ws title:ok ? CLDL(@"Готово") : CLDL(@"Код не подошёл")
                         subtitle:ok ? CLDL(@"Теперь бейджи можно менять и отсюда.") : CLDL(@"Скопируй код целиком: только цифры и буквы a–f.")
                          actions:@[CLDL(@"Понятно")] symbols:@[ok ? @"checkmark.circle" : @"exclamationmark.triangle"] destructive:-1 onPick:^(__unused NSInteger i) {}];
    }];
}

- (NSArray<NSString *> *)sponsorPhrases {
    id v = [CLDSettings.shared objectForKey:@"sponsor.phrases"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}
- (NSInteger)sponsorPhraseStep {
    NSInteger st = [CLDSettings.shared integerForKey:@"sponsor.phraseSkip"];
    return st >= 5 && st <= 60 ? st : 15;
}
- (NSString *)sponsorPhrasesSummary {
    NSArray *p = [self sponsorPhrases];
    if (!p.count) return CLDL(@"не заданы: видео с вашей фразой пропускается дальше");
    return [NSString stringWithFormat:CLDL(@"%lu: %@"), (unsigned long)p.count, [p componentsJoinedByString:@", "]];
}
- (void)editSponsorPhrases {
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Фразы через запятую") placeholder:CLDL(@"например: переходи по ссылке, мой промокод")
                           text:[[self sponsorPhrases] componentsJoinedByString:@", "] onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",;\n"]]) {
            NSString *x = [w stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (x.length >= 3) [out addObject:x];
        }
        [CLDSettings.shared setObject:out.array forKey:@"sponsor.phrases"];
        [ws rebuild];
    }];
}
- (void)editSponsorWords {
    id v = [CLDSettings.shared objectForKey:@"sponsor.extra"];
    NSArray *t = [v isKindOfClass:NSArray.class] ? v : @[];
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Свои спонсоры через запятую") placeholder:CLDL(@"например: хайп дроп, мега впн")
                           text:[t componentsJoinedByString:@", "] onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",;\n"]]) {
            NSString *x = [w stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (x.length >= 3) [out addObject:x];
        }
        [CLDSettings.shared setObject:out.array forKey:@"sponsor.extra"];
        [ws rebuild];
    }];
}

- (NSInteger)commentShadePercent {
    NSInteger saved = [CLDSettings.shared integerForKey:@"comments.bgShade"];
    if (saved > 0) return MAX(20, MIN(90, saved));
    return self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight ? 60 : 50;
}

- (NSString *)commentShadeLabel {
    return [NSString stringWithFormat:@"%ld%%", (long)[self commentShadePercent]];
}

- (void)changeCommentShade {
    NSString *title = CLDLocalized(@"Background dimming", @"Затемнение фона", @"背景の暗さ");
    __weak typeof(self) weakSelf = self;
    [CLDSheet showSliderFrom:self title:title min:20 max:90 step:5 value:[self commentShadePercent]
                      format:^NSString *(float value) { return [NSString stringWithFormat:@"%.0f%%", value]; }
                    onChange:^(float value) {
        [CLDSettings.shared setInteger:lroundf(value) forKey:@"comments.bgShade"];
        [weakSelf rebuild];
    }];
}

- (void)pickCommentBackground {
    __weak typeof(self) ws = self;
    BOOL has = [[CLDSettings.shared objectForKey:@"comments.bg"] length] > 0;
    NSArray *acts = has ? @[CLDL(@"Фото из галереи"), CLDL(@"Файл: фото, GIF или видео"), CLDL(@"Убрать фон")]
                        : @[CLDL(@"Фото из галереи"), CLDL(@"Файл: фото, GIF или видео")];
    [CLDSheet showActionsFrom:self title:CLDL(@"Фон комментариев") subtitle:CLDL(@"под комментариями; видео — без звука, по кругу")
                      actions:acts symbols:has ? @[@"photo", @"folder", @"trash"] : @[@"photo", @"folder"] destructive:has ? 2 : -1 onPick:^(NSInteger i) {
        if (i == 2) { CLDCommentBGSet(nil); [ws rebuild]; return; }
        if (i == 0) {
            CLDPickPhoto(ws, ^(UIImage *img) {
                NSData *jpg = UIImageJPEGRepresentation(img, 0.9);
                NSURL *tmp = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"cld-comments-bg.jpg"]];
                if ([jpg writeToURL:tmp atomically:YES]) CLDCommentBGSet(tmp);
                [ws rebuild];
            });
            return;
        }
        [ws whenNoSheet:^{
            CLDPickLocalFile(ws, CLDL(@"Фон комментариев"), @[@"jpg", @"jpeg", @"png", @"heic", @"gif", @"webp", @"mp4", @"mov", @"m4v"], ^(NSURL *url) {
                if (url) CLDCommentBGSet(url);
                [ws rebuild];
            }, nil);
        } tries:0];
    }];
}

- (NSArray<NSString *> *)handlesFor:(NSString *)key {
    id v = [CLDSettings.shared objectForKey:key];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}
- (NSString *)handlesSummary:(NSString *)key {
    NSArray *t = [self handlesFor:key];
    if (!t.count) return CLDL(@"нет");
    return t.count <= 2 ? [@"@" stringByAppendingString:[t componentsJoinedByString:@" @"]] : [NSString stringWithFormat:CLDL(@"%lu шт."), (unsigned long)t.count];
}
- (void)editHandles:(NSString *)key title:(NSString *)title {
    NSArray *t = [self handlesFor:key];
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:title placeholder:@"@user1 @user2"
                           text:t.count ? [@"@" stringByAppendingString:[t componentsJoinedByString:@" @"]] : nil onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        NSCharacterSet *sep = [NSCharacterSet characterSetWithCharactersInString:@" ,;\n\t@"];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:sep]) if (w.length) [out addObject:w];
        [CLDSettings.shared setObject:out.array forKey:key];
        [ws rebuild];
    }];
}
void CLDLockCreateCode(void (^done)(NSString *code));
- (void)editAppLock {
    __weak typeof(self) ws = self;
    void (^setNew)(void) = ^{
        CLDLockCreateCode(^(NSString *pass) {
            if (pass.length < 4) return;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [CLDSheet showTextFieldFrom:ws title:CLDL(@"Кодовое слово для сброса") placeholder:CLDL(@"запомни его") text:nil onDone:^(NSString *word) {
                    CLDLockSet(pass, word);
                    [ws rebuild];
                }];
            });
        });
    };
    if (!CLDLockIsSet()) { setNew(); return; }
    [CLDSheet showActionsFrom:self title:CLDL(@"Пароль на TikTok") subtitle:CLDL(@"сначала введи текущий пароль")
                      actions:@[CLDL(@"Сменить пароль"), CLDL(@"Убрать пароль")] symbols:@[@"key", @"lock.open"] destructive:1 onPick:^(NSInteger i) {
        CLDLockPrompt(^{
            if (i == 0) setNew(); else { CLDLockSet(nil, nil); [ws rebuild]; }
        });
    }];
}

- (NSString *)hashtagsSummary {
    NSArray *t = [self hashtags];
    if (!t.count) return CLDL(@"нет");
    return t.count <= 2 ? [@"#" stringByAppendingString:[t componentsJoinedByString:@" #"]] : [NSString stringWithFormat:CLDL(@"%lu шт."), (unsigned long)t.count];
}

- (void)editHashtags {
    NSArray *t = [self hashtags];
    __weak typeof(self) ws = self;
    [CLDSheet showTextFieldFrom:self title:CLDL(@"Хэштеги через пробел") placeholder:CLDL(@"#спойлер #хоррор")
                           text:t.count ? [@"#" stringByAppendingString:[t componentsJoinedByString:@" #"]] : nil onDone:^(NSString *text) {
        NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
        NSCharacterSet *sep = [NSCharacterSet characterSetWithCharactersInString:@" ,;\n\t#"];
        for (NSString *w in [text.lowercaseString componentsSeparatedByCharactersInSet:sep]) if (w.length) [out addObject:w];
        [CLDSettings.shared setObject:out.array forKey:@"feed.hashtags"];
        if (out.count) [CLDSettings.shared setBool:YES forKey:@"feature.hashtagFilter"];
        [ws rebuild];
    }];
}

- (CGFloat)coverRadius {
    id r = [CLDSettings.shared objectForKey:@"covers.radius"];
    return [r respondsToSelector:@selector(doubleValue)] ? MIN(24, MAX(4, [r doubleValue])) : 12;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    _pickingSettings = NO;
    CLDLog(@"picker: cancelled");
}

- (NSURL *)fontsDir {
    return CLDFilesDir(@"fonts");
}

- (void)presentFontPicker {
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFont] asCopy:YES];
    p.delegate = self;
    p.allowsMultipleSelection = NO;
    [CLDPickerHost present:p from:self];
}
- (void)importFont {
    _pickingEmoji = NO;
    _pickingSettings = NO;
    [self presentFontPicker];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (controller && (controller.documentPickerMode == UIDocumentPickerModeExportToService ||
        controller.documentPickerMode == UIDocumentPickerModeMoveToService)) {
        CLDLog(@"picker: report exported (%lu)", (unsigned long)urls.count);
        return;
    }
    NSURL *src = urls.firstObject;
    if (_pickingSettings) { _pickingSettings = NO; if (src) [self importSettingsFrom:src]; return; }
    if (_pickingEmoji) { _pickingEmoji = NO; if (src) [self installEmojiFrom:src name:@"custom" downloaded:NO]; return; }
    if (src) [self previewEditorForFontFamily:4 bundled:nil imported:src];
}

- (void)showFontLibrary {
    NSArray<NSURL *> *files = [NSFileManager.defaultManager contentsOfDirectoryAtURL:[self fontsDir]
        includingPropertiesForKeys:@[NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey] options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    NSMutableArray<NSURL *> *fonts = [NSMutableArray array];
    for (NSURL *file in files) {
        NSURL *resolved = CLDFontURLForFile(file.lastPathComponent, NO);
        if ([resolved.path isEqualToString:file.path]) [fonts addObject:file];
    }
    [fonts sortUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) {
        return [CLDFontDisplayName(a.lastPathComponent) localizedStandardCompare:CLDFontDisplayName(b.lastPathComponent)];
    }];
    NSString *title = CLDLocalized(@"Imported fonts", @"Мои шрифты", @"取り込んだフォント");
    if (!fonts.count) {
        [CLDSheet showActionsFrom:self title:title subtitle:CLDLocalized(@"Add a .ttf or .otf file from Files.",
            @"Добавь файл .ttf или .otf из приложения «Файлы».", @"「ファイル」から .ttf または .otf を追加してください。")
            actions:@[CLDL(@"Импорт шрифта")] symbols:@[@"square.and.arrow.down"] destructive:-1
            onPick:^(__unused NSInteger i) { [self importFont]; }];
        return;
    }
    NSMutableArray *names = [NSMutableArray array];
    NSInteger selected = -1;
    for (NSURL *font in fonts) {
        if ([font.lastPathComponent isEqualToString:[self customFontName]]) selected = (NSInteger)names.count;
        [names addObject:CLDFontDisplayName(font.lastPathComponent)];
    }
    [CLDSheet showOptionsFrom:self title:title options:names swatches:nil selected:selected onPick:^(NSInteger i) {
        if (i >= 0 && i < (NSInteger)fonts.count) [self previewEditorForFontFamily:4 bundled:nil imported:fonts[(NSUInteger)i]];
    }];
}

- (NSString *)installImportedFont:(NSURL *)src {
    NSString *ext = src.pathExtension.lowercaseString;
    if (![@[@"ttf", @"otf"] containsObject:ext]) return nil;
    NSURL *dir = [self fontsDir];
    if ([src.URLByDeletingLastPathComponent.path isEqualToString:dir.path]) {
        NSURL *file = CLDFontURLForFile(src.lastPathComponent, NO);
        return [file.path isEqualToString:src.path] ? src.lastPathComponent : nil;
    }
    NSArray *descs = CFBridgingRelease(CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)src));
    if (!descs.count) return nil;
    NSError *err = nil;
    NSData *data = [NSData dataWithContentsOfURL:src options:NSDataReadingMappedIfSafe error:&err];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (!data.length || data.length > UINT32_MAX) return nil;
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:2 * sizeof digest];
    for (NSUInteger i = 0; i < sizeof digest; i++) [hex appendFormat:@"%02x", digest[i]];
    NSString *stem = src.lastPathComponent.stringByDeletingPathExtension;
    if (stem.length > 52) stem = [stem substringToIndex:[stem rangeOfComposedCharacterSequenceAtIndex:52].location];
    NSString *file = [NSString stringWithFormat:@"import-%@-%@.%@", hex, stem, ext];
    NSURL *dst = [dir URLByAppendingPathComponent:file];
    if (![fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:&err] ||
        (![[NSData dataWithContentsOfURL:dst] isEqualToData:data] && ![data writeToURL:dst options:NSDataWritingAtomic error:&err])) {
        CLDLog(@"font import: copy failed %@", err);
        return nil;
    }
    return file;
}

- (CLDRowView *)fontToggleRow {
    CLDRowView *r = [self toggleRow:@"textformat" title:CLDL(@"Шрифт везде") subtitle:CLDL(@"весь TikTok и меню мода; после перезапуска") key:kFlagGlobalFont];
    __weak typeof(self) ws = self;
    r.onToggle = ^(BOOL on) {
        [CLDSettings.shared setBool:on forKey:kFlagGlobalFont];
        [ws rebuild];
        [ws askFontRestart];
    };
    return r;
}

- (void)relaunchApp {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    UIApplication *app = UIApplication.sharedApplication;
    __block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithName:@"cld.relaunch" expirationHandler:^{ exit(0); }];
    (void)task;
    [CLDSettings.shared flush];
    CLDLog(@"relaunch: leaving to the Home screen, then exit");
    SEL suspend = NSSelectorFromString(@"suspend");
    if ([app respondsToSelector:suspend]) ((void (*)(id, SEL))objc_msgSend)(app, suspend);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ exit(0); });
}

#pragma mark - Шрифт эмодзи

- (NSArray<NSString *> *)emojiIDs { return @[@"", @"twemoji", @"noto", @"blobmoji", @"custom"]; }
- (NSArray<NSString *> *)emojiNames { return @[CLDL(@"Как в TikTok"), @"Twemoji", @"Noto", @"Blobmoji", CLDL(@"Свой файл…")]; }
- (NSString *)emojiName {
    NSString *cur = [CLDSettings.shared objectForKey:@"emoji.font"] ?: @"";
    NSUInteger i = [[self emojiIDs] indexOfObject:cur];
    NSString *n = i == NSNotFound ? [self emojiNames][0] : [self emojiNames][i];
    extern BOOL CLDEmojiChosenButNotLoaded(void);
    if (cur.length && CLDEmojiChosenButNotLoaded()) n = [n stringByAppendingString:CLDL(@" · после перезапуска")];
    return n;
}

- (NSArray<NSString *> *)emojiURLsFor:(NSString *)name {
    NSDictionary *gh = @{
        @"twemoji":  @"https://github.com/mozilla/twemoji-colr/releases/download/v0.7.0/Twemoji.Mozilla.ttf",
        @"noto":     @"https://raw.githubusercontent.com/googlefonts/noto-emoji/v2.051/fonts/NotoColorEmoji.ttf",
        @"blobmoji": @"https://github.com/C1710/blobmoji/releases/latest/download/Blobmoji.ttf",
    };
    NSString *u = gh[name];
    return u ? @[u] : @[];
}

- (void)pickEmojiFont {
    __weak typeof(self) ws = self;
    NSString *cur = [CLDSettings.shared objectForKey:@"emoji.font"] ?: @"";
    NSMutableArray<UIImage *> *previews = [NSMutableArray array];
    UIImage *dl = [UIImage systemImageNamed:@"arrow.down.circle"];
    for (NSString *id_ in [self emojiIDs]) {
        UIImage *p = nil;
        if (!id_.length) {
            p = CLDEmojiSystemPreview();
        } else {
            NSURL *u = CLDEmojiFileFor(id_);
            p = u ? CLDEmojiPreview(u) : nil;
        }
        [previews addObject:p ?: dl];
    }
    [CLDSheet showOptionsFrom:self title:CLDL(@"Шрифт эмодзи") options:[self emojiNames] images:previews
                     selected:(NSInteger)[[self emojiIDs] indexOfObject:cur] onPick:^(NSInteger i) {
        NSString *name = [ws emojiIDs][(NSUInteger)i];
        if (!name.length) {
            [CLDSettings.shared setObject:@"" forKey:@"emoji.font"];
            [ws rebuild]; [ws askFontRestart];
            return;
        }
        NSURL *have = CLDEmojiFileFor(name);
        if (have && CLDEmojiFileUsable(have)) { [ws useEmoji:name]; return; }
        if (have) [NSFileManager.defaultManager removeItemAtURL:have error:nil];
        if ([name isEqualToString:@"custom"]) {
            [ws whenNoSheet:^{
                typeof(self) s0 = ws;
                if (!s0) return;
                CLDPickLocalFile(s0, CLDL(@"Свой шрифт эмодзи"), @[@"ttf", @"otf", @"ttc"],
                                 ^(NSURL *u) { [ws installEmojiFrom:u name:@"custom" downloaded:NO]; },
                                 ^{
                    typeof(self) s1 = ws;
                    if (!s1) return;
                    s1->_pickingSettings = NO;
                    s1->_pickingEmoji = YES;
                    [s1 presentFontPicker];
                });
            } tries:0];
            return;
        }
        [ws downloadEmoji:name];
    }];
}

- (void)downloadEmoji:(NSString *)name {
    NSArray<NSString *> *urls = [self emojiURLsFor:name];
    CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
    [hud setTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"скачиваю…")];
    [self downloadEmoji:name urls:urls index:0 hud:hud];
}

- (void)downloadEmoji:(NSString *)name urls:(NSArray<NSString *> *)urls index:(NSUInteger)i hud:(CLDDownloadHUD *)hud {
    if (i >= urls.count) { [hud failWithTitle:CLDL(@"Не удалось скачать шрифт")]; return; }
    NSURL *url = [NSURL URLWithString:urls[i]];
    __weak typeof(self) ws = self;
    [[NSURLSession.sharedSession downloadTaskWithURL:url completionHandler:^(NSURL *loc, NSURLResponse *r, NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        NSURL *tmp = nil;
        if (loc && !e && code == 200) {
            tmp = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"emoji-dl.ttf"]];
            [NSFileManager.defaultManager removeItemAtURL:tmp error:nil];
            if (![NSFileManager.defaultManager moveItemAtURL:loc toURL:tmp error:nil]) tmp = nil;
        }
        CLDLog(@"emoji font: %@ → HTTP %ld%@", url.host, (long)code, tmp ? @"" : @" (next source)");
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) s = ws;
            if (!tmp) { [s downloadEmoji:name urls:urls index:i + 1 hud:hud]; return; }
            [hud finishWithTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"скачан")];
            [s installEmojiFrom:tmp name:name downloaded:YES];
        });
    }] resume];
}

- (void)installEmojiFrom:(NSURL *)src name:(NSString *)name downloaded:(BOOL)downloaded {
    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtURL:CLDEmojiDir() withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *pe = src.pathExtension.lowercaseString;
    NSString *ext = [@[@"otf", @"ttc", @"otc"] containsObject:pe] ? pe : @"ttf";
    for (NSString *e in @[@"ttf", @"otf", @"ttc", @"otc"])
        [fm removeItemAtURL:[CLDEmojiDir() URLByAppendingPathComponent:[NSString stringWithFormat:@"emoji-%@.%@", name, e]] error:nil];
    NSURL *dst = [CLDEmojiDir() URLByAppendingPathComponent:[NSString stringWithFormat:@"emoji-%@.%@", name, ext]];
    NSData *raw = [NSData dataWithContentsOfURL:src options:NSDataReadingMappedIfSafe error:nil];
    if (!raw) return;
    BOOL android = CLDFontIsCBDT(raw);
    CLDDownloadHUD *hud = nil;
    if (android) {
        hud = [CLDDownloadHUD showInKeyWindow];
        [hud setTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"переделываю для iOS…")];
    }
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *conv = android ? CLDConvertCBDTToSbix(raw) : nil;
        NSData *spaced = CLDEmojiFixSpacing(conv ?: raw);
        if (spaced) conv = spaced;
        BOOL ok = conv ? [conv writeToURL:dst atomically:YES] : [fm copyItemAtURL:src toURL:dst error:nil];
        BOOL usable = ok && CLDEmojiFileUsable(dst);
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) s = ws;
            if (android) { if (usable) [hud finishWithTitle:CLDL(@"Шрифт эмодзи") subtitle:CLDL(@"готов")]; else [hud failWithTitle:CLDL(@"Шрифт не подходит")]; }
            if (!s || !ok) return;
            if (!usable) {
                [fm removeItemAtURL:dst error:nil];
                [CLDSheet showActionsFrom:s title:CLDL(@"Шрифт не подходит")
                                 subtitle:CLDL(@"В этом файле iOS не нашла эмодзи, которые умеет рисовать. Нужен цветной шрифт формата sbix или COLR.")
                                  actions:@[CLDL(@"Понятно")] symbols:@[@"exclamationmark.triangle"] destructive:-1 onPick:^(__unused NSInteger i) {}];
                return;
            }
            [s useEmoji:name];
        });
    });
}

- (void)useEmoji:(NSString *)name {
    [CLDSettings.shared setObject:name forKey:@"emoji.font"];
    [self rebuild];
    [self askFontRestart];
}

- (void)askFontRestart {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [ws whenNoSheet:^{ [ws showFontRestartSheet]; } tries:0]; });
}
- (void)showFontRestartSheet {
    __weak typeof(self) ws = self;
    if (!self.view.window) return;
    [CLDSheet showActionsFrom:self title:CLDL(@"Нужен перезапуск")
                     subtitle:CLDL(@"Шрифт применится ко всему TikTok и меню мода после перезапуска. Закрой TikTok и открой снова.")
                      actions:@[CLDL(@"Перезагрузить"), CLDL(@"Позже")] symbols:@[@"arrow.clockwise", @"clock"]
                  destructive:-1 onPick:^(NSInteger i) {
        if (i == 0) [ws relaunchApp];
    }];
}

- (void)removeCustomFont {
    NSString *selected = [self customFontName];
    NSURL *file = CLDFontURLForFile(selected, NO);
    BOOL imported = [file.URLByDeletingLastPathComponent.path isEqualToString:[self fontsDir].path];
    void (^reset)(void) = ^{
        if (![[self customFontName] isEqualToString:selected]) return;
        if (imported && ![NSFileManager.defaultManager removeItemAtURL:file error:nil]) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Could not remove the font",
                @"Не удалось удалить шрифт", @"フォントを削除できませんでした")];
            return;
        }
        [CLDSettings.shared setObject:nil forKey:@"font.custom"];
        if ([CLDSettings.shared integerForKey:@"font.family"] == 4) [CLDSettings.shared setInteger:0 forKey:@"font.family"];
        [self rebuild];
        [self askFontRestart];
    };
    if (!imported) { reset(); return; }
    [CLDSheet showConfirmFrom:self title:CLDLocalized(@"Remove this font?", @"Удалить этот шрифт?", @"このフォントを削除しますか？")
        message:CLDFontDisplayName(selected) confirmTitle:CLDL(@"Удалить") cancelTitle:CLDL(@"Отмена") onConfirm:reset];
}

- (void)cldClose {
    if (CLDTheme.shared.design == CLDDesignGlass || !CLDMenuMotionEnabled()) {
        [self dismissViewControllerAnimated:CLDMenuMotionEnabled() completion:nil];
        return;
    }
    UIView *nv = self.navigationController.view;
    nv.layer.cornerRadius = MAX(CLDScreenCornerRadius(), 34);
    nv.layer.cornerCurve = kCACornerCurveContinuous;
    nv.layer.masksToBounds = YES;
    [UIView animateWithDuration:0.28 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        nv.alpha = 0;
        nv.transform = CGAffineTransformMakeScale(0.88, 0.88);
    } completion:^(__unused BOOL f) { [self dismissViewControllerAnimated:NO completion:nil]; }];
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
