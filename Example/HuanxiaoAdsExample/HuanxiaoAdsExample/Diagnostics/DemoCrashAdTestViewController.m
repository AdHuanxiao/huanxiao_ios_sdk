#import "DemoCrashAdTestViewController.h"
#if DEBUG
#import "HXDemoTheme.h"
#import "HXDemoConfiguration.h"
#import "HXDemoLifecycleView.h"
#import <HuanxiaoAds/HuanxiaoAds.h>
#import <StoreKit/StoreKit.h>
#import <objc/runtime.h>
#import <math.h>

/// 由 SDK 读取展示参数时触发一次越界。
@interface DemoCrashPresentationViewController : UIViewController
/// SDK 是否触碰了错误参数。
@property (nonatomic, readonly) BOOL didAttempt;
@end

@implementation DemoCrashPresentationViewController
/// 只在首次读取时抛错，避免影响测试清理。
- (UIView *)view {
    if (!_didAttempt) {
        _didAttempt = YES;
        NSArray *items = @[@"Demo"];
        (void)[items objectAtIndex:items.count];
    }
    return [super view];
}
@end

@interface DemoCrashAdTestViewController () <HXRewardVideoAdDelegate>
/// 当前测试路径。
@property (nonatomic) DemoCrashAdScenario scenario;
/// 可手动覆盖的激励广告位。
@property (nonatomic, strong) UITextField *adSpotIDField;
/// 当前结果摘要。
@property (nonatomic, strong) UILabel *statusLabel;
/// 当前轮次的生命周期记录。
@property (nonatomic, strong) HXDemoLifecycleView *lifecycle;
/// 发起广告请求。
@property (nonatomic, strong) UIButton *loadButton;
/// 手动展示并开启异常测试。
@property (nonatomic, strong) UIButton *showButton;
/// 撤销测试并关闭广告。
@property (nonatomic, strong) UIButton *stopButton;
/// 当前广告，旧实例回调直接忽略。
@property (nonatomic, strong) HXRewardVideoAd *rewardAd;
/// 展示异常所用的参数对象。
@property (nonatomic, strong) DemoCrashPresentationViewController *presentationFixture;
/// 是否正在请求素材。
@property (nonatomic) BOOL loading;
/// 是否已调用展示。
@property (nonatomic) BOOL showing;
/// 是否允许本轮注入一次错误。
@property (nonatomic) BOOL armed;
/// 是否发生了目标错误。
@property (nonatomic) BOOL didTrigger;
/// 越界操作是否意外返回。
@property (nonatomic) BOOL faultReturned;
/// 当前是否真正退出测试页面。
@property (nonatomic) BOOL leavingPage;
/// 避免进度回调频繁刷新布局。
@property (nonatomic) NSInteger lastProgressBucket;
@end

