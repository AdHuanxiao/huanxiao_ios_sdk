#import "HXDemoAdSession.h"
#import "HXDemoCreativeView.h"
#import "HXDemoVideoView.h"
#import "HXDemoConfiguration.h"

@interface HXDemoAdSession ()
/// 本会话使用的广告类型。
@property (nonatomic, copy) NSString *format;
/// 已校验的本次广告代码位。
@property (nonatomic, copy) NSString *placement;
/// 所属页面，避免页面与会话循环持有。
@property (nonatomic, weak) UIViewController *presenter;
/// 内容区域尺寸，信息流按实际宽度请求。
@property (nonatomic) CGSize size;
/// 只允许启动一次请求。
@property (nonatomic) BOOL attempted;
/// 只允许展示一次素材。
@property (nonatomic, readwrite) BOOL displayed;
/// 防止重复发放示例奖励。
@property (nonatomic) BOOL rewarded;
/// 广告已关闭，后续只等待本轮落地页结束。
@property (nonatomic) BOOL adClosed;
/// 开屏落地页尚未关闭，需保留广告代理。
@property (nonatomic) BOOL splashLandingPageOpen;
/// 上次记录的视频进度档位。
@property (nonatomic) NSInteger progressStep;
/// 当前阶段。
@property (nonatomic, copy, readwrite) NSString *state;
/// 开屏广告实例。
@property (nonatomic, strong) HXSplashAd *splash;
/// 插屏广告实例。
@property (nonatomic, strong) HXInterstitialAd *interstitial;
/// 信息流广告实例。
@property (nonatomic, strong) HXNativeAd *native;
/// 激励视频广告实例。
@property (nonatomic, strong) HXRewardVideoAd *reward;
/// 页面实际挂载的信息流视图。
@property (nonatomic, strong, readwrite) UIView *adView;
/// 当前自渲染内容，关闭后释放。
@property (nonatomic, strong) UIView<HXDemoNativeCreative> *creative;
/// 信息流媒体播放器。
@property (nonatomic, strong) HXDemoVideoView *video;
/// SDK 返回的信息流推荐高度。
@property (nonatomic, readwrite) CGFloat recommendedHeight;
@end

@implementation HXDemoAdSession

