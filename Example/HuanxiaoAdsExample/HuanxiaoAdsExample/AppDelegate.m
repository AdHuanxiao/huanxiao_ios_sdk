#import "AppDelegate.h"
#import "HXDemoConfiguration.h"
@implementation AppDelegate
/// 冷启动读取 Info，授权流程完成后再初始化 SDK。
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [HXDemoConfiguration.sharedConfiguration initializeSDK];
    return YES;
}
@end
