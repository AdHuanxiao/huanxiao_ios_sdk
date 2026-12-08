#import "HXDemoFeedDetailViewController.h"
#import "HXDemoNavigationController.h"
#import "HXDemoFeedItem.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoFeedCardView.h"
#import "HXDemoAdSession.h"
#import "HXDemoConfiguration.h"
#import "HXDemoDialogViewController.h"
#import "HXDemoLifecycleView.h"
#import <SafariServices/SafariServices.h>

@interface HXDemoFeedDetailViewController () <UIScrollViewDelegate, UIAdaptivePresentationControllerDelegate, SFSafariViewControllerDelegate>
/// 当前文章内容。
@property (nonatomic, strong) HXDemoFeedItem *item;
/// 当前收藏状态。
@property (nonatomic) BOOL saved;
/// 与内容流同步的收藏按钮。
@property (nonatomic, strong) UIButton *saveButton;
/// 继续使用已有信息流配置键，不新增广告位类型。
@property (nonatomic, copy) NSString *placementKey;
/// 详情单独持有一次广告请求，不借用来源页面的容器。
@property (nonatomic, strong) HXDemoAdSession *session;
/// 正文之后的广告位置，成功前不加入排版。
@property (nonatomic, strong) UIView *adSlot;
/// 菜单期间保留当前广告画面，真实广告移出后暂停交互。
@property (nonatomic, strong) UIView *dialogAdBackdrop;
/// 模板推荐高度或自渲染实测高度。
@property (nonatomic, strong) NSLayoutConstraint *adHeight;
/// 当前页真实广告操作与 SDK 回调。
@property (nonatomic, strong) HXDemoLifecycleView *lifecycle;
/// 换模式或退出后使旧闭包失效。
@property (nonatomic) NSUInteger generation;
/// 每次请求使用独立编号，日志可区分重试。
@property (nonatomic) NSUInteger requestSequence;
/// 已经尝试的容器宽度，避免失败后自动重复请求。
@property (nonatomic) CGFloat requestWidth;
/// 首次布局完成后才开始请求。
@property (nonatomic) BOOL requested;
/// 每轮广告只在首次进入页面时淡入，滚动重入不重复播放。
@property (nonatomic) BOOL revealedAd;
/// 合并同轮回调，不在 SDK 回调里反复修改排版。
@property (nonatomic) BOOL updateScheduled;
/// 旋转后在布局结束时重建广告。
@property (nonatomic) BOOL resizeScheduled;
/// 系统入场完成后才允许广告进入页面。
@property (nonatomic) BOOL active;
/// 将要进入后台时立即停止挂载。
@property (nonatomic) BOOL applicationPaused;
/// 已离开导航栈，拒绝新的异步工作。
@property (nonatomic) BOOL stopped;
@end

