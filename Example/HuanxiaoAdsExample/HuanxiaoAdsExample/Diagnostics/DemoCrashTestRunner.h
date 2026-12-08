#import <Foundation/Foundation.h>

#if DEBUG
@class HXAdsSDK;
NS_ASSUME_NONNULL_BEGIN

/// 保留上报测试的场景编号。
typedef NS_ENUM(NSInteger, DemoCrashTestScenario) {
    DemoCrashTestScenarioInitializationCaught = 6, // 初始化边界捕获
    DemoCrashTestScenarioHostUncaught = 7, // 媒体主线程崩溃
    DemoCrashTestScenarioHostBackgroundThread = 8, // 媒体后台线程崩溃
};

/// 执行真实错误操作，只在 Debug 构建中使用。
@interface DemoCrashTestRunner : NSObject
/// 注入待验证的 SDK 实例。
- (instancetype)initWithSDK:(HXAdsSDK *)sdk;
/// SDK 是否已初始化。
@property (nonatomic, readonly, getter=isReady) BOOL ready;
/// 验证 SDK 捕获异常并安全返回，不代表服务端收到上报。
- (BOOL)runCaughtScenario:(DemoCrashTestScenario)scenario identifier:(NSString *)identifier;
/// 用户确认后延迟触发真实崩溃。
- (BOOL)scheduleFatalScenario:(DemoCrashTestScenario)scenario identifier:(NSString *)identifier;
@end
NS_ASSUME_NONNULL_END
#endif