/// 保存请求参数，不在初始化阶段发起网络请求。
- (instancetype)initWithFormat:(NSString *)format placement:(NSString *)placement presenter:(UIViewController *)presenter size:(CGSize)size {
    self = [super init];
    if (!self) return nil;
    _format = [format copy];
    _placement = [placement stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    _presenter = presenter;
    _size = size;
    _state = @"待加载";
    _muted = YES;
    _closeAdAfterClick = NO;
    _progressStep = -1;
    return self;
}

/// 横竖屏切换只更新页面引用，不重建或重绑广告。
- (void)updatePresenter:(UIViewController *)presenter {
    self.presenter = presenter;
    self.native.landingPageRootViewController = presenter;
    if ([self.creative respondsToSelector:@selector(updatePresenter:)]) [self.creative updatePresenter:presenter];
}

/// 当前会话只拥有一种广告，回调需匹配该实例。
- (id)currentAd { return self.splash ?: self.interstitial ?: self.native ?: self.reward; }

/// 同时检查本地阶段和 SDK 有效期。
- (BOOL)ready {
    if (self.displayed || ![self.state isEqualToString:@"已就绪"]) return NO;
    return self.splash.isAdValid || self.interstitial.isAdValid || self.native.isAdValid || self.reward.isAdValid;
}

/// 先更新阶段，再通知页面与时间线。
- (void)record:(NSString *)event detail:(NSString *)detail state:(NSString *)state {
    // 关闭中只接收终态，迟到的曝光回调不能重新打开会话。
    BOOL closing = [self.state isEqualToString:@"关闭中"];
    BOOL acceptsState = !self.adClosed || [state isEqualToString:@"已关闭"];
    if (state && acceptsState && (!closing || [@[@"已关闭", @"失败"] containsObject:state])) self.state = state;
    if (self.onEvent) self.onEvent(event, detail ?: @"");
    if (self.onChange) self.onChange();
}

/// 校验公开边界；失败时不向 SDK 发送请求。
- (void)load {
    if (self.attempted) return;
    self.attempted = YES;
    if (![HXDemoConfiguration isValidIdentifier:self.placement] || ![@[@"splash", @"interstitial", @"native", @"reward"] containsObject:self.format] || !isfinite(self.size.width) || self.size.width <= 0) {
        [self record:@"请求未发送" detail:@"请检查广告类型、代码位及容器尺寸" state:@"失败"];
        return;
    }
    [self record:@"发起加载" detail:[NSString stringWithFormat:@"代码位 %@", self.placement] state:@"加载中"];
    if ([self.format isEqualToString:@"splash"]) {
        self.splash = [[HXSplashAd alloc] initWithAdSpotID:self.placement];
        self.splash.delegate = self;
        self.splash.videoMuted = self.muted;
        self.splash.closeAdAfterClick = self.closeAdAfterClick;
        self.splash.landingPageRootViewController = self.presenter;
        [self.splash loadAd];
    } else if ([self.format isEqualToString:@"interstitial"]) {
        self.interstitial = [[HXInterstitialAd alloc] initWithAdSpotID:self.placement];
        self.interstitial.delegate = self;
        self.interstitial.videoMuted = self.muted;
        self.interstitial.landingPageRootViewController = self.presenter;
        [self.interstitial loadAd];
    } else if ([self.format isEqualToString:@"reward"]) {
        self.reward = [[HXRewardVideoAd alloc] initWithAdSpotID:self.placement];
        self.reward.delegate = self;
        self.reward.videoMuted = self.muted;
        self.reward.landingPageRootViewController = self.presenter;
        [self.reward loadAd];
    } else [self loadNative];
}

/// 信息流每次请求创建新实例，配置须在 loadAd 前设置。
- (void)loadNative {
    self.native = [[HXNativeAd alloc] initWithAdSpotID:self.placement size:CGSizeMake(self.size.width, 0)];
    self.native.delegate = self;
    self.native.videoMuted = self.muted;
    self.native.actReward = self.actReward;
    self.native.videoRenderMode = self.customVideo ? HXNativeVideoRenderModeCustom : HXNativeVideoRenderModeSDK;
    self.native.landingPageRootViewController = self.presenter;
    [self.native loadAd];
}

/// 展示前检查窗口与有效期，避免重复 show。
- (void)show {
    if (!self.ready || !self.presenter.view.window || self.presenter.presentedViewController) {
        [self record:@"暂不能展示" detail:@"请确认广告已加载、未过期，且当前页面可见" state:nil];
        return;
    }
    self.displayed = YES;
    if (self.creative && !self.native) {
        CGSize viewport = self.presenter.view.window.bounds.size;
        CGSize contentSize = self.splash ? viewport : CGSizeMake(MIN(viewport.width - 40, 420), MIN(viewport.height - 100, 640));
        self.creative.frame = (CGRect){CGPointZero, contentSize};
        [self.creative setNeedsLayout];
        [self.creative layoutIfNeeded];
    }
    [self record:@"请求展示" detail:@"等待 SDK 曝光回调" state:@"展示中"];
    if (self.splash) [self.splash showInWindow:self.presenter.view.window];
    else if (self.interstitial) [self.interstitial showFromViewController:self.presenter];
    else if (self.reward) [self.reward showFromViewController:self.presenter];
    else if (self.onChange) self.onChange();
}

/// 主动取消只记录操作，关闭阶段以 SDK 回调为准。
- (void)close {
    if (self.adClosed) { [self releaseAd]; return; }
    if (!self.currentAd || [self.state isEqualToString:@"关闭中"]) return;
    [self record:@"请求关闭" detail:@"结束本次请求或展示" state:@"关闭中"];
    [self.splash close];
    [self.interstitial close];
    [self.native close];
    [self.reward close];
}

/// 失败时终止本轮资源，不继续展示。
- (void)failed:(NSError *)error phase:(NSString *)phase ad:(id)ad {
    if (!ad || ad != self.currentAd || self.adClosed) return;
    [self releaseAd];
    [self record:phase detail:[NSString stringWithFormat:@"%@ (%ld) · %@", error.domain ?: @"Demo", (long)error.code, error.localizedDescription ?: @"未返回原因"] state:@"失败"];
}

/// 广告关闭即释放画面，开屏落地页未结束时继续接收关闭回调。
- (void)didClose:(id)ad callback:(NSString *)callback {
    if (!ad || ad != self.currentAd || self.adClosed) return;
    self.adClosed = YES;
    if (ad == self.splash && self.splashLandingPageOpen) [self releaseDisplayResources];
    else [self releaseAd];
    [self record:@"已关闭" detail:callback state:@"已关闭"];
}

/// 停止素材任务并释放展示视图，不改动落地页代理。
- (void)releaseDisplayResources {
    self.creative.onImageError = nil;
    [self.creative cancelImageRequests];
    self.video.onEvent = nil;
    [self.video stop];
    [self.adView removeFromSuperview];
    [self.creative removeFromSuperview];
    self.adView = nil;
    self.creative = nil;
    self.nativeCreativeFactory = nil;
    self.video = nil;
}

/// 切断代理后释放广告，迟到回调不会影响下一轮。
- (void)releaseAd {
    self.splash.delegate = nil;
    self.interstitial.delegate = nil;
    self.native.delegate = nil;
    self.reward.delegate = nil;
    [self.splash close];
    [self.interstitial close];
    [self.native close];
    [self.reward close];
    [self releaseDisplayResources];
    self.splashLandingPageOpen = NO;
    self.splash = nil;
    self.interstitial = nil;
    self.native = nil;
    self.reward = nil;
}

/// 全屏自渲染需先完成组件布局，再绑定容器。
- (BOOL)prepareFullscreen:(HXFullscreenAdRenderData *)data splash:(BOOL)splash {
    if (!data) return NO;
    CGSize size = self.presenter.view.window.bounds.size;
    if (!splash) size = CGSizeMake(MIN(size.width - 40, 420), MIN(size.height - 100, 640));
    if (size.width <= 0 || size.height <= 0) return NO;
    self.creative = [[HXDemoCreativeView alloc] initWithFullscreenData:data size:size];
    [self observeImageErrors];
    NSError *error = nil;
    BOOL bound = [data bindWithContainer:self.creative clickableViews:self.creative.clickableViews rootViewController:self.presenter error:&error];
    if (!bound) [self record:@"绑定失败" detail:error.localizedDescription ?: @"内容容器无效" state:nil];
    else [self record:@"自渲染已绑定" detail:@"视频、交互与关闭由 SDK 管理" state:nil];
    return bound;
}

/// 图片结果只属于当前素材，失败显示在生命周期中。
- (void)observeImageErrors {
    __weak typeof(self) weakSelf = self;
    self.creative.onImageError = ^(NSString *message) { [weakSelf record:@"图片加载失败" detail:message state:nil]; };
}

/// 记录加载结果及服务端实际渲染方式。
- (void)loaded:(id)ad callback:(NSString *)callback custom:(BOOL)custom ecpm:(NSUInteger)ecpm {
    if (ad != self.currentAd) return;
    NSString *detail = [NSString stringWithFormat:@"%@\n%@ · eCPM %lu 分/CPM", callback, custom ? @"服务端返回自渲染" : @"服务端返回模板渲染", (unsigned long)ecpm];
    [self record:@"加载成功" detail:detail state:@"已就绪"];
}

/// 开屏加载成功后同步准备可能的自渲染内容。
- (void)splashAdDidLoad:(HXSplashAd *)ad {
    if (ad != self.splash || ![self.state isEqualToString:@"加载中"]) return;
    if (ad.renderMode == HXFullscreenAdRenderModeCustom && ![self prepareFullscreen:ad.renderData splash:YES]) {
        [self failed:[NSError errorWithDomain:@"Demo" code:1 userInfo:@{NSLocalizedDescriptionKey:@"开屏自渲染绑定失败"}] phase:@"准备失败" ad:ad];
        return;
    }
    [self loaded:ad callback:@"splashAdDidLoad:" custom:ad.renderMode == HXFullscreenAdRenderModeCustom ecpm:ad.ecpm];
}

/// 插屏按真实渲染方式选择 SDK 模板或媒体卡片。
- (void)interstitialAdDidLoad:(HXInterstitialAd *)ad {
    if (ad != self.interstitial || ![self.state isEqualToString:@"加载中"]) return;
    if (ad.renderMode == HXFullscreenAdRenderModeCustom && ![self prepareFullscreen:ad.renderData splash:NO]) {
        [self failed:[NSError errorWithDomain:@"Demo" code:2 userInfo:@{NSLocalizedDescriptionKey:@"插屏自渲染绑定失败"}] phase:@"准备失败" ad:ad];
        return;
    }
    [self loaded:ad callback:@"interstitialAdDidLoad:" custom:ad.renderMode == HXFullscreenAdRenderModeCustom ecpm:ad.ecpm];
}

/// 信息流只准备视图，点击展示后才挂到页面。
- (void)nativeAdDidLoad:(HXNativeAd *)ad {
    if (ad != self.native || ![self.state isEqualToString:@"加载中"]) return;
    if (ad.renderMode == HXNativeAdRenderModeCustom) {
        if (![self prepareNative:ad]) return;
    } else self.adView = ad.adView;
    if (!self.adView) {
        [self failed:[NSError errorWithDomain:@"Demo" code:3 userInfo:@{NSLocalizedDescriptionKey:@"没有可展示的广告视图"}] phase:@"准备失败" ad:ad];
        return;
    }
    if (!self.creative) self.adView.frame = CGRectMake(0, 0, self.size.width, self.recommendedHeight > 0 ? self.recommendedHeight : 320);
    [self loaded:ad callback:@"nativeAdDidLoad:" custom:ad.renderMode == HXNativeAdRenderModeCustom ecpm:ad.ecpm];
}

/// 信息流绑定保留组件，可选媒体播放器事件回传。
- (BOOL)prepareNative:(HXNativeAd *)ad {
    if (!ad.renderData) {
        [self failed:[NSError errorWithDomain:@"Demo" code:4 userInfo:@{NSLocalizedDescriptionKey:@"自渲染素材为空"}] phase:@"准备失败" ad:ad];
        return NO;
    }
    __weak typeof(self) weakSelf = self;
    if (self.customVideo && ad.renderData.isVideoAd) {
        self.video = [[HXDemoVideoView alloc] initWithAd:ad];
        self.video.onEvent = ^(NSString *event, NSString *detail) { [weakSelf record:event detail:detail state:nil]; };
    }
    self.creative = self.nativeCreativeFactory ? self.nativeCreativeFactory(ad.renderData, self.size.width, self.video, self.presenter)
        : [[HXDemoCreativeView alloc] initWithNativeData:ad.renderData width:self.size.width videoView:self.video presenter:self.presenter];
    if (![self validateNativeCreative:ad]) return NO;
    [self observeImageErrors];
    if (self.video) [ad.renderData bindWithContainer:self.creative clickableViews:self.creative.clickableViews customVideoView:self.video videoDelegate:self.video];
    else [ad.renderData bindWithContainer:self.creative clickableViews:self.creative.clickableViews];
    [ad.renderData addCloseTarget:self.creative.nativeCloseButton];
    self.adView = self.creative;
    [self record:@"自渲染已绑定" detail:self.video ? @"使用媒体播放器，回传真实播放事件" : @"使用 SDK 视频组件" state:nil];
    return YES;
}

/// 绑定前检查容器尺寸与 SDK 组件，避免工厂返回不完整的广告视图。
- (BOOL)validateNativeCreative:(HXNativeAd *)ad {
    UIView<HXDemoNativeCreative> *view = self.creative;
    if (![view isKindOfClass:UIView.class] || ![view conformsToProtocol:@protocol(HXDemoNativeCreative)]) {
        self.creative = nil;
        return [self failNativeCreative:ad];
    }
    CGFloat height = [view preferredHeightForWidth:self.size.width];
    BOOL valid = !view.superview && isfinite(height) && height > 0 && view.clickableViews.count > 0;
    valid = valid && view.nativeCloseButton && [view.nativeCloseButton isDescendantOfView:view];
    for (UIView *target in view.clickableViews) {
        valid = valid && [target isKindOfClass:UIView.class] && [target isDescendantOfView:view] && target != view.nativeCloseButton;
    }
    UIView *media = self.video ?: ad.renderData.mediaView;
    if (media) valid = valid && [media isDescendantOfView:view];
    UIView *interaction = ad.renderData.interactionContainerView;
    if (interaction) {
        CGSize size = interaction.bounds.size;
        valid = valid && [interaction isDescendantOfView:view] && size.width > 0 && isfinite(size.width) && fabs(size.width - size.height) < 0.5;
    }
    return valid ? YES : [self failNativeCreative:ad];
}

/// 容器不完整时结束本轮，不尝试曝光或补绑定。
- (BOOL)failNativeCreative:(HXNativeAd *)ad {
    NSError *error = [NSError errorWithDomain:@"Demo" code:5 userInfo:@{NSLocalizedDescriptionKey:@"自渲染容器尺寸或 SDK 组件不完整"}];
    [self failed:error phase:@"准备失败" ad:ad];
    return NO;
}

/// 激励视频加载完毕后等待用户主动展示。
- (void)rewardVideoAdDidLoad:(HXRewardVideoAd *)ad {
    if (ad != self.reward || ![self.state isEqualToString:@"加载中"]) return;
    [self loaded:ad callback:@"rewardVideoAdDidLoad:" custom:NO ecpm:ad.ecpm];
}

/// 模板推荐高度到达后同步更新页面容器。
- (void)nativeAd:(HXNativeAd *)ad didCalculateRecommendedHeight:(CGFloat)height {
    if (ad != self.native || !isfinite(height) || height <= 0) return;
    self.recommendedHeight = height;
    if (self.adView && !self.creative) self.adView.frame = CGRectMake(0, 0, self.size.width, height);
    [self record:@"推荐高度" detail:[NSString stringWithFormat:@"nativeAd:didCalculateRecommendedHeight: · %.0f pt", height] state:nil];
}

/// 只有 SDK 的奖励回调可确认奖励，每轮最多记录一次。
- (void)grantReward:(id)ad callback:(NSString *)callback {
    if (ad != self.currentAd || self.rewarded) return;
    self.rewarded = YES;
    [self record:@"奖励达标" detail:[callback stringByAppendingString:@"\n示例奖励已确认；正式奖励由业务服务端校验发放"] state:nil];
}
/// 激励视频奖励，不使用播放完成代替。
- (void)rewardVideoAdDidReward:(HXRewardVideoAd *)ad { [self grantReward:ad callback:@"rewardVideoAdDidReward:"]; }
/// 行为激励奖励，不使用点击或返回代替。
- (void)nativeAdDidReward:(HXNativeAd *)ad { [self grantReward:ad callback:@"nativeAdDidReward:"]; }
/// 行为浏览未达标时显示还差多少秒。
- (void)nativeAd:(HXNativeAd *)ad didFailRewardWithRemainingTime:(NSInteger)remainingTime {
    if (ad != self.native) return;
    [self record:@"奖励未达标" detail:[NSString stringWithFormat:@"nativeAd:didFailRewardWithRemainingTime: · 还需 %ld 秒", (long)remainingTime] state:nil];
}
/// 高频播放回调只保留四个进度节点，避免频繁重排页面。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad playProgress:(CGFloat)progress currentTime:(NSTimeInterval)currentTime totalTime:(NSTimeInterval)totalTime {
    if (ad != self.reward || !isfinite(progress)) return;
    NSInteger step = MIN(4, MAX(0, (NSInteger)(progress * 4)));
    if (step <= self.progressStep) return;
    self.progressStep = step;
    [self record:@"播放进度" detail:[NSString stringWithFormat:@"rewardVideoAd:playProgress:currentTime:totalTime: · %.1f / %.1f 秒", currentTime, totalTime] state:nil];
}

