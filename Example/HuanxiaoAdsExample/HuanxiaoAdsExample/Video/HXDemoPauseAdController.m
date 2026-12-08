#import "HXDemoPauseAdController.h"
#import "HXDemoPauseAdCreativeView.h"
#import "HXDemoAdSession.h"
#import "HXDemoAdOrnaments.h"
#import "HXDemoConfiguration.h"
#import "HXDemoLifecycleView.h"
#import "HXDemoTheme.h"

@interface HXDemoPauseAdController ()
/// 宿主由播放器持有，退出后不会被广告控制器保活。
@property (nonatomic, weak) UIView *host;
/// 当前竖屏或横屏页面，用于 SDK 落地页展示。
@property (nonatomic, weak) UIViewController *presenter;
/// 当前模式对应的已有信息流配置键。
@property (nonatomic, copy) NSString *placementKey;
/// 当前广告会话，临时收起和横竖屏切换均复用。
@property (nonatomic, strong) HXDemoAdSession *session;
/// 半透明遮罩，仅覆盖播放器允许的广告区域。
@property (nonatomic, strong) UIView *overlay;
/// 白色圆角内容容器。
@property (nonatomic, strong) UIView *card;
/// 模板和合规内容超出窗口时可滚动查看。
@property (nonatomic, strong) UIScrollView *scrollView;
/// 模板没有统一外部关闭外观，额外提供小关闭入口。
@property (nonatomic, strong) UIButton *templateClose;
/// 当前页面完整的真实生命周期。
@property (nonatomic, strong, readwrite) HXDemoLifecycleView *lifecycle;
/// 仍处于用户要求展示广告的暂停轮次。
@property (nonatomic) BOOL wanted;
/// 用户已关闭本轮，前台恢复和布局变化都不能再弹出。
@property (nonatomic) BOOL dismissed;
/// 同一轮只回调一次主动关闭结果。
@property (nonatomic) BOOL dismissReported;
/// 当前应用是否允许展示。
@property (nonatomic) BOOL applicationActive;
/// 合规浏览器可能不触发整页消失，单独记录遮挡。
@property (nonatomic) BOOL coveredByCompliance;
/// 已尝试请求，失败后不因每次布局循环重试。
@property (nonatomic) BOOL attempted;
/// 首次展示或恢复时淡入，尺寸更新不重复动画。
@property (nonatomic) BOOL revealed;
/// 请求时的实际广告宽度。
@property (nonatomic) CGFloat requestWidth;
/// 代次与会话身份共同拒绝迟到回调。
@property (nonatomic) NSUInteger generation;
/// 旧退场动画不能隐藏刚恢复的广告层。
@property (nonatomic) NSUInteger presentationGeneration;
/// 日志中的请求编号。
@property (nonatomic) NSUInteger sequence;
/// 合并同轮 SDK 回调。
@property (nonatomic) BOOL updateScheduled;
@end

