// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDFiles.h"
#import "CLDPickerHost.h"
#import "CLDLogger.h"
#import "CLDSheet.h"
#import "CLDLoc.h"
#import <UIKit/UIKit.h>

@implementation CLDPickerHost
+ (void)present:(UIViewController *)picker from:(UIViewController *)host {
    dispatch_async(dispatch_get_main_queue(), ^{ [self present:picker from:host attempt:0]; });
}

+ (void)present:(UIViewController *)picker from:(UIViewController *)host attempt:(NSUInteger)attempt {
    UIViewController *top = host;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    if (!top.isViewLoaded || !top.view.window || picker.presentingViewController) return;
    BOOL closingSheet = [top isKindOfClass:CLDSheet.class] && ((CLDSheet *)top).isClosing;
    if (closingSheet || top.isBeingDismissed || top.isBeingPresented || top.transitionCoordinator || top.presentedViewController) {
        if (attempt >= 30) return;
        __weak UIViewController *wh = host;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self present:picker from:wh attempt:attempt + 1];
        });
        return;
    }
    BOOL activity = [picker isKindOfClass:UIActivityViewController.class];
    if (activity && !picker.popoverPresentationController) picker.modalPresentationStyle = UIModalPresentationPopover;
    UIPopoverPresentationController *popover = picker.popoverPresentationController;
    if (popover && (activity || (!popover.sourceView && !popover.barButtonItem))) {
        if (activity) popover.barButtonItem = nil;
        popover.sourceView = top.view;
        popover.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMidY(top.view.bounds), 1, 1);
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [top presentViewController:picker animated:YES completion:nil];
}
@end

static void CLDCollectFiles(NSURL *dir, NSArray<NSString *> *exts, NSMutableArray<NSURL *> *out, int depth) {
    NSArray *items = [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir includingPropertiesForKeys:@[NSURLIsDirectoryKey]
                                                                    options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    for (NSURL *u in items) {
        NSNumber *isDir = nil;
        [u getResourceValue:&isDir forKey:NSURLIsDirectoryKey error:nil];
        if (isDir.boolValue) { if (depth > 0) CLDCollectFiles(u, exts, out, depth - 1); continue; }
        if ([exts containsObject:u.pathExtension.lowercaseString]) [out addObject:u];
    }
}

void CLDPickLocalFile(UIViewController *host, NSString *title, NSArray<NSString *> *exts,
                      void (^done)(NSURL *url), void (^system)(void)) {
    CLDFilesDir(@"import");
    NSMutableArray<NSURL *> *files = [NSMutableArray array];
    CLDCollectFiles(CLDFilesDir(nil), exts, files, 2);
    [files sortUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) { return [a.lastPathComponent compare:b.lastPathComponent]; }];
    NSMutableArray *names = [NSMutableArray array];
    for (NSURL *u in files) [names addObject:u.lastPathComponent];
    if (system) [names addObject:CLDL(@"Системное окно «Файлы»…")];
    NSString *app = NSBundle.mainBundle.infoDictionary[@"CFBundleDisplayName"] ?: @"TikTok";
    NSString *hint = [NSString stringWithFormat:CLDL(@"Положи файл (%@) в приложении «Файлы» → На iPhone → %@ → kyotok → import, и он появится здесь."),
                      [@"." stringByAppendingString:[exts componentsJoinedByString:@", ."]], app];
    if (!names.count) {
        [CLDSheet showActionsFrom:host title:title subtitle:hint actions:@[CLDL(@"Понятно")] symbols:@[@"folder"] destructive:-1 onPick:^(__unused NSInteger i) {}];
        return;
    }
    [CLDSheet showActionsFrom:host title:title subtitle:files.count ? hint : hint actions:names symbols:nil destructive:-1 onPick:^(NSInteger i) {
        if (i < 0) return;
        if (i < (NSInteger)files.count) { if (done) done(files[(NSUInteger)i]); return; }
        if (system) system();
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