/// 即将曝光回调只接收当前广告。
- (void)splashAdWillExpose:(HXSplashAd *)ad {
    if (ad != self.splash) return;
    [self record:@"即将曝光" detail:@"splashAdWillExpose:" state:nil];
}

/// 已曝光回调只接收当前广告。
- (void)splashAdDidExpose:(HXSplashAd *)ad {
    if (ad != self.splash) return;
    [self record:@"已曝光" detail:@"splashAdDidExpose:" state:@"已曝光"];
}

/// 点击广告回调只接收当前广告。
- (void)splashAdDidClick:(HXSplashAd *)ad {
    if (ad != self.splash) return;
    [self record:@"点击广告" detail:@"splashAdDidClick:" state:nil];
}

/// 落地页打开回调只接收当前广告。
- (void)splashAdDidOpenLandingPage:(HXSplashAd *)ad {
    if (!ad || ad != self.splash || self.splashLandingPageOpen) return;
    self.splashLandingPageOpen = YES;
    [self record:@"落地页打开" detail:@"splashAdDidOpenLandingPage:" state:nil];
}

/// 落地页关闭回调只接收当前广告。
- (void)splashAdDidCloseLandingPage:(HXSplashAd *)ad {
    if (!ad || ad != self.splash || !self.splashLandingPageOpen) return;
    self.splashLandingPageOpen = NO;
    [self record:@"落地页关闭" detail:@"splashAdDidCloseLandingPage:" state:nil];
    if (self.adClosed && ad == self.splash) [self releaseAd];
}

