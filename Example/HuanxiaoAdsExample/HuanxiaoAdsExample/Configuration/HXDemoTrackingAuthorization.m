#import "HXDemoTrackingAuthorization.h"
#import "HXDemoTrackingGate.h"
#import <UIKit/UIKit.h>
#import <AppTrackingTransparency/AppTrackingTransparency.h>
#import <AdSupport/AdSupport.h>

/// 将 ATT 系统状态映射到调度状态。
static HXDemoTrackingStatus HXDemoTrackingStatusFromSystem(ATTrackingManagerAuthorizationStatus status) API_AVAILABLE(ios(14)) {
    switch (status) {
        case ATTrackingManagerAuthorizationStatusAuthorized: return HXDemoTrackingStatusAuthorized;
        case ATTrackingManagerAuthorizationStatusDenied: return HXDemoTrackingStatusDenied;
        case ATTrackingManagerAuthorizationStatusRestricted: return HXDemoTrackingStatusRestricted;
        case ATTrackingManagerAuthorizationStatusNotDetermined: return HXDemoTrackingStatusUndetermined;
    }
    return HXDemoTrackingStatusDenied;
}

/// 检查授权用途文案，避免配置缺失时调用系统弹窗导致崩溃。
static BOOL HXDemoHasTrackingDescription(void) {
    id description = [NSBundle.mainBundle objectForInfoDictionaryKey:@"NSUserTrackingUsageDescription"];
    return [description isKindOfClass:NSString.class] &&
        [[description stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] length] > 0;
}

/// 每次读取系统真实状态，不记录“已经请求过”的本地标记。
static HXDemoTrackingStatus HXDemoCurrentTrackingStatus(void) {
    if (@available(iOS 14.0, *)) {
        if (!HXDemoHasTrackingDescription()) return HXDemoTrackingStatusDenied;
        return HXDemoTrackingStatusFromSystem(ATTrackingManager.trackingAuthorizationStatus);
    }
    return ASIdentifierManager.sharedManager.advertisingTrackingEnabled ?
        HXDemoTrackingStatusAuthorized : HXDemoTrackingStatusDenied;
}

/// 只在活跃场景的主窗口可见、页面转场结束后展示授权。
static BOOL HXDemoCanPresentTrackingRequest(void) {
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return NO;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow || window.hidden || window.alpha == 0 || window.windowLevel != UIWindowLevelNormal) continue;
            UIViewController *controller = window.rootViewController;
            while (controller) {
                if (controller.presentedViewController || controller.isBeingPresented ||
                    controller.isBeingDismissed || controller.transitionCoordinator) return NO;
                if ([controller isKindOfClass:UINavigationController.class]) {
                    controller = ((UINavigationController *)controller).visibleViewController;
                } else if ([controller isKindOfClass:UITabBarController.class]) {
                    controller = ((UITabBarController *)controller).selectedViewController;
                } else {
                    return controller.isViewLoaded && controller.view.window == window &&
                        !CGRectIsEmpty(controller.view.bounds);
                }
            }
        }
    }
    return NO;
}

@interface HXDemoTrackingAuthorization ()
/// 调度授权与重试，UIKit 只提供当前展示条件。
@property (nonatomic, strong) HXDemoTrackingGate *gate;
@end

@implementation HXDemoTrackingAuthorization

/// 首次初始化时创建共用授权协调器。
+ (instancetype)sharedAuthorization {
    static HXDemoTrackingAuthorization *authorization;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ authorization = [self new]; });
    return authorization;
}

/// 接入系统授权、主线程延迟和应用状态通知。
- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _gate = [[HXDemoTrackingGate alloc] initWithStatusProvider:^HXDemoTrackingStatus {
        return HXDemoCurrentTrackingStatus();
    } canPresent:^BOOL {
        return HXDemoCanPresentTrackingRequest();
    } request:^(void (^completion)(HXDemoTrackingStatus)) {
        if (@available(iOS 14.0, *)) {
            if (!HXDemoHasTrackingDescription()) { completion(HXDemoTrackingStatusDenied); return; }
            // 系统可能从任意队列回调，先回主线程再处理授权结果。
            [ATTrackingManager requestTrackingAuthorizationWithCompletionHandler:^(ATTrackingManagerAuthorizationStatus status) {
                dispatch_async(dispatch_get_main_queue(), ^{ completion(HXDemoTrackingStatusFromSystem(status)); });
            }];
        } else {
            completion(HXDemoCurrentTrackingStatus());
        }
    } schedule:^(NSTimeInterval delay, dispatch_block_t work) {
        // 延迟让前台激活和页面转场完成；过期任务由调度器忽略。
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), work);
    }];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(applicationWillResignActive:) name:UIApplicationWillResignActiveNotification object:nil];
    for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UISceneDidActivateNotification, UIWindowDidBecomeKeyNotification]) {
        [center addObserver:self selector:@selector(presentationEnvironmentChanged:) name:name object:nil];
    }
    return self;
}

/// 初始化入口可从后台调用，授权调度统一切到主线程。
- (void)prepareForInitialization:(void (^)(BOOL))completion {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self prepareForInitialization:completion]; });
        return;
    }
    if (!HXDemoHasTrackingDescription()) NSLog(@"[Demo] Info.plist 缺少跟踪授权用途文案，本次关闭 IDFA。");
    [self.gate updateActive:UIApplication.sharedApplication.applicationState == UIApplicationStateActive];
    [self.gate prepareWithCompletion:completion];
}

/// 场景活跃或窗口恢复后，重新检查等待中的授权。
- (void)resumeIfPossible {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self resumeIfPossible]; });
        return;
    }
    [self.gate updateActive:UIApplication.sharedApplication.applicationState == UIApplicationStateActive];
    [self.gate resume];
}

/// 即将失活就取消排队请求，不等 applicationState 更新。
- (void)applicationWillResignActive:(NSNotification *)notification {
    [self.gate updateActive:NO];
}

/// 等系统更新完场景和窗口状态后再继续。
- (void)presentationEnvironmentChanged:(NSNotification *)notification {
    dispatch_async(dispatch_get_main_queue(), ^{ [self resumeIfPossible]; });
}

/// 释放非单例测试实例时移除监听。
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
@end
