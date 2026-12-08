#import "SceneDelegate.h"
#import "AppDelegate.h"
#import "HXDemoHomeViewController.h"
#import "HXDemoNavigationController.h"
#import "HXDemoTrackingAuthorization.h"
@implementation SceneDelegate
/// 使用共用导航容器创建首页。
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [[HXDemoNavigationController alloc] initWithRootViewController:[HXDemoHomeViewController new]];
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    ((AppDelegate *)UIApplication.sharedApplication.delegate).window = self.window;
    [self.window makeKeyAndVisible];
}
/// 场景活跃后再检查授权时机，避免冷启动时系统忽略请求。
- (void)sceneDidBecomeActive:(UIScene *)scene {
    [HXDemoTrackingAuthorization.sharedAuthorization resumeIfPossible];
}
/// 场景关闭时释放窗口引用。
- (void)sceneDidDisconnect:(UIScene *)scene {
    AppDelegate *delegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    if (delegate.window == self.window) delegate.window = nil;
    self.window = nil;
}
@end