/// 即将关闭回调只接收当前广告。
- (void)splashAdWillClose:(HXSplashAd *)ad {
    if (ad != self.splash || self.adClosed) return;
    [self record:@"即将关闭" detail:@"splashAdWillClose:" state:@"关闭中"];
}

/// 收到真实关闭回调后释放资源。
- (void)splashAdDidClose:(HXSplashAd *)ad { [self didClose:ad callback:@"splashAdDidClose:"]; }

/// 加载失败保留 SDK 错误码与原因。
- (void)splashAd:(HXSplashAd *)ad didFailWithError:(NSError *)error { [self failed:error phase:@"加载失败 · splashAd:didFailWithError:" ad:ad]; }

/// 展示失败保留 SDK 错误码与原因。
- (void)splashAd:(HXSplashAd *)ad didFailToShowWithError:(NSError *)error { [self failed:error phase:@"展示失败 · splashAd:didFailToShowWithError:" ad:ad]; }

/// 即将曝光回调只接收当前广告。
- (void)interstitialAdWillExpose:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"即将曝光" detail:@"interstitialAdWillExpose:" state:nil];
}

/// 已曝光回调只接收当前广告。
- (void)interstitialAdDidExpose:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"已曝光" detail:@"interstitialAdDidExpose:" state:@"已曝光"];
}