@implementation DemoCrashAdTestViewController
/// 创建场景，进入页面后仍需手动加载。
- (instancetype)initWithScenario:(DemoCrashAdScenario)scenario {
    if ((self = [super init])) _scenario = scenario;
    return self;
}
/// 设置操作区、默认代码位和前后台保护。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.scenario == DemoCrashAdScenarioDisplay ? @"广告展示异常" : @"广告转化异常";
    [self buildControls];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationDidEnterBackground:)
        name:UIApplicationDidEnterBackgroundNotification object:nil];
    [self setStatus:@"待加载 · 可使用配置代码位，也可在此修改。"];
}
/// 使用共用组件组织输入、操作和时间线。
- (void)buildControls {
    NSString *detail = self.scenario == DemoCrashAdScenarioDisplay
        ? @"加载真实广告后，验证 SDK 读取展示控制器时是否捕获越界并回调失败。"
        : @"加载并展示广告后，请手动点击内开 H5 素材。外部浏览器、DeepLink 和 App Store 不触发此测试。";
    [self addHeading:@"验证真实广告路径" detail:detail];
    self.adSpotIDField = [HXDemoTheme placementField:@"激励视频代码位"];
    self.adSpotIDField.text = [HXDemoConfiguration.sharedConfiguration placementForFormat:@"reward"];
    self.adSpotIDField.accessibilityIdentifier = @"crash.ad.slot";
    self.loadButton = [self control:@"加载广告" identifier:@"crash.ad.load" action:@selector(loadAd)];
    self.showButton = [self control:@"展示并开始测试" identifier:@"crash.ad.show" action:@selector(showAd)];
    self.stopButton = [self control:@"停止测试并关闭广告" identifier:@"crash.ad.stop" action:@selector(stopTest)];
    for (UIView *view in @[self.adSpotIDField, self.loadButton, self.showButton, self.stopButton]) [self.contentStack addArrangedSubview:view];
    [self addHeading:@"本轮结果" detail:@"切到后台会停止测试；回来后需手动重新加载。"];
    self.statusLabel = [HXDemoTheme label:@"" size:15 weight:UIFontWeightMedium];
    self.statusLabel.accessibilityIdentifier = @"crash.ad.status";
    [self.contentStack addArrangedSubview:self.statusLabel];
    [self addHeading:@"生命周期" detail:@"只记录本轮真实回调，错误结果请结合服务端日志核对。"];
    self.lifecycle = [HXDemoLifecycleView new];
    self.lifecycle.accessibilityIdentifier = @"crash.ad.timeline";
    [self.contentStack addArrangedSubview:self.lifecycle];
}
/// 为共用按钮补充稳定的测试标识。
- (UIButton *)control:(NSString *)title identifier:(NSString *)identifier action:(SEL)action {
    UIButton *button = [HXDemoTheme button:title target:self action:action];
    button.accessibilityIdentifier = identifier;
    return button;
}
/// 更新结果与可执行状态。
- (void)setStatus:(NSString *)status {
    self.loadButton.enabled = !self.loading && !self.showing;
    self.showButton.enabled = self.rewardAd && !self.loading && !self.showing && self.rewardAd.isAdValid;
    self.stopButton.enabled = self.rewardAd != nil;
    self.adSpotIDField.enabled = !self.loading && !self.showing;
    if (![self.statusLabel.text isEqualToString:status]) [self updateContent:^{ self.statusLabel.text = status; }];
}
/// 与广告页面共用时间线和滚动动效。
- (void)record:(NSString *)event {
    [self.lifecycle appendEvent:event detail:@""];
}
/// 输入与初始化都通过后才创建广告。
- (void)loadAd {
    if (self.loading || self.showing) return;
    NSString *slot = [self.adSpotIDField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![HXDemoConfiguration isValidIdentifier:slot]) {
        [self setStatus:@"代码位限 512 个字符，仅支持字母、数字、横线和下划线。"]; return;
    }
    if (!HXAdsSDK.sharedInstance.isInitialized) { [self setStatus:@"请先完成 SDK 初始化。"]; return; }
    [HXDemoConfiguration.sharedConfiguration setPlacement:slot forFormat:@"reward"];
    [self.view endEditing:YES];
    [self detachCurrentAd];
    self.didTrigger = NO;
    self.faultReturned = NO;
    self.lastProgressBucket = -1;
    [self.lifecycle clear];
    @try {
        HXRewardVideoAd *ad = [[HXRewardVideoAd alloc] initWithAdSpotID:slot];
        if (!ad) { [self setStatus:@"广告实例创建失败，未发送请求。"]; return; }
        self.rewardAd = ad;
        ad.delegate = self;
        ad.videoMuted = YES;
        ad.landingPageRootViewController = self;
        self.loading = YES;
        [self setStatus:@"加载中 · 成功后请手动展示。"];
        [self record:[@"请求广告 · " stringByAppendingString:slot]];
        [ad loadAd];
    } @catch (NSException *exception) {
        [self detachCurrentAd];
        [self record:[@"公开加载调用抛出异常 · " stringByAppendingString:exception.name]];
        [self setStatus:@"SDK 未安全返回，不能记为测试成功。"];
    }
}
/// 一次有效加载只进入一次测试展示。
- (void)showAd {
    if (self.loading || self.showing || !self.rewardAd.isAdValid) {
        [self setStatus:@"请先加载有效广告；当前未触发测试错误。"]; return;
    }
    [self.view endEditing:YES];
    self.armed = YES;
    self.showing = YES;
    [self setStatus:self.scenario == DemoCrashAdScenarioConversion ? @"展示中 · 请手动点击内开 H5 广告。" : @"正在验证展示保护，等待失败回调。"];
    [self record:@"调用 showFromViewController:"];
    UIViewController *presenter = self;
    if (self.scenario == DemoCrashAdScenarioDisplay) {
        self.presentationFixture = [DemoCrashPresentationViewController new];
        presenter = self.presentationFixture;
    }
    @try { [self.rewardAd showFromViewController:presenter]; }
    @catch (NSException *exception) {
        [self detachCurrentAd];
        [self record:[@"公开展示调用抛出异常 · " stringByAppendingString:exception.name]];
        [self setStatus:@"SDK 未安全返回，不能记为捕获成功。"];
    }
}
/// 先撤销回调与错误开关，再清理异步关闭中的广告。
- (void)detachCurrentAd {
    HXRewardVideoAd *ad = self.rewardAd;
    self.rewardAd = nil;
    self.armed = NO;
    self.loading = NO;
    self.showing = NO;
    self.presentationFixture = nil;
    ad.delegate = nil;
    @try { [ad close]; }
    @catch (NSException *exception) { NSLog(@"[DemoCrashTest] 广告关闭失败：%@", exception.name); }
}
/// 主动终止后保留本轮记录。
- (void)stopTest {
    [self detachCurrentAd];
    [self record:@"停止测试 · 已请求关闭并撤销回调"];
    [self setStatus:@"测试已停止，可重新加载。"];
}
/// 离开前台立即撤销注入，不在返回时自动重启。
- (void)applicationDidEnterBackground:(NSNotification *)notification {
    [self stopTest];
    [self setStatus:@"已进入后台，测试停止；返回后请重新加载。"];
}
/// 普通落地页返回不视为退出测试。
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; self.leavingPage = NO; }
/// 记录导航退出，避免误把广告弹层当成离开。
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.leavingPage = self.isMovingFromParentViewController || self.isBeingDismissed || self.navigationController.isBeingDismissed;
}
/// 导航退出后释放广告。
- (void)viewDidDisappear:(BOOL)animated { [super viewDidDisappear:animated]; if (self.leavingPage) [self detachCurrentAd]; }
/// 释放通知与广告资源。
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; [self detachCurrentAd]; }

