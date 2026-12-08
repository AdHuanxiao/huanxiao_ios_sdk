#import "HXDemoBaseViewController.h"
#if DEBUG
NS_ASSUME_NONNULL_BEGIN

/// 广告异常只覆盖公开展示和真实 H5 转化路径。
typedef NS_ENUM(NSInteger, DemoCrashAdScenario) {
    DemoCrashAdScenarioDisplay = 0, // 展示参数异常
    DemoCrashAdScenarioConversion = 1, // H5 转化异常
};

/// 手动加载真实广告，验证 SDK 的异常保护。
@interface DemoCrashAdTestViewController : HXDemoBaseViewController
/// 选择展示或转化测试，构造时不发请求。
- (instancetype)initWithScenario:(DemoCrashAdScenario)scenario;
@end
NS_ASSUME_NONNULL_END
#endif