/// 点击广告回调只接收当前广告。
- (void)interstitialAdDidClick:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"点击广告" detail:@"interstitialAdDidClick:" state:nil];
}

/// 落地页打开回调只接收当前广告。
- (void)interstitialAdDidOpenLandingPage:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"落地页打开" detail:@"interstitialAdDidOpenLandingPage:" state:nil];
}

/// 落地页关闭回调只接收当前广告。
- (void)interstitialAdDidCloseLandingPage:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"落地页关闭" detail:@"interstitialAdDidCloseLandingPage:" state:nil];
}

/// 即将关闭回调只接收当前广告。
- (void)interstitialAdWillClose:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"即将关闭" detail:@"interstitialAdWillClose:" state:@"关闭中"];
}

/// 收到真实关闭回调后释放资源。
- (void)interstitialAdDidClose:(HXInterstitialAd *)ad { [self didClose:ad callback:@"interstitialAdDidClose:"]; }

/// 加载失败保留 SDK 错误码与原因。
- (void)interstitialAd:(HXInterstitialAd *)ad didFailWithError:(NSError *)error { [self failed:error phase:@"加载失败 · interstitialAd:didFailWithError:" ad:ad]; }

/// 展示失败保留 SDK 错误码与原因。
- (void)interstitialAd:(HXInterstitialAd *)ad didFailToShowWithError:(NSError *)error { [self failed:error phase:@"展示失败 · interstitialAd:didFailToShowWithError:" ad:ad]; }

