#import "HXDemoNavigationController.h"
#import "HXDemoTheme.h"
#import "HXDemoFeedArtwork.h"

@interface HXDemoNavigationController () <UINavigationControllerDelegate, UIGestureRecognizerDelegate>
/// 系统导航转场期间阻止重复返回。
@property (nonatomic) BOOL transitioning;
@end

@implementation HXDemoNavigationController
/// 导航栏统一白底黑字，系统只负责页面切换。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    UINavigationBarAppearance *appearance = [UINavigationBarAppearance new];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = UIColor.whiteColor;
    appearance.shadowColor = [UIColor colorWithWhite:0.93 alpha:1];
    appearance.titleTextAttributes = @{NSForegroundColorAttributeName:UIColor.blackColor,
        NSFontAttributeName:[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold]};
    self.navigationBar.standardAppearance = appearance;
    self.navigationBar.scrollEdgeAppearance = appearance;
    self.navigationBar.compactAppearance = appearance;
    self.navigationBar.tintColor = HXDemoTheme.accentColor;
    self.delegate = self;
    self.interactivePopGestureRecognizer.delegate = self;
}

/// 自绘按钮去掉系统胶囊外框，按钮本身保留按压动画。
+ (UIBarButtonItem *)itemWithIcon:(NSString *)icon accessibilityLabel:(NSString *)label target:(id)target action:(SEL)action {
    UIButton *button = [HXDemoTheme iconButton:@"" accessibilityLabel:label];
    [button setImage:[HXDemoFeedArtwork iconNamed:icon size:21 color:UIColor.blackColor] forState:UIControlStateNormal];
    button.backgroundColor = HXDemoTheme.surfaceColor;
    button.layer.cornerRadius = 14;
    [button.widthAnchor constraintEqualToConstant:44].active = YES;
    [button.heightAnchor constraintEqualToConstant:44].active = YES;
    if (action) [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    UIBarButtonItem *item = [[UIBarButtonItem alloc] initWithCustomView:button];
    if (@available(iOS 26.0, *)) item.hidesSharedBackground = YES;
    return item;
}

/// 只有非根页面添加返回，隐藏系统生成的返回外观。
- (void)navigationController:(UINavigationController *)navigationController willShowViewController:(UIViewController *)viewController animated:(BOOL)animated {
    self.transitioning = animated;
    viewController.navigationItem.hidesBackButton = YES;
    NSUInteger index = [self.viewControllers indexOfObjectIdenticalTo:viewController];
    BOOL hasPrevious = index != NSNotFound && index > 0;
    if (!hasPrevious) viewController.navigationItem.leftBarButtonItem = nil;
    else if (!viewController.navigationItem.leftBarButtonItem)
        viewController.navigationItem.leftBarButtonItem = [self.class itemWithIcon:@"arrow.back" accessibilityLabel:@"返回上一页" target:self action:@selector(backTapped)];
}

/// 系统转场完成后恢复手势，交互返回取消也会经过这里。
- (void)navigationController:(UINavigationController *)navigationController didShowViewController:(UIViewController *)viewController animated:(BOOL)animated {
    self.transitioning = NO;
    self.interactivePopGestureRecognizer.enabled = self.viewControllers.count > 1;
}

/// 点击返回仍走系统 pop，不叠加自定义页面动画。
- (void)backTapped {
    if (!self.transitioning && [self pageAllowsNavigationBack] && self.viewControllers.count > 1) [self popViewControllerAnimated:YES];
}

/// 自定义返回按钮也保留屏幕边缘滑动返回。
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer != self.interactivePopGestureRecognizer) return YES;
    return self.viewControllers.count > 1 && !self.transitioning && !self.presentedViewController && [self pageAllowsNavigationBack];
}
/// 普通页面保持竖屏，视频页显式提供当前方向。
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    id page = self.topViewController;
    return [page conformsToProtocol:@protocol(HXDemoNavigationOrientation)] ? [page demoSupportedOrientations] : UIInterfaceOrientationMaskPortrait;
}
/// 页面变更方向时允许系统完成真正旋转。
- (BOOL)shouldAutorotate { return YES; }
/// 呈现导航容器时遵循当前页面的方向范围。
- (UIInterfaceOrientation)preferredInterfaceOrientationForPresentation {
    return self.supportedInterfaceOrientations & UIInterfaceOrientationMaskPortrait ? UIInterfaceOrientationPortrait : UIInterfaceOrientationLandscapeRight;
}
/// 全屏页面自己决定状态栏是否显示。
- (UIViewController *)childViewControllerForStatusBarHidden { return self.topViewController; }
/// 底部指示条跟随当前视频页面。
- (UIViewController *)childViewControllerForHomeIndicatorAutoHidden { return self.topViewController; }
/// 全屏转向未结束时不允许导航栈被手势移走。
- (BOOL)pageAllowsNavigationBack {
    id page = self.topViewController;
    return ![page conformsToProtocol:@protocol(HXDemoNavigationOrientation)] || [page demoAllowsNavigationBack];
}
@end
