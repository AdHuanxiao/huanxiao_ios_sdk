#import "HXDemoConfiguration.h"
#import "HXDemoTrackingAuthorization.h"
#import <HuanxiaoAds/HuanxiaoAds.h>

NSNotificationName const HXDemoConfigurationDidChangeNotification = @"HXDemoConfigurationDidChangeNotification";
/// 只清理旧版广告位覆盖，不触碰其他偏好设置。
static NSString * const HXDemoPlacementOverrides = @"HXDemo.PlacementOverrides.v1";

@interface HXDemoConfiguration ()
/// 文件中的应用标识。
@property (nonatomic, copy, readwrite) NSString *appID;
/// 文件默认广告位，运行时不修改。
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *placements;
/// 本次进程的覆盖快照，不写入本地存储。
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *overrides;
/// 是否启用 SDK 测试模式。
@property (nonatomic) BOOL testMode;
/// 防止并发发起重复初始化。
@property (nonatomic, readwrite) BOOL initializing;
/// 最近一次初始化结果。
@property (nonatomic, copy) NSString *lastStatus;
@end

@implementation HXDemoConfiguration
/// 每次冷启动从 Info 读取一次，进程内不重新加载文件。
+ (instancetype)sharedConfiguration {
    static HXDemoConfiguration *configuration;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        configuration = [[self alloc] initWithDictionary:NSBundle.mainBundle.infoDictionary ?: @{} defaults:NSUserDefaults.standardUserDefaults];
    });
    return configuration;
}
/// 四类广告、自渲染模式及保留的行为激励配置。
+ (NSArray<NSString *> *)formats {
    return @[@"splash", @"interstitial", @"native", @"reward", @"splashCustom", @"interstitialCustom", @"nativeCustom", @"nativeReward"];
}
/// 限制标识符为字母、数字、横线和下划线。
+ (BOOL)isValidIdentifier:(NSString *)value {
    if (![value isKindOfClass:NSString.class] || value.length == 0 || value.length > 512) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"];
    return [value rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound;
}
/// 过滤配置类型错误，避免将非法值交给 SDK。
- (instancetype)initWithDictionary:(NSDictionary *)dictionary defaults:(NSUserDefaults *)defaults {
    self = [super init];
    if (self) {
        NSDictionary *input = [dictionary isKindOfClass:NSDictionary.class] ? dictionary : @{};
        _appID = [input[@"AppID"] isKindOfClass:NSString.class] ? [input[@"AppID"] copy] : @"";
        NSDictionary *source = [input[@"Placements"] isKindOfClass:NSDictionary.class] ? input[@"Placements"] : @{};
        NSMutableDictionary *placements = [NSMutableDictionary dictionary];
        for (NSString *format in self.class.formats) {
            if ([source[format] isKindOfClass:NSString.class]) placements[format] = [source[format] copy];
        }
        _placements = [placements copy];
        _testMode = [input[@"TestMode"] isKindOfClass:NSNumber.class] && [input[@"TestMode"] boolValue];
        _overrides = @{};
        [defaults removeObjectForKey:HXDemoPlacementOverrides];
        _lastStatus = @"等待初始化";
    }
    return self;
}
/// 只返回经过校验的代码位。
- (NSString *)placementForFormat:(NSString *)format {
    if (![self.class.formats containsObject:format]) return @"";
    id saved = self.overrides[format];
    if ([self.class isValidIdentifier:saved]) return saved;
    id configured = self.placements[format];
    return [self.class isValidIdentifier:configured] ? configured : @"";
}
/// 替换内存快照，不修改 Info 或偏好设置。
- (BOOL)setPlacement:(NSString *)placement forFormat:(NSString *)format {
    if (![placement isKindOfClass:NSString.class] || ![self.class.formats containsObject:format]) return NO;
    NSString *trimmed = [placement stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![self.class isValidIdentifier:trimmed]) return NO;
    NSMutableDictionary *next = [self.overrides mutableCopy];
    next[format] = trimmed;
    self.overrides = [next copy];
    return YES;
}
/// 后续请求恢复 Info 默认位，其他用户数据保持不变。
- (void)resetPlacements { self.overrides = @{}; }
/// 实时读取 SDK 状态，兼容网络恢复后的自动重试。
- (BOOL)ready { return HXAdsSDK.sharedInstance.isInitialized; }
/// 对外展示真实初始化结果。
- (NSString *)initializationStatus { return self.ready ? @"SDK 已就绪" : self.lastStatus; }
/// 初始化串行进入主线程，已就绪或正在处理时直接返回。
- (void)initializeSDK {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self initializeSDK]; });
        return;
    }
    if (self.ready || self.initializing) return;
    if (![self.class isValidIdentifier:self.appID]) {
        self.lastStatus = @"请先在 Info.plist 填写 AppID";
        [self notifyChange];
        return;
    }
    self.initializing = YES;
    self.lastStatus = @"等待隐私授权";
    [self notifyChange];
    __weak typeof(self) weakSelf = self;
    // 授权结束后继续初始化，拒绝或受限不会阻断 SDK。
    [HXDemoTrackingAuthorization.sharedAuthorization prepareForInitialization:^(BOOL idfaAllowed) {
        [weakSelf initializeAfterAuthorization:idfaAllowed];
    }];
}
/// 隐私设置与授权结果一致，其他采集选项仍保持关闭。
- (void)initializeAfterAuthorization:(BOOL)idfaAllowed {
    if (!self.initializing) return;
    if (self.ready) {
        self.initializing = NO;
        self.lastStatus = @"SDK 已就绪";
        [self notifyChange];
        return;
    }
    self.lastStatus = @"SDK 初始化中…";
    [self notifyChange];
    HXAdsConfig *config = [[HXAdsConfig alloc] initWithAppID:self.appID];
    config.testMode = self.testMode;
    config.logLevel = self.testMode ? HXAdsLogLevelDebug : HXAdsLogLevelWarning;
    config.privacyConfig.idfaEnabled = idfaAllowed;
    config.privacyConfig.idfvEnabled = NO;
    config.privacyConfig.locationEnabled = NO;
    config.privacyConfig.personalizedAdEnabled = NO;
    __weak typeof(self) weakSelf = self;
    // SDK 可能从后台线程回调，状态统一回主线程更新。
    [HXAdsSDK.sharedInstance initializeWithConfig:config completion:^(BOOL success, NSError *error) {
        void (^finish)(void) = ^{
            typeof(self) self = weakSelf;
            if (!self) return;
            self.initializing = NO;
            self.lastStatus = success ? @"SDK 已就绪" : [NSString stringWithFormat:@"初始化失败：%@", error.localizedDescription ?: @"请重试"];
            [self notifyChange];
        };
        if (NSThread.isMainThread) finish();
        else dispatch_async(dispatch_get_main_queue(), finish);
    }];
}
/// 所有页面在主线程接收状态变化。
- (void)notifyChange {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self notifyChange]; });
        return;
    }
    [NSNotificationCenter.defaultCenter postNotificationName:HXDemoConfigurationDidChangeNotification object:self];
}
@end