/// 已曝光回调只接收当前广告。
- (void)nativeAdDidExpose:(HXNativeAd *)ad {
    if (ad != self.native) return;
    [self record:@"已曝光" detail:@"nativeAdDidExpose:" state:@"已曝光"];
}

/// 点击广告回调只接收当前广告。
- (void)nativeAdDidClick:(HXNativeAd *)ad {
    if (ad != self.native) return;
    [self record:@"点击广告" detail:@"nativeAdDidClick:" state:nil];
}

/// 落地页打开回调只接收当前广告。
- (void)nativeAdDidOpenLandingPage:(HXNativeAd *)ad {
    if (ad != self.native) return;
    [self record:@"落地页打开" detail:@"nativeAdDidOpenLandingPage:" state:nil];
}

/// 落地页关闭回调只接收当前广告。
- (void)nativeAdDidCloseLandingPage:(HXNativeAd *)ad {
    if (ad != self.native) return;
    [self record:@"落地页关闭" detail:@"nativeAdDidCloseLandingPage:" state:nil];
}

/// 收到真实关闭回调后释放资源。
- (void)nativeAdDidClose:(HXNativeAd *)ad { [self didClose:ad callback:@"nativeAdDidClose:"]; }

/// 加载失败保留 SDK 错误码与原因。
- (void)nativeAd:(HXNativeAd *)ad didFailWithError:(NSError *)error { [self failed:error phase:@"加载失败 · nativeAd:didFailWithError:" ad:ad]; }