@implementation HXDemoPauseAdController
/// 建立轻量容器，不主动请求广告。
- (instancetype)initWithHost:(UIView *)host {
    self = [super init];
    if (!self) return nil;
    _host = host;
    _applicationActive = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    _lifecycle = [HXDemoLifecycleView new];
    _overlay = [UIView new];
    _overlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
    _overlay.hidden = YES;
    _card = [UIView new];
    _card.backgroundColor = UIColor.whiteColor;
    _card.layer.cornerRadius = 14;
    _card.layer.cornerCurve = kCACornerCurveContinuous;
    _card.clipsToBounds = YES;
    _scrollView = [UIScrollView new];
    _scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _scrollView.showsHorizontalScrollIndicator = NO;
    _templateClose = [HXDemoAdOrnaments closeButtonCompact:YES];
    [_templateClose addTarget:self action:@selector(closeTemplate) forControlEvents:UIControlEventTouchUpInside];
    [_overlay addSubview:_card];
    [_card addSubview:_scrollView];
    [_card addSubview:_templateClose];
    return self;
}
/// 同一广告恢复原视图，跨控制器只更新落地页入口。
- (void)showForPresenter:(UIViewController *)presenter placementKey:(NSString *)key {
    NSString *selected = [@[@"native", @"nativeCustom"] containsObject:key] ? key : @"nativeCustom";
    if (![self.placementKey isEqualToString:selected] || self.dismissed) [self reset];
    self.presenter = presenter;
    self.placementKey = selected;
    self.wanted = YES;
    [self.session updatePresenter:presenter];
    [self layoutForBoundsChange];
}
/// 菜单和转向只收起画面，不结束本轮广告。
- (void)hide {
    self.wanted = NO;
    [self clearPresentation];
}
/// 只有明确结束当前广告时才关闭 SDK 会话。
- (void)reset {
    self.wanted = NO;
    [self cancelSession:@"继续播放、主动重载、切换配置或退出页面"];
    self.presenter = nil;
    self.placementKey = nil;
    self.dismissed = NO;
    self.dismissReported = NO;
}
/// 失活只移走视图，不能关闭仍在进行的外跳和落地页会话。
- (void)setApplicationActive:(BOOL)active {
    _applicationActive = active;
    if (!active) {
        [self clearPresentation];
        return;
    }
    [self beginRequestIfNeeded];
    [self updatePresentation];
}
/// 可用宽度由宿主决定，不把广告拉伸到整个横屏。
- (CGFloat)availableWidth { return MIN(480, MAX(1, self.host.bounds.size.width - 24)); }
/// 首次请求按窗口短边预留空间，模板切回竖屏也能完整展示。
- (CGFloat)initialRequestWidth {
    CGSize size = self.host.window.bounds.size;
    CGFloat portraitWidth = MAX(1, MIN(size.width, size.height) - 48);
    return MIN([self availableWidth], portraitWidth);
}
/// 合规页离开后继续使用原会话，不重复曝光请求。
- (void)setCoveredByCompliance:(BOOL)covered {
    _coveredByCompliance = covered;
    if (covered) [self clearPresentation];
    else { [self beginRequestIfNeeded]; [self updatePresentation]; }
}
/// 检查真实层级，隐藏宿主不能启动 SDK 展示。
- (BOOL)hostIsVisible {
    UIView *host = self.host;
    UIWindow *window = host.window;
    if (!self.wanted || self.dismissed || self.coveredByCompliance || !self.applicationActive || UIApplication.sharedApplication.applicationState != UIApplicationStateActive || !window.isKeyWindow || !self.presenter.viewIfLoaded.window || self.presenter.presentedViewController) return NO;
    if (host.bounds.size.width < 120 || host.bounds.size.height < 64) return NO;
    if (self.presenter.navigationController && self.presenter.navigationController.topViewController != self.presenter) return NO;
    for (UIView *ancestor = host; ancestor; ancestor = ancestor.superview) if (ancestor.hidden || ancestor.alpha < 0.01) return NO;
    CGRect visible = CGRectIntersection([host convertRect:host.bounds toView:window], window.bounds);
    return !CGRectIsEmpty(visible) && visible.size.width > 1 && visible.size.height > 1;
}
/// 每个会话只请求一次，临时收起期间也保留加载结果。
- (void)beginRequestIfNeeded {
    if (self.attempted || self.session || ![self hostIsVisible]) return;
    self.attempted = YES;
    self.requestWidth = [self initialRequestWidth];
    HXDemoConfiguration *configuration = HXDemoConfiguration.sharedConfiguration;
    NSString *placement = [configuration placementForFormat:self.placementKey];
    if (!configuration.ready || !placement.length) {
        [self.lifecycle appendEvent:@"暂停广告未请求" detail:configuration.ready ? @"请在广告设置中填写当前信息流代码位" : configuration.initializationStatus];
        return;
    }
    NSUInteger generation = self.generation;
    NSString *label = [NSString stringWithFormat:@"暂停广告 %lu", (unsigned long)++self.sequence];
    HXDemoAdSession *session = [[HXDemoAdSession alloc] initWithFormat:@"native" placement:placement presenter:self.presenter size:CGSizeMake(self.requestWidth, 0)];
    self.session = session;
    __weak typeof(self) weakSelf = self;
    __weak HXDemoAdSession *weakSession = session;
    // 只有服务端自渲染分支使用紧凑卡片，模板保留 SDK 原视图。
    session.nativeCreativeFactory = ^UIView<HXDemoNativeCreative> *(HXNativeAdRenderData *data, CGFloat width, UIView *video, UIViewController *presenter) {
        return [[HXDemoPauseAdCreativeView alloc] initWithData:data width:width videoView:video presenter:presenter];
    };
    // 记录真实回调，不使用暂停或计时动作伪造曝光。
    session.onEvent = ^(NSString *event, NSString *detail) {
        if (weakSelf.generation == generation && weakSelf.session == weakSession) [weakSelf.lifecycle appendEvent:[NSString stringWithFormat:@"%@ · %@", label, event] detail:detail];
    };
    // 模板高度和关闭结果都由当前会话驱动。
    session.onChange = ^{ if (weakSelf.generation == generation && weakSelf.session == weakSession) [weakSelf scheduleUpdate]; };
    [session load];
}
/// 回调合并后读取最新会话，旧轮次不会复活遮罩。
- (void)scheduleUpdate {
    if (self.updateScheduled) return;
    self.updateScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.updateScheduled = NO;
        [self updatePresentation];
    });
}
/// 加载成功后才展示；失败和关闭立即移除遮罩。
- (void)updatePresentation {
    HXDemoAdSession *session = self.session;
    if ([@[@"失败", @"已关闭"] containsObject:session.state]) {
        BOOL closed = [session.state isEqualToString:@"已关闭"];
        session.onEvent = nil; session.onChange = nil;
        self.session = nil;
        [self removePresentation];
        if (closed) [self reportDismissal];
        return;
    }
    if (![self hostIsVisible]) { [self clearPresentation]; return; }
    if (!session.adView || [@[@"加载中", @"待加载", @"关闭中"] containsObject:session.state]) { [self clearPresentation]; return; }
    if (!session.displayed) {
        if (!session.ready) { [session close]; return; }
        [session show];
    }
    if (session != self.session || !session.displayed || ![self hostIsVisible]) return;
    [self layoutPresentation];
    BOOL firstAppearance = !self.revealed || self.overlay.hidden || !self.overlay.userInteractionEnabled;
    if (!self.overlay.userInteractionEnabled) {
        self.presentationGeneration++;
        [self.overlay.layer removeAllAnimations];
    }
    self.overlay.userInteractionEnabled = YES;
    self.overlay.hidden = NO;
    self.overlay.alpha = firstAppearance ? 0 : 1;
    if (self.overlay.superview != self.host) [self.host addSubview:self.overlay];
    session.adView.hidden = NO;
    if (session.adView.superview != self.scrollView) [self.scrollView addSubview:session.adView];
    if (firstAppearance) {
        self.revealed = YES;
        [HXDemoTheme animateView:self.overlay changes:^{ self.overlay.alpha = 1; }];
    }
}
/// 自渲染重排原卡片；模板保持请求宽度，避免素材变形。
- (CGFloat)contentWidth {
    return [self.session.adView conformsToProtocol:@protocol(HXDemoNativeCreative)] ? [self availableWidth] : self.requestWidth;
}
/// 使用真实推荐高度，超出的内容通过内层滚动访问。
- (CGFloat)contentHeightForWidth:(CGFloat)width {
    UIView *view = self.session.adView;
    CGFloat height = [view conformsToProtocol:@protocol(HXDemoNativeCreative)]
        ? [(id<HXDemoNativeCreative>)view preferredHeightForWidth:width]
        : (self.session.recommendedHeight > 0 ? self.session.recommendedHeight : view.bounds.size.height);
    return isfinite(height) && height > 0 ? height : 1;
}
/// 只缩小可滚动的窗口，不压缩模板或裁掉合规内容。
- (void)layoutPresentation {
    CGSize size = self.host.bounds.size;
    CGFloat contentWidth = [self contentWidth];
    CGFloat viewportWidth = MIN(contentWidth, [self availableWidth]);
    CGFloat contentHeight = [self contentHeightForWidth:contentWidth];
    BOOL custom = [self.session.adView conformsToProtocol:@protocol(HXDemoNativeCreative)];
    CGFloat header = custom ? 0 : 44;
    CGFloat height = MIN(MAX(1, size.height - 16), contentHeight + header);
    self.overlay.frame = self.host.bounds;
    self.card.frame = CGRectMake((size.width - viewportWidth) / 2, (size.height - height) / 2, viewportWidth, height);
    self.scrollView.frame = CGRectMake(0, header, viewportWidth, MAX(1, height - header));
    self.scrollView.contentSize = CGSizeMake(contentWidth, contentHeight);
    self.scrollView.showsVerticalScrollIndicator = contentHeight > self.scrollView.bounds.size.height + 0.5;
    self.scrollView.showsHorizontalScrollIndicator = contentWidth > viewportWidth + 0.5;
    self.scrollView.scrollEnabled = self.scrollView.showsVerticalScrollIndicator || self.scrollView.showsHorizontalScrollIndicator;
    CGPoint offset = self.scrollView.contentOffset;
    self.scrollView.contentOffset = CGPointMake(MIN(MAX(0, offset.x), MAX(0, contentWidth - viewportWidth)), MIN(MAX(0, offset.y), MAX(0, contentHeight - self.scrollView.bounds.size.height)));
    self.templateClose.hidden = custom;
    self.templateClose.frame = CGRectMake(viewportWidth - 44, 0, 44, 44);
    self.session.adView.frame = CGRectMake(0, 0, contentWidth, contentHeight);
}
/// 旋转只调整可视窗口，保留原广告与已完成的曝光。
- (void)layoutForBoundsChange {
    if (!self.wanted || self.dismissed) return;
    // 落地页转场引起的临时尺寸变化，不中断正在交互的广告。
    if (![self hostIsVisible]) { [self clearPresentation]; return; }
    [self beginRequestIfNeeded];
    [self updatePresentation];
}
/// 模板的外部关闭操作仍调用真实 SDK 会话。
- (void)closeTemplate {
    if (self.dismissed) return;
    [self.lifecycle appendEvent:@"点击关闭" detail:@"关闭暂停广告，视频保持暂停"];
    HXDemoAdSession *session = self.session;
    [self reportDismissal];
    [session close];
}
/// SDK 关闭与外部关闭都只通知一次，不自动恢复用户视频。
- (void)reportDismissal {
    self.dismissed = YES;
    [self clearPresentation];
    if (self.dismissReported) return;
    self.dismissReported = YES;
    if (self.onDismiss) self.onDismiss();
}
/// 先隐藏真实广告，再淡出空容器；保留层级供横竖屏迁移宿主。
- (void)clearPresentation {
    self.session.adView.hidden = YES;
    if (!self.overlay.superview || !self.overlay.userInteractionEnabled) return;
    self.overlay.userInteractionEnabled = NO;
    NSUInteger generation = ++self.presentationGeneration;
    if (![HXDemoTheme canAnimateView:self.overlay]) { self.overlay.hidden = YES; self.overlay.alpha = 1; return; }
    __weak typeof(self) weakSelf = self;
    // 退场期间广告已隐藏，不参与点击、曝光和运动交互。
    [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        weakSelf.overlay.alpha = 0;
    } completion:^(BOOL finished) {
        if (weakSelf.presentationGeneration != generation) return;
        weakSelf.overlay.hidden = YES;
        weakSelf.overlay.alpha = 1;
    }];
}
/// 会话结束后移除空容器，作废尚未完成的退场动画。
- (void)removePresentation {
    self.presentationGeneration++;
    [self.overlay.layer removeAllAnimations];
    [self.overlay removeFromSuperview];
    self.overlay.hidden = YES;
    self.overlay.alpha = 1;
    self.overlay.userInteractionEnabled = NO;
}
/// 先切断旧代理闭包，再关闭并重置布局状态。
- (void)cancelSession:(NSString *)reason {
    self.generation++;
    HXDemoAdSession *previous = self.session;
    self.session = nil;
    if (previous) [self.lifecycle appendEvent:@"结束暂停广告" detail:reason];
    previous.onEvent = nil; previous.onChange = nil;
    [previous.adView removeFromSuperview];
    [previous close];
    [self removePresentation];
    self.scrollView.contentOffset = CGPointZero;
    self.attempted = NO;
    self.revealed = NO;
    self.requestWidth = 0;
}
/// 播放页退出后不保留网络请求或广告回调。
- (void)dealloc {
    _session.onEvent = nil; _session.onChange = nil;
    [_session.adView removeFromSuperview];
    [_session close];
    [_overlay removeFromSuperview];
}
@end