/// 加载回调仅允许手动展示。
- (void)rewardVideoAdDidLoad:(HXRewardVideoAd *)ad {
    if (ad != self.rewardAd) return;
    self.loading = NO;
    [self record:@"didLoad · 素材加载成功"];
    [self setStatus:@"已加载 · 请点击展示并开始测试。"];
}
/// 加载失败后撤销本轮广告。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad didFailWithError:(NSError *)error {
    if (ad != self.rewardAd) return;
    [self record:[@"didFail · " stringByAppendingString:error.localizedDescription ?: @"未知错误"]];
    [self detachCurrentAd];
    [self setStatus:@"加载失败，测试尚未触发。"];
}
/// 必须确认错误参数已被读取，才记为展示保护通过。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad didFailToShowWithError:(NSError *)error {
    if (ad != self.rewardAd) return;
    BOOL triggered = self.scenario == DemoCrashAdScenarioDisplay && self.presentationFixture.didAttempt;
    self.didTrigger = triggered;
    [self record:[@"didFailToShow · " stringByAppendingString:error.localizedDescription ?: @"未知错误"]];
    [self detachCurrentAd];
    [self setStatus:triggered ? @"真实越界已触发，SDK 已安全回调失败，Demo 继续运行。" : @"展示失败，但未确认目标测试错误。"];
}
/// 等待当前调用返回，观察主线程是否仍可继续。
- (void)observeConversionReturnForAd:(HXRewardVideoAd *)ad {
    __weak typeof(self) weakSelf = self;
    // 保留实例校验，停止后的异步观察不能覆盖新一轮结果。
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self || self.rewardAd != ad || !self.didTrigger) return;
        [self setStatus:self.faultReturned ? @"错误操作意外返回，无法确认触发。" : @"H5 转化错误已触发，主线程继续运行；请核对 hx_caught 上报。"];
    });
}
/// 合规页复用 H5 类，必须同时匹配真实点击调用栈。
- (BOOL)isSDKConversionRoute {
    NSString *route = @"+[HXAdClickHandler openURL:sourceMaterial:useExternalBrowser:fromViewController:allowDedicatedWindow:completion:]_block_invoke";
    for (NSString *frame in NSThread.callStackSymbols) if ([frame containsString:route]) return YES;
    return NO;
}
/// 仅在 SDK 的真实内开 H5 转化路径中注入一次错误。
- (void)presentViewController:(UIViewController *)controller animated:(BOOL)animated completion:(void (^)(void))completion {
    Class H5Class = NSClassFromString(@"HXWebViewController");
    BOOL target = H5Class && object_getClass(controller) == H5Class;
    BOOL store = [controller isKindOfClass:SKStoreProductViewController.class];
    if (self.scenario == DemoCrashAdScenarioConversion && self.armed && !self.didTrigger &&
        self.showing && self.rewardAd && target && !store && [self isSDKConversionRoute]) {
        self.armed = NO;
        self.didTrigger = YES;
        self.faultReturned = NO;
        [self record:@"进入 SDK 内开 H5 · 执行一次真实越界"];
        [self observeConversionReturnForAd:self.rewardAd];
        NSArray *items = @[@"Demo"];
        (void)[items objectAtIndex:items.count];
        self.faultReturned = YES;
    } else if (self.scenario == DemoCrashAdScenarioConversion && self.armed && store) {
        [self setStatus:@"当前是 App Store，尚未触发内开 H5 测试。"];
    }
    [super presentViewController:controller animated:animated completion:completion];
}
/// 统一丢弃上一轮的普通生命周期回调。
- (void)recordForAd:(HXRewardVideoAd *)ad event:(NSString *)event { if (ad == self.rewardAd) [self record:event]; }
/// 展示即将开始。
- (void)rewardVideoAdWillExpose:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"willExpose · 即将曝光"]; }
/// 收到 SDK 真实曝光通知。
- (void)rewardVideoAdDidExpose:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didExpose · 已曝光"]; }
/// 视频开始播放。
- (void)rewardVideoAdDidStartPlay:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didStartPlay · 开始播放"]; }
/// 进度按四分之一分段记录，减少布局刷新。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad playProgress:(CGFloat)progress currentTime:(NSTimeInterval)currentTime totalTime:(NSTimeInterval)totalTime {
    if (ad != self.rewardAd || !isfinite(progress) || !isfinite(currentTime) || !isfinite(totalTime)) return;
    NSInteger bucket = MAX(0, MIN(4, (NSInteger)(progress * 4)));
    if (bucket == self.lastProgressBucket) return;
    self.lastProgressBucket = bucket;
    [self record:[NSString stringWithFormat:@"playProgress · %.0f / %.0f 秒", currentTime, totalTime]];
}
/// 视频播放完成。
- (void)rewardVideoAdDidPlayFinish:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didPlayFinish · 播放完成"]; }
/// 记录播放错误，不伪造测试成功。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad didPlayFailWithError:(NSError *)error { [self recordForAd:ad event:[@"didPlayFail · " stringByAppendingString:error.localizedDescription ?: @"未知错误"]]; }
/// 本页仅记录奖励回调，不发放业务奖励。
- (void)rewardVideoAdDidReward:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didReward · 收到奖励回调"]; }
/// 点击回调本身不注入异常。
- (void)rewardVideoAdDidClick:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didClick · 用户点击"]; }
/// 用户选择跳过。
- (void)rewardVideoAdDidClickSkip:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didClickSkip · 用户跳过"]; }
/// 应用内落地页打开。
- (void)rewardVideoAdDidOpenLandingPage:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didOpenLandingPage · 打开落地页"]; }
/// 应用内落地页关闭。
- (void)rewardVideoAdDidCloseLandingPage:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"didCloseLandingPage · 返回广告"]; }
/// 广告即将关闭。
- (void)rewardVideoAdWillClose:(HXRewardVideoAd *)ad { [self recordForAd:ad event:@"willClose · 即将关闭"]; }
/// 广告结束后保留错误触发结果。
- (void)rewardVideoAdDidClose:(HXRewardVideoAd *)ad {
    if (ad != self.rewardAd) return;
    BOOL triggered = self.didTrigger;
    [self record:@"didClose · 已关闭"];
    [self detachCurrentAd];
    [self setStatus:triggered ? @"广告已关闭，本轮目标错误已触发。" : @"广告已关闭，本轮未进入目标错误路径。"];
}
@end
#endif