/// 即将曝光回调只接收当前广告。
- (void)rewardVideoAdWillExpose:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"即将曝光" detail:@"rewardVideoAdWillExpose:" state:nil];
}

/// 已曝光回调只接收当前广告。
- (void)rewardVideoAdDidExpose:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"已曝光" detail:@"rewardVideoAdDidExpose:" state:@"已曝光"];
}

/// 点击广告回调只接收当前广告。
- (void)rewardVideoAdDidClick:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"点击广告" detail:@"rewardVideoAdDidClick:" state:nil];
}

/// 落地页打开回调只接收当前广告。
- (void)rewardVideoAdDidOpenLandingPage:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"落地页打开" detail:@"rewardVideoAdDidOpenLandingPage:" state:nil];
}

/// 落地页关闭回调只接收当前广告。
- (void)rewardVideoAdDidCloseLandingPage:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"落地页关闭" detail:@"rewardVideoAdDidCloseLandingPage:" state:nil];
}

/// 即将关闭回调只接收当前广告。
- (void)rewardVideoAdWillClose:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"即将关闭" detail:@"rewardVideoAdWillClose:" state:@"关闭中"];
}

/// 收到真实关闭回调后释放资源。
- (void)rewardVideoAdDidClose:(HXRewardVideoAd *)ad { [self didClose:ad callback:@"rewardVideoAdDidClose:"]; }

/// 加载失败保留 SDK 错误码与原因。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad didFailWithError:(NSError *)error { [self failed:error phase:@"加载失败 · rewardVideoAd:didFailWithError:" ad:ad]; }

/// 展示失败保留 SDK 错误码与原因。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad didFailToShowWithError:(NSError *)error { [self failed:error phase:@"展示失败 · rewardVideoAd:didFailToShowWithError:" ad:ad]; }

/// 点击跳过独立记录，不推断奖励或曝光。
- (void)splashAdDidClickSkip:(HXSplashAd *)ad {
    if (ad != self.splash) return;
    [self record:@"点击跳过" detail:@"splashAdDidClickSkip:" state:nil];
}

/// 点击关闭独立记录，不推断奖励或曝光。
- (void)interstitialAdDidClickClose:(HXInterstitialAd *)ad {
    if (ad != self.interstitial) return;
    [self record:@"点击关闭" detail:@"interstitialAdDidClickClose:" state:nil];
}

/// 点击跳过独立记录，不推断奖励或曝光。
- (void)rewardVideoAdDidClickSkip:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"点击跳过" detail:@"rewardVideoAdDidClickSkip:" state:nil];
}

/// 开始播放独立记录，不推断奖励或曝光。
- (void)rewardVideoAdDidStartPlay:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"开始播放" detail:@"rewardVideoAdDidStartPlay:" state:nil];
}

/// 播放完成独立记录，不推断奖励或曝光。
- (void)rewardVideoAdDidPlayFinish:(HXRewardVideoAd *)ad {
    if (ad != self.reward) return;
    [self record:@"播放完成" detail:@"rewardVideoAdDidPlayFinish:" state:nil];
}

/// 播放失败仍允许 SDK 处理关闭，不提前误发奖励。
- (void)rewardVideoAd:(HXRewardVideoAd *)ad didPlayFailWithError:(NSError *)error {
    if (ad != self.reward) return;
    [self record:@"播放失败" detail:[NSString stringWithFormat:@"rewardVideoAd:didPlayFailWithError: · %@", error.localizedDescription] state:nil];
}
/// 页面退出时终止广告及图片、视频任务。
- (void)dealloc { [self releaseAd]; }
@end
