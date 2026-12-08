#import "HXDemoVideoPresentationController.h"
#import <SafariServices/SafariServices.h>

@interface HXDemoVideoPresentationController () <SFSafariViewControllerDelegate, UIAdaptivePresentationControllerDelegate>
@end

@implementation HXDemoVideoPresentationController
/// 只监听媒体自己打开的合规链接，SDK 自有代理保持不变。
- (void)presentViewController:(UIViewController *)controller animated:(BOOL)animated completion:(void (^)(void))completion {
    BOOL observesSafari = [controller isKindOfClass:SFSafariViewController.class] && !((SFSafariViewController *)controller).delegate;
    if (observesSafari) {
        ((SFSafariViewController *)controller).delegate = self;
        if (self.onComplianceCoverChange) self.onComplianceCoverChange(YES);
    }
    __weak typeof(self) weakSelf = self;
    [super presentViewController:controller animated:animated completion:^{
        // 手势下滑和完成按钮都需要通知原广告恢复。
        if (observesSafari && !controller.presentationController.delegate) controller.presentationController.delegate = weakSelf;
        if (completion) completion();
    }];
}
/// 完成按钮退出后再挂回广告，避免退场动画中提前曝光。
- (void)safariViewControllerDidFinish:(SFSafariViewController *)controller {
    __weak typeof(self) weakSelf = self;
    [controller dismissViewControllerAnimated:YES completion:^{
        if (weakSelf.onComplianceCoverChange) weakSelf.onComplianceCoverChange(NO);
    }];
}
/// 合规页面被手势关闭时恢复，其他页面不在这里处理。
- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController {
    if ([presentationController.presentedViewController isKindOfClass:SFSafariViewController.class] && self.onComplianceCoverChange) self.onComplianceCoverChange(NO);
}
/// 全屏合规页退出后的兜底同步，不重新加载广告。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.presentedViewController && self.onComplianceCoverChange) self.onComplianceCoverChange(NO);
}
@end