@implementation HXDemoFeedDetailViewController
/// 兼容原有入口，默认使用自渲染位配置。
- (instancetype)initWithItem:(HXDemoFeedItem *)item saved:(BOOL)saved {
    return [self initWithItem:item saved:saved placementKey:@"nativeCustom"];
}
/// 保留内容快照与来源模式，实际渲染仍以 SDK 返回为准。
- (instancetype)initWithItem:(HXDemoFeedItem *)item saved:(BOOL)saved placementKey:(NSString *)placementKey {
    self = [super init];
    if (self) {
        _item = item;
        _saved = saved;
        _placementKey = [@[@"native", @"nativeCustom"] containsObject:placementKey] ? [placementKey copy] : @"nativeCustom";
    }
    return self;
}
/// 用照片、作者和正文构成自然的阅读页面。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.item.category;
    UIImageView *cover = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork coverNamed:self.item.artworkName]];
    cover.contentMode = UIViewContentModeScaleAspectFill;
    cover.clipsToBounds = YES;
    cover.layer.cornerRadius = 18;
    [cover.heightAnchor constraintEqualToAnchor:cover.widthAnchor multiplier:MIN(1.25, 1 / MAX(0.5, self.item.aspectRatio))].active = YES;
    [self.contentStack addArrangedSubview:cover];
    [self.contentStack addArrangedSubview:[HXDemoTheme label:self.item.title size:26 weight:UIFontWeightBold]];
    [self addAuthor];
    UILabel *body = [HXDemoTheme label:self.item.summary size:17 weight:UIFontWeightRegular];
    NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
    paragraph.lineSpacing = 9;
    paragraph.paragraphSpacing = 18;
    body.attributedText = [[NSAttributedString alloc] initWithString:self.item.summary attributes:@{NSParagraphStyleAttributeName:paragraph}];
    [self.contentStack addArrangedSubview:body];
    self.saveButton = [HXDemoTheme button:@"" target:self action:@selector(toggleSaved)];
    [self.contentStack addArrangedSubview:self.saveButton];
    [self updateSavedTitle];
    self.navigationItem.rightBarButtonItem = [HXDemoNavigationController itemWithIcon:@"more" accessibilityLabel:@"分享与广告设置" target:self action:@selector(openMenu)];
    self.scrollView.delegate = self;
    self.adSlot = [UIView new];
    self.adHeight = [self.adSlot.heightAnchor constraintEqualToConstant:1];
    self.adHeight.active = YES;
    self.lifecycle = [HXDemoLifecycleView new];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationChanged:) name:UIApplicationWillResignActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationChanged:) name:UIApplicationDidBecomeActiveNotification object:nil];
}
/// 作者信息保持与内容卡片一致。
- (void)addAuthor {
    UIImageView *avatar = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork avatarForSeed:self.item.avatarSeed size:36]];
    [avatar.widthAnchor constraintEqualToConstant:36].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:36].active = YES;
    UILabel *author = [HXDemoTheme label:self.item.author size:14 weight:UIFontWeightSemibold];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[avatar, author]];
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentCenter;
    [self.contentStack addArrangedSubview:row];
}
/// 收藏操作即时反馈，并通知来源页面。
- (void)toggleSaved {
    self.saved = !self.saved;
    [HXDemoTheme transitionView:self.saveButton changes:^{ [self updateSavedTitle]; }];
    if (self.onSaveChange) self.onSaveChange(self.saved);
}
/// 收藏文案始终反映当前状态。
- (void)updateSavedTitle { [self.saveButton setTitle:self.saved ? @"已收藏，再次点击取消" : @"收藏这篇灵感" forState:UIControlStateNormal]; }
/// 系统分享面板支持复制和本机分享，不自动发送内容。
- (void)shareArticle {
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[self.item.title, self.item.summary] applicationActivities:nil];
    share.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    __weak typeof(self) weakSelf = self;
    __weak UIActivityViewController *weakShare = share;
    // 分享完成只恢复可见性检测，不重新请求广告。
    share.completionWithItemsHandler = ^(UIActivityType type, BOOL completed, NSArray *items, NSError *error) { [weakSelf finishSharing:weakShare]; };
    [self presentViewController:share animated:YES completion:nil];
}
/// 分享回调可能早于系统退场，等实际退出完成后再恢复广告。
- (void)finishSharing:(UIActivityViewController *)share {
    __weak typeof(self) weakSelf = self;
    void (^restore)(void) = ^{ [weakSelf scheduleAdUpdate]; };
    // 分享内部也可能有转场，结束后仍需确认面板本身已经退出。
    void (^finish)(void) = ^{
        if (share.presentingViewController) [share dismissViewControllerAnimated:YES completion:restore];
        else restore();
    };
    id<UIViewControllerTransitionCoordinator> coordinator = share.transitionCoordinator;
    if (coordinator && [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) { finish(); }]) return;
    finish();
}
/// 系统入场结束后才请求和挂载，返回时保留原会话。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.active = YES;
    CGFloat width = self.contentStack.bounds.size.width;
    if (self.requested && fabs(width - self.requestWidth) > 0.5) [self reloadAd];
    else if (!self.requested) [self requestAd];
    [self scheduleAdUpdate];
}
/// 详情被其他页面盖住时只移走视图，不重新绑定素材。
- (void)viewWillDisappear:(BOOL)animated {
    self.active = NO;
    [self.session.adView removeFromSuperview];
    [self removeDialogAdBackdrop];
    [super viewWillDisappear:animated];
}
/// 真正退出导航栈后取消请求，交互返回取消不会销毁广告。
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (!self.navigationController || ![self.navigationController.viewControllers containsObject:self]) {
        self.stopped = YES;
        [self cancelAd];
    }
}
/// 宽度改变后重新请求，原模板不按新宽度强行拉伸。
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.contentStack.bounds.size.width;
    if (self.active && self.requested && width > 0 && fabs(width - self.requestWidth) > 0.5) {
        [self.session.adView removeFromSuperview];
        [self scheduleResize];
        return;
    }
    if (self.adSlot.superview && self.session.adView) [self updateSlotHeight];
    [self updateAdVisibility];
}
/// 延后一轮再改广告区，避免在 Auto Layout 回调内重建请求。
- (void)scheduleResize {
    if (self.resizeScheduled || self.stopped) return;
    self.resizeScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.resizeScheduled = NO;
        if (self.active && !self.stopped && fabs(self.contentStack.bounds.size.width - self.requestWidth) > 0.5) [self reloadAd];
    });
}
/// 每次请求创建独立实例，参数来自现有信息流配置。
- (void)requestAd {
    CGFloat width = self.contentStack.bounds.size.width;
    if (self.requested || self.stopped || !self.active || !isfinite(width) || width <= 0) return;
    self.requested = YES;
    self.requestWidth = width;
    HXDemoConfiguration *configuration = HXDemoConfiguration.sharedConfiguration;
    NSString *placement = [configuration placementForFormat:self.placementKey];
    if (!configuration.ready || !placement.length) {
        [self.lifecycle appendEvent:@"广告暂未请求" detail:configuration.ready ? @"可在右上角菜单填写信息流代码位" : configuration.initializationStatus];
        return;
    }
    NSUInteger generation = self.generation;
    NSString *label = [NSString stringWithFormat:@"广告 %lu", (unsigned long)++self.requestSequence];
    HXDemoAdSession *session = [[HXDemoAdSession alloc] initWithFormat:@"native" placement:placement presenter:self size:CGSizeMake(width, 0)];
    self.session = session;
    __weak typeof(self) weakSelf = self;
    __weak HXDemoAdSession *weakSession = session;
    // 工厂只创建当前详情的卡片，SDK 模板不会进入这个分支。
    session.nativeCreativeFactory = ^UIView<HXDemoNativeCreative> *(HXNativeAdRenderData *data, CGFloat cardWidth, UIView *video, UIViewController *presenter) {
        HXDemoFeedCardView *card = [[HXDemoFeedCardView alloc] initWithAdData:data width:cardWidth videoView:video presenter:presenter compact:NO];
        // 图片迟到补齐尺寸时，只更新所属会话的广告高度。
        card.onContentChange = ^{
            if (weakSelf.generation == generation && weakSelf.session == weakSession) [weakSelf scheduleAdUpdate];
        };
        return card;
    };
    // 生命周期只记录当前实例的真实事件，不把滚动当作曝光。
    session.onEvent = ^(NSString *event, NSString *detail) {
        if (weakSelf.generation == generation && weakSelf.session == weakSession) [weakSelf.lifecycle appendEvent:[NSString stringWithFormat:@"%@ · %@", label, event] detail:detail];
    };
    // 合并当前会话的状态、高度和落地页回调。
    session.onChange = ^{
        if (weakSelf.generation == generation && weakSelf.session == weakSession) [weakSelf scheduleAdUpdate];
    };
    [session load];
}
/// 回调先合并，再读取最新会话，避免旧状态覆盖新请求。
- (void)scheduleAdUpdate {
    if (self.updateScheduled || self.stopped) return;
    self.updateScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.updateScheduled = NO;
        if (self.stopped) return;
        [self synchronizeSlot];
        [self.view layoutIfNeeded];
        [self updateAdVisibility];
    });
}
/// 只有成功的广告进入正文排版，失败和关闭不留占位。
- (void)synchronizeSlot {
    HXDemoAdSession *session = self.session;
    if ([@[@"失败", @"已关闭"] containsObject:session.state]) {
        session.onEvent = nil; session.onChange = nil;
        self.session = nil;
    }
    if (!self.session.adView || [@[@"待加载", @"加载中", @"关闭中"] containsObject:self.session.state]) {
        [self removeSlot];
        return;
    }
    [self updateSlotHeight];
    if (!self.adSlot.superview) {
        NSUInteger index = [self.contentStack.arrangedSubviews indexOfObject:self.saveButton];
        [self.contentStack insertArrangedSubview:self.adSlot atIndex:index == NSNotFound ? self.contentStack.arrangedSubviews.count : index];
    }
}
/// 模板采用 SDK 推荐高度，自渲染采用卡片完整实测高度。
- (void)updateSlotHeight {
    UIView *view = self.session.adView;
    if (!view) return;
    CGFloat width = self.contentStack.bounds.size.width;
    CGFloat height = [view conformsToProtocol:@protocol(HXDemoNativeCreative)]
        ? [(id<HXDemoNativeCreative>)view preferredHeightForWidth:width]
        : (self.session.recommendedHeight > 0 ? self.session.recommendedHeight : view.bounds.size.height);
    if (!isfinite(height) || height <= 0) return;
    if (fabs(self.adHeight.constant - height) > 0.5) self.adHeight.constant = height;
    if (view.superview == self.adSlot) view.frame = CGRectMake(0, 0, width, height);
}
/// 同时识别详情本身和导航容器弹出的页面。
- (UIViewController *)coveringController {
    return self.presentedViewController ?: self.navigationController.presentedViewController;
}
/// 可见性同时考虑滚动裁切、安全区、窗口和当前页面。
- (BOOL)slotIsVisible {
    UIWindow *window = self.view.window;
    if (!self.active || self.stopped || self.applicationPaused || UIApplication.sharedApplication.applicationState != UIApplicationStateActive || !window.isKeyWindow || [self coveringController] || !self.adSlot.superview) return NO;
    if (self.navigationController && self.navigationController.topViewController != self) return NO;
    CGRect viewport = UIEdgeInsetsInsetRect(self.scrollView.bounds, self.scrollView.adjustedContentInset);
    CGRect slot = [self.adSlot convertRect:self.adSlot.bounds toView:self.scrollView];
    CGRect intersection = CGRectIntersection(viewport, slot);
    if (CGRectIsEmpty(intersection) || intersection.size.width <= 1 || intersection.size.height <= 1) return NO;
    CGRect visible = [self.scrollView convertRect:intersection toView:window];
    CGRect clipped = CGRectIntersection(visible, window.bounds);
    return !CGRectIsEmpty(clipped) && clipped.size.width > 1 && clipped.size.height > 1;
}
/// show 通过本地检查后才挂载，离屏只移走同一容器。
- (void)updateAdVisibility {
    HXDemoAdSession *session = self.session;
    UIView *view = session.adView;
    if (!view || [@[@"待加载", @"加载中", @"关闭中", @"失败", @"已关闭"] containsObject:session.state]) {
        [view removeFromSuperview];
        [self removeDialogAdBackdrop];
        return;
    }
    if (![self slotIsVisible]) {
        [view removeFromSuperview];
        if (![[self coveringController] isKindOfClass:HXDemoDialogViewController.class]) [self removeDialogAdBackdrop];
        return;
    }
    if (!session.displayed) {
        if (!session.ready) { [session close]; return; }
        [session show];
    }
    if (session != self.session || !session.displayed || ![self slotIsVisible]) return;
    BOOL firstAppearance = !self.revealedAd;
    if (firstAppearance) self.adSlot.alpha = 0;
    if (view.superview != self.adSlot) [self.adSlot addSubview:view];
    view.frame = CGRectMake(0, 0, self.adSlot.bounds.size.width, self.adHeight.constant);
    [self removeDialogAdBackdrop];
    if (firstAppearance) {
        self.revealedAd = YES;
        [HXDemoTheme animateView:self.adSlot changes:^{ self.adSlot.alpha = 1; }];
    }
}
/// 滚动只重新检查真实可见区域，不重复请求或绑定。
- (void)scrollViewDidScroll:(UIScrollView *)scrollView { [self updateAdVisibility]; }
/// 即将进入后台就移走广告，回到前台再检查当前位置。
- (void)applicationChanged:(NSNotification *)notification {
    self.applicationPaused = [notification.name isEqualToString:UIApplicationWillResignActiveNotification];
    if (self.applicationPaused) {
        [self.session.adView removeFromSuperview];
        [self removeDialogAdBackdrop];
    }
    else [self scheduleAdUpdate];
}
/// 广告区移除后收藏按钮自然接回正文，不保留空白高度。
- (void)removeSlot {
    [self.session.adView removeFromSuperview];
    [self removeDialogAdBackdrop];
    if (!self.adSlot.superview) return;
    [self updateContent:^{
        [self.contentStack removeArrangedSubview:self.adSlot];
        [self.adSlot removeFromSuperview];
    }];
}
/// 先断开旧回调再关闭，迟到的图片和 SDK 事件不能改新广告。
- (void)cancelAd {
    self.generation++;
    [self removeDialogAdBackdrop];
    HXDemoAdSession *previous = self.session;
    if (previous) [self.lifecycle appendEvent:[NSString stringWithFormat:@"广告 %lu · 主动结束", (unsigned long)self.requestSequence] detail:@"结束当前请求或展示，重新加载或退出详情"];
    self.session = nil;
    previous.onEvent = nil; previous.onChange = nil;
    [previous.adView removeFromSuperview];
    [previous close];
    [self.adSlot.layer removeAllAnimations];
    self.adSlot.alpha = 1;
    self.revealedAd = NO;
    [self removeSlot];
}
/// 手动重试保留正文与收藏状态，只替换广告。
- (void)reloadAd {
    [self cancelAd];
    self.requested = NO;
    [self requestAd];
}
/// 分享、广告参数和生命周期共用自定义菜单。
- (void)openMenu {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *menu = [HXDemoDialogViewController menuWithTitle:@"阅读选项" message:nil actions:@[
        [HXDemoDialogAction actionWithTitle:@"分享文章" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf shareArticle]; }],
        [HXDemoDialogAction actionWithTitle:@"广告模式与代码位" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf chooseAdMode]; }],
        [HXDemoDialogAction actionWithTitle:@"重新请求广告" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf reloadAd]; }],
        [HXDemoDialogAction actionWithTitle:@"查看广告生命周期" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf openLifecycle]; }]
    ]];
    [self presentDialog:menu];
}
/// 模式只决定读取哪个已有代码位，实际渲染由 SDK 决定。
- (void)chooseAdMode {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *menu = [HXDemoDialogViewController menuWithTitle:@"信息流广告模式" message:@"继续使用已有信息流代码位" actions:@[
        [HXDemoDialogAction actionWithTitle:@"自渲染位" style:[self.placementKey isEqualToString:@"nativeCustom"] ? HXDemoDialogActionStylePrimary : HXDemoDialogActionStyleNormal handler:^{ [weakSelf editPlacement:@"nativeCustom" title:@"自渲染位"]; }],
        [HXDemoDialogAction actionWithTitle:@"模板位" style:[self.placementKey isEqualToString:@"native"] ? HXDemoDialogActionStylePrimary : HXDemoDialogActionStyleNormal handler:^{ [weakSelf editPlacement:@"native" title:@"模板位"]; }]
    ]];
    [self presentDialog:menu];
}
/// 校验成功才应用临时代码位，失败保留原配置。
- (void)editPlacement:(NSString *)key title:(NSString *)title {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *editor = [HXDemoDialogViewController inputWithTitle:title message:@"默认读取 Info，修改仅在本次运行有效。" initialValue:[HXDemoConfiguration.sharedConfiguration placementForFormat:key] placeholder:@"广告代码位" confirmTitle:@"应用并加载" validator:^NSString *(NSString *value) {
        return [HXDemoConfiguration isValidIdentifier:value] ? nil : @"代码位仅支持字母、数字、横线和下划线。";
    } onSubmit:^(NSString *value) {
        if (![HXDemoConfiguration.sharedConfiguration setPlacement:value forFormat:key]) {
            [weakSelf presentDialog:[HXDemoDialogViewController messageWithTitle:@"应用失败" message:@"代码位未能应用，请检查输入后重新设置。"]];
            return;
        }
        weakSelf.placementKey = key;
        [weakSelf reloadAd];
    }];
    [self presentDialog:editor];
}
/// 自定义弹窗结束后统一恢复可见性检测。
- (void)presentDialog:(HXDemoDialogViewController *)dialog {
    __weak typeof(self) weakSelf = self;
    dialog.onDismiss = ^{ [weakSelf scheduleAdUpdate]; };
    [dialog presentFrom:self];
}
/// 完整生命周期在独立页面展示，阅读区域不放调试文字。
- (void)openLifecycle {
    HXDemoBaseViewController *page = [HXDemoBaseViewController new];
    page.title = @"详情广告生命周期";
    [page loadViewIfNeeded];
    [self.lifecycle removeFromSuperview];
    [page.contentStack addArrangedSubview:self.lifecycle];
    [self.navigationController pushViewController:page animated:YES];
}
/// 留住已经展示的画面，不给弹窗下面的广告继续播放或响应交互。
- (void)preserveAdBackdropForDialog {
    UIView *view = self.session.adView;
    if (self.dialogAdBackdrop || view.superview != self.adSlot || ![self slotIsVisible]) return;
    UIView *backdrop = [view snapshotViewAfterScreenUpdates:NO];
    if (!backdrop) return;
    backdrop.frame = view.frame;
    backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    backdrop.userInteractionEnabled = NO;
    backdrop.accessibilityElementsHidden = YES;
    self.dialogAdBackdrop = backdrop;
    [self.adSlot addSubview:backdrop];
}
/// 菜单结束、广告更换或页面离开时清理临时画面。
- (void)removeDialogAdBackdrop {
    [self.dialogAdBackdrop removeFromSuperview];
    self.dialogAdBackdrop = nil;
}
/// 本页菜单保留画面，真实广告仍按原流程移走暂停。
- (void)presentViewController:(UIViewController *)controller animated:(BOOL)animated completion:(void (^)(void))completion {
    if ([controller isKindOfClass:HXDemoDialogViewController.class]) [self preserveAdBackdropForDialog];
    else [self removeDialogAdBackdrop];
    [self.session.adView removeFromSuperview];
    if ([controller isKindOfClass:SFSafariViewController.class] && !((SFSafariViewController *)controller).delegate) ((SFSafariViewController *)controller).delegate = self;
    __weak typeof(self) weakSelf = self;
    [super presentViewController:controller animated:animated completion:^{
        // 只接管系统分享与合规浏览器的关闭通知，不改变 SDK 自己的代理。
        if (([controller isKindOfClass:UIActivityViewController.class] || [controller isKindOfClass:SFSafariViewController.class]) && !controller.presentationController.delegate) controller.presentationController.delegate = weakSelf;
        if (completion) completion();
    }];
}
/// 系统分享或合规页面被手势关闭后恢复原广告位置。
- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController { [self scheduleAdUpdate]; }
/// 合规浏览完成后只恢复原会话，不发送广告点击。
- (void)safariViewControllerDidFinish:(SFSafariViewController *)controller {
    __weak typeof(self) weakSelf = self;
    [controller dismissViewControllerAnimated:YES completion:^{ [weakSelf scheduleAdUpdate]; }];
}
/// 离开后不保留广告、滚动代理或通知监听。
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    _session.onEvent = nil; _session.onChange = nil;
    [_session close];
}
@end
