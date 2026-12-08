#import "HXDemoVideoFullscreenController.h"
#import "HXDemoContentPlayerView.h"

@interface HXDemoVideoFullscreenController ()
/// 横竖屏共用的内容播放器。
@property (nonatomic, strong) HXDemoContentPlayerView *playerView;
/// 首次入场才指定右横屏，落地页返回不强改用户方向。
@property (nonatomic) BOOL requestedOrientation;
@end

@implementation HXDemoVideoFullscreenController
/// 原生全屏呈现负责旋转，页面只做淡入淡出。
- (instancetype)initWithPlayerView:(HXDemoContentPlayerView *)playerView {
    self = [super init];
    if (self) {
        _playerView = playerView;
        self.modalPresentationStyle = UIModalPresentationFullScreen;
        self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    }
    return self;
}
/// 将视频铺满窗口，播放器内部按安全区排列控件。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    [self.playerView removeFromSuperview];
    self.playerView.translatesAutoresizingMaskIntoConstraints = YES;
    self.playerView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.playerView.frame = self.view.bounds;
    [self.view addSubview:self.playerView];
    [self.playerView setFullscreen:YES];
}
/// 完成呈现后申请横屏，避免与导航入场争抢方向。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.requestedOrientation) {
        self.requestedOrientation = YES;
        [self.class requestOrientation:UIInterfaceOrientationMaskLandscapeRight fromController:self onError:self.onOrientationError];
    }
    if (self.onAppear) self.onAppear();
}
/// 布局变化只调整容器，不重置播放位置。
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.playerView.superview == self.view) self.playerView.frame = self.view.bounds;
    if (self.onLayout) self.onLayout();
}
/// 全屏支持两个横向方向。
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
/// 点击全屏时优先向右横屏。
- (UIInterfaceOrientation)preferredInterfaceOrientationForPresentation { return UIInterfaceOrientationLandscapeRight; }
/// 允许系统在两个横屏方向之间切换。
- (BOOL)shouldAutorotate { return YES; }
/// 视频全屏隐藏状态栏。
- (BOOL)prefersStatusBarHidden { return YES; }
/// 控制条在底部，系统指示条自动退场。
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
/// 使用当前窗口的公开方向 API，不修改设备方向或旋转整个视图。
+ (void)requestOrientation:(UIInterfaceOrientationMask)orientation fromController:(UIViewController *)controller onError:(void (^)(NSString *))onError {
    UIWindowScene *scene = controller.view.window.windowScene;
    if (!scene) return;
    if (@available(iOS 16.0, *)) {
        [controller setNeedsUpdateOfSupportedInterfaceOrientations];
        [controller.navigationController setNeedsUpdateOfSupportedInterfaceOrientations];
        UIWindowSceneGeometryPreferencesIOS *preferences = [[UIWindowSceneGeometryPreferencesIOS alloc] initWithInterfaceOrientations:orientation];
        // 系统拒绝旋转时保留可用的返回入口，并记录原因。
        [scene requestGeometryUpdateWithPreferences:preferences errorHandler:^(NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{ if (onError) onError(error.localizedDescription); });
        }];
    } else {
        [UIViewController attemptRotationToDeviceOrientation];
    }
}
@end
