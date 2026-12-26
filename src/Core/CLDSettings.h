// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, CLDAccent) {
    CLDAccentGreen = 0,
    CLDAccentPurple,
    CLDAccentBlue,
    CLDAccentAmber,
    CLDAccentCloud,
    CLDAccentCustom,
    CLDAccentTheme,
    CLDAccentGraphite,
    CLDAccentSakura,
    CLDAccentBeni,
};

typedef NS_ENUM(NSInteger, CLDMode) {
    CLDModeMaterial = 0,
    CLDModeBlur,
};

extern NSString * const CLDSettingsDidChangeNotification;
BOOL CLDPerfMode(void);

@interface CLDSettings : NSObject

+ (instancetype)shared;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (void)flush;

@property (nonatomic, assign) CLDMode   mode;
@property (nonatomic, assign) CLDAccent accent;

- (BOOL)boolForKey:(NSString *)key;
- (BOOL)storedBoolForKey:(NSString *)key;
- (NSInteger)storedIntegerForKey:(NSString *)key;
- (BOOL)perfMode;
- (void)setBool:(BOOL)value forKey:(NSString *)key;
- (NSInteger)integerForKey:(NSString *)key;
- (void)setInteger:(NSInteger)value forKey:(NSString *)key;
- (id)objectForKey:(NSString *)key;
- (void)setObject:(id)value forKey:(NSString *)key;

- (void)registerDefaults:(NSDictionary<NSString *, id> *)defaults;

- (NSDictionary<NSString *, id> *)exportAll;
- (void)replaceLook:(NSDictionary *)look keys:(NSArray<NSString *> *)keys;
- (NSDictionary *)importableChanges:(NSDictionary *)values;
- (NSUInteger)restoreChanges:(NSDictionary *)values scope:(NSString *)scope;
- (BOOL)canUndoRestore:(NSString *)scope;
- (BOOL)undoRestore:(NSString *)scope;
- (NSUInteger)importAll:(NSDictionary<NSString *, id> *)values;

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
