#import "HXDemoBannerViewController.h"
#import "HXDemoBannerCardView.h"
#import "HXDemoAdSession.h"
#import "HXDemoConfiguration.h"
#import "HXDemoFeedItem.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoFeedDetailViewController.h"
#import "HXDemoBaseViewController.h"
#import "HXDemoDialogViewController.h"
#import "HXDemoNavigationController.h"
#import "HXDemoLifecycleView.h"
#import "HXDemoTheme.h"

@interface HXDemoBannerViewController () <UIScrollViewDelegate>
/// 页面纵向滚动，长模板仍能完整浏览。
@property (nonatomic, strong) UIScrollView *pageScroll;
/// 所有页面内容的布局容器。
@property (nonatomic, strong) UIView *canvas;
/// 横向分页区域，不承担 SDK 生命周期。
@property (nonatomic, strong) UIScrollView *pager;
/// 可点击切换的页码圆点。
@property (nonatomic, strong) UIPageControl *pageControl;
/// 明确显示当前位置和总页数。
@property (nonatomic, strong) UILabel *counter;
/// 页面标题和说明。
@property (nonatomic, strong) UILabel *heading;
/// 内容说明不混入广告参数。
@property (nonatomic, strong) UILabel *subtitle;
/// 轮播下方的阅读推荐标题。
@property (nonatomic, strong) UILabel *readingHeading;
/// 三条轮播推广对应的真实本地内容。
@property (nonatomic, copy) NSArray<HXDemoFeedItem *> *featuredItems;
/// 下方两条可阅读的本地内容。
@property (nonatomic, copy) NSArray<HXDemoFeedItem *> *readingItems;
/// 推荐入口的实际控件。
@property (nonatomic, copy) NSArray<UIControl *> *readingRows;
/// 不含首尾衔接副本的稳定标识。
@property (nonatomic, copy) NSArray<NSString *> *identifiers;
/// 首尾只复制普通推广，广告始终只有一个容器。
@property (nonatomic, copy) NSArray<UIView *> *slots;
/// 物理分页与内容标识的映射。
@property (nonatomic, copy) NSArray<NSString *> *slotIDs;
/// 当前逻辑内容标识，插入广告时保持阅读位置。
@property (nonatomic, copy) NSString *currentID;
/// 现有模板位或自渲染位配置键。
@property (nonatomic, copy) NSString *placementKey;
/// 当前独立广告会话。
@property (nonatomic, strong) HXDemoAdSession *session;
/// 每轮广告使用新标识，拒绝旧请求回写。
@property (nonatomic, copy) NSString *adID;
/// 全页共用真实回调时间线。
@property (nonatomic, strong) HXDemoLifecycleView *lifecycle;
/// 三秒推进一次，不持有页面。
@property (nonatomic, strong) NSTimer *timer;
/// 页面出现后才允许挂载广告和轮播。
@property (nonatomic) BOOL active;
/// 将要进入后台时就暂停，不等待系统状态更新。
@property (nonatomic) BOOL applicationPaused;
/// 离开导航栈后禁止再次请求。
@property (nonatomic) BOOL stopped;
/// 避免同一轮回调反复重建分页。
@property (nonatomic) BOOL rebuildScheduled;
/// 滑动结束后再处理增删广告。
@property (nonatomic) BOOL pendingRebuild;
/// 程序翻页动画尚未结束。
@property (nonatomic) BOOL pagingAnimation;
/// 重排时不处理滚动回调。
@property (nonatomic) BOOL arranging;
/// 请求宽度变化后重建广告实例。
@property (nonatomic) CGFloat requestWidth;
/// 当前已经完成排版的分页宽度。
@property (nonatomic) CGFloat layoutWidth;
@end

@implementation HXDemoBannerViewController
/// 普通推广来自现有内容库，默认读取自渲染信息流代码位。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"日常 · 精选";
    self.view.backgroundColor = UIColor.whiteColor;
    self.placementKey = @"nativeCustom";
    NSArray<HXDemoFeedItem *> *items = [HXDemoFeedItem itemsForPage:0 category:@"推荐"];
    self.featuredItems = @[items[0], items[3], items[4]];
    self.readingItems = @[items[1], items[5]];
    self.currentID = self.featuredItems.firstObject.identifier;
    self.lifecycle = [HXDemoLifecycleView new];
    self.navigationItem.rightBarButtonItem = [HXDemoNavigationController itemWithIcon:@"more" accessibilityLabel:@"轮播设置与生命周期" target:self action:@selector(openMenu)];
    [self buildPage];
    [self rebuildPages];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationChanged:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationChanged:) name:UIApplicationWillResignActiveNotification object:nil];
}
/// 横幅、页码和阅读入口形成完整浏览页。
- (void)buildPage {
    self.pageScroll = [UIScrollView new];
    self.pageScroll.alwaysBounceVertical = YES;
    self.pageScroll.delegate = self;
    self.pageScroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.canvas = [UIView new];
    [self.view addSubview:self.pageScroll];
    [self.pageScroll addSubview:self.canvas];
    self.heading = [HXDemoTheme label:@"把日子过得有意思" size:28 weight:UIFontWeightBold];
    self.subtitle = [HXDemoTheme label:@"咖啡、散步和一本好书，留一点时间给自己。" size:14 weight:UIFontWeightRegular];
    self.subtitle.textColor = HXDemoTheme.secondaryTextColor;
    self.pager = [UIScrollView new];
    self.pager.pagingEnabled = YES;
    self.pager.showsHorizontalScrollIndicator = NO;
    self.pager.alwaysBounceVertical = NO;
    self.pager.delegate = self;
    self.pager.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.pageControl = [UIPageControl new];
    self.pageControl.currentPageIndicatorTintColor = HXDemoTheme.accentColor;
    self.pageControl.pageIndicatorTintColor = [UIColor colorWithWhite:0.85 alpha:1];
    [self.pageControl addTarget:self action:@selector(selectPage:) forControlEvents:UIControlEventValueChanged];
    self.counter = [HXDemoTheme label:@"" size:12 weight:UIFontWeightMedium];
    self.counter.textColor = HXDemoTheme.secondaryTextColor;
    self.counter.textAlignment = NSTextAlignmentRight;
    self.readingHeading = [HXDemoTheme label:@"接着读" size:21 weight:UIFontWeightSemibold];
    for (UIView *view in @[self.heading, self.subtitle, self.pager, self.pageControl, self.counter, self.readingHeading]) [self.canvas addSubview:view];
    self.readingRows = @[];
    for (NSUInteger index = 0; index < self.readingItems.count; index++) {
        UIControl *row = [self readingRow:self.readingItems[index] index:index];
        [self.canvas addSubview:row];
        self.readingRows = [self.readingRows arrayByAddingObject:row];
    }
}
/// 阅读入口使用原内容封面，点击进入完整文章。
- (UIControl *)readingRow:(HXDemoFeedItem *)item index:(NSUInteger)index {
    UIControl *row = [UIControl new];
    row.tag = index;
    row.backgroundColor = HXDemoTheme.surfaceColor;
    row.layer.cornerRadius = 14;
    [row addTarget:self action:@selector(openReading:) forControlEvents:UIControlEventTouchUpInside];
    [row addTarget:self action:@selector(pressReading:) forControlEvents:UIControlEventTouchDown];
    [row addTarget:self action:@selector(releaseReading:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    UIImageView *image = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork coverNamed:item.artworkName]];
    image.contentMode = UIViewContentModeScaleAspectFill;
    image.clipsToBounds = YES;
    image.layer.cornerRadius = 10;
    UILabel *title = [HXDemoTheme label:item.title size:15 weight:UIFontWeightSemibold];
    title.numberOfLines = 2;
    UILabel *author = [HXDemoTheme label:item.author size:12 weight:UIFontWeightRegular];
    author.textColor = HXDemoTheme.secondaryTextColor;
    for (UIView *view in @[image, title, author]) { view.userInteractionEnabled = NO; [row addSubview:view]; }
    row.isAccessibilityElement = YES;
    row.accessibilityLabel = item.title;
    row.accessibilityTraits = UIAccessibilityTraitButton;
    return row;
}
/// 请求与轮播都等页面完整出现。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.active = YES;
    if (self.requestWidth > 0 && fabs(self.requestWidth - self.layoutWidth) > 0.5) { [self cancelAd]; self.requestWidth = 0; [self scheduleRebuild]; }
    if (!self.session && self.requestWidth <= 0) [self requestAd];
    [self mountVisibleAd];
    if (self.pendingRebuild) [self scheduleRebuild];
    [self updateTimer];
}
/// 推入详情或弹出全屏落地页时立即暂停。
- (void)viewWillDisappear:(BOOL)animated {
    self.active = NO;
    [self stopTimer];
    [self settlePaging];
    [self.session.adView removeFromSuperview];
    [super viewWillDisappear:animated];
}
/// 真正退出页面才销毁广告，从文章返回时沿用会话。
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (!self.navigationController || ![self.navigationController.viewControllers containsObject:self]) {
        self.stopped = YES;
        [self cancelAd];
    }
}
/// 旋转保持当前内容，广告按新的真实宽度重新请求。
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = MAX(1, self.view.bounds.size.width - 40);
    BOOL firstLayout = self.layoutWidth <= 0;
    BOOL resized = self.layoutWidth > 0 && fabs(self.layoutWidth - width) > 0.5;
    if (resized) [self settlePaging];
    self.layoutWidth = width;
    [self layoutPage];
    if (firstLayout || resized) {
        [self moveToCurrentPage];
        [self layoutPage];
        if (resized && self.active) { [self cancelAd]; [self requestAd]; [self scheduleRebuild]; }
    }
}
/// 普通内容首尾各加一份，循环切换时不复制广告对象。
- (void)rebuildPages {
    if (self.stopped) return;
    self.arranging = YES;
    NSArray *ids = [self.featuredItems valueForKey:@"identifier"];
    if (self.session.adView && ![@[@"关闭中", @"失败", @"已关闭", @"加载中"] containsObject:self.session.state]) {
        ids = [@[ids.firstObject, self.adID] arrayByAddingObjectsFromArray:[ids subarrayWithRange:NSMakeRange(1, ids.count - 1)]];
    }
    self.identifiers = ids;
    if (![ids containsObject:self.currentID]) self.currentID = ids.firstObject;
    for (UIView *slot in self.slots) [slot removeFromSuperview];
    self.slotIDs = [@[[ids lastObject]] arrayByAddingObjectsFromArray:[ids arrayByAddingObject:ids.firstObject]];
    self.slots = @[];
    for (NSString *identifier in self.slotIDs) {
        UIView *slot = [UIView new];
        if (![identifier isEqualToString:self.adID]) {
            HXDemoFeedItem *item = [self itemForIdentifier:identifier];
            HXDemoBannerCardView *card = [[HXDemoBannerCardView alloc] initWithItem:item];
            __weak typeof(self) weakSelf = self;
            // 普通推广只打开自己的文章，不经过广告会话。
            card.onOpen = ^{ [weakSelf openItem:item]; };
            [slot addSubview:card];
        }
        [self.pager addSubview:slot];
        self.slots = [self.slots arrayByAddingObject:slot];
    }
    self.arranging = NO;
    [self moveToCurrentPage];
    [self layoutPage];
    [self updatePageIndicator];
    [self mountVisibleAd];
    [self updateTimer];
}
/// 异步回调只安排一次重排，手势期间先记下更新。
- (void)scheduleRebuild {
    if (self.rebuildScheduled || self.stopped) return;
    self.rebuildScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.rebuildScheduled = NO;
        if (self.pager.dragging || self.pager.decelerating || self.pagingAnimation) { self.pendingRebuild = YES; return; }
        self.pendingRebuild = NO;
        [self rebuildPages];
    });
}
/// 真实模板高度独立于宿主 frame，自渲染按自己的完整布局测量。
- (CGFloat)heightForSlot:(NSUInteger)index {
    if ([self.slotIDs[index] isEqualToString:self.adID]) {
        UIView *view = self.session.adView;
        if ([view conformsToProtocol:@protocol(HXDemoNativeCreative)]) return [(id<HXDemoNativeCreative>)view preferredHeightForWidth:self.layoutWidth];
        return self.session.recommendedHeight > 0 ? self.session.recommendedHeight : MAX(1, view.bounds.size.height);
    }
    HXDemoBannerCardView *card = (HXDemoBannerCardView *)self.slots[index].subviews.firstObject;
    return [card preferredHeightForWidth:self.layoutWidth];
}
/// 页面可纵向滚动；横向过渡时使用两页较高值，避免裁切模板。
- (void)layoutPage {
    if (!self.slots.count || self.layoutWidth <= 0) return;
    self.arranging = YES;
    CGFloat width = self.layoutWidth;
    UIEdgeInsets safe = self.view.safeAreaInsets;
    self.pageScroll.frame = CGRectMake(0, safe.top, self.view.bounds.size.width, MAX(1, self.view.bounds.size.height - safe.top - safe.bottom));
    CGFloat headingHeight = [self.heading sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
    self.heading.frame = CGRectMake(20, 20, width, headingHeight);
    CGFloat subHeight = [self.subtitle sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
    self.subtitle.frame = CGRectMake(20, CGRectGetMaxY(self.heading.frame) + 10, width, subHeight);
    CGFloat position = MAX(0, MIN(self.slots.count - 1, self.pager.contentOffset.x / width));
    NSUInteger left = (NSUInteger)floor(position), right = (NSUInteger)ceil(position);
    CGFloat height = MAX([self heightForSlot:left], [self heightForSlot:right]);
    self.pager.frame = CGRectMake(20, CGRectGetMaxY(self.subtitle.frame) + 24, width, height);
    self.pager.contentSize = CGSizeMake(width * self.slots.count, height);
    for (NSUInteger index = 0; index < self.slots.count; index++) {
        CGFloat slotHeight = [self heightForSlot:index];
        UIView *slot = self.slots[index];
        slot.frame = CGRectMake(width * index, 0, width, slotHeight);
        UIView *content = slot.subviews.firstObject;
        if (content) content.frame = CGRectMake(0, 0, width, slotHeight);
    }
    CGFloat y = CGRectGetMaxY(self.pager.frame) + 10;
    self.pageControl.frame = CGRectMake(20, y, width, 32);
    self.counter.frame = CGRectMake(20 + width - 56, y, 56, 32);
    self.readingHeading.frame = CGRectMake(20, y + 54, width, 28);
    y = CGRectGetMaxY(self.readingHeading.frame) + 16;
    for (UIControl *row in self.readingRows) {
        row.frame = CGRectMake(20, y, width, 108);
        row.subviews[0].frame = CGRectMake(10, 10, 88, 88);
        row.subviews[1].frame = CGRectMake(112, 14, MAX(1, width - 126), 48);
        row.subviews[2].frame = CGRectMake(112, 74, MAX(1, width - 126), 18);
        y += 120;
    }
    self.canvas.frame = CGRectMake(0, 0, self.view.bounds.size.width, y + 20);
    self.pageScroll.contentSize = self.canvas.bounds.size;
    self.arranging = NO;
}
/// 重排只保持稳定标识，不把新广告强行切到眼前。
- (void)moveToCurrentPage {
    NSUInteger index = [self.identifiers indexOfObject:self.currentID];
    if (index == NSNotFound || self.layoutWidth <= 0) return;
    self.arranging = YES;
    self.pager.contentOffset = CGPointMake((index + 1) * self.layoutWidth, 0);
    self.arranging = NO;
}
/// 所有广告请求复用现有信息流参数，不增加广告产品。
- (void)requestAd {
    if (self.stopped || !self.active || self.session || self.layoutWidth <= 0) return;
    self.requestWidth = self.layoutWidth;
    HXDemoConfiguration *config = HXDemoConfiguration.sharedConfiguration;
    NSString *placement = [config placementForFormat:self.placementKey];
    if (!config.ready || !placement.length) {
        [self.lifecycle appendEvent:@"广告暂未请求" detail:config.ready ? @"可在轮播设置中填写信息流代码位" : config.initializationStatus];
        return;
    }
    self.adID = NSUUID.UUID.UUIDString;
    NSString *identifier = self.adID;
    self.session = [[HXDemoAdSession alloc] initWithFormat:@"native" placement:placement presenter:self size:CGSizeMake(self.layoutWidth, 0)];
    __weak typeof(self) weakSelf = self;
    // 工厂只用于 SDK 返回的自渲染分支，模板仍由 SDK 原样展示。
    self.session.nativeCreativeFactory = ^UIView<HXDemoNativeCreative> *(HXNativeAdRenderData *data, CGFloat width, UIView *video, UIViewController *presenter) {
        return [[HXDemoBannerCardView alloc] initWithAdData:data width:width videoView:video presenter:presenter];
    };
    // 只有当前实例的真实回调能写入时间线。
    self.session.onEvent = ^(NSString *event, NSString *detail) {
        if ([weakSelf.adID isEqualToString:identifier]) [weakSelf.lifecycle appendEvent:event detail:detail];
    };
    // 生命周期回调不直接改动正在滑动的分页结构。
    self.session.onChange = ^{ if ([weakSelf.adID isEqualToString:identifier]) [weakSelf adChanged]; };
    [self.session load];
}
/// 成功只插入一次，失败或关闭移除后继续普通推广轮播。
- (void)adChanged {
    if ([@[@"失败", @"已关闭"] containsObject:self.session.state]) {
        self.session.onEvent = nil; self.session.onChange = nil;
        self.session = nil;
        [self scheduleRebuild];
    } else if ([self.session.state isEqualToString:@"已就绪"] && ![self.identifiers containsObject:self.adID]) [self scheduleRebuild];
    else if (self.session.adView) { [self layoutPage]; [self mountVisibleAd]; [self updateTimer]; }
}
/// 页面及横幅都在可见范围内，才允许轮播或展示。
- (BOOL)canShowBanner {
    if (!self.active || self.stopped || self.applicationPaused || UIApplication.sharedApplication.applicationState != UIApplicationStateActive || !self.view.window || self.presentedViewController) return NO;
    if (self.navigationController && self.navigationController.topViewController != self) return NO;
    CGRect visible = [self.pager convertRect:self.pager.bounds toView:self.view.window];
    CGRect viewport = [self.pageScroll convertRect:self.pageScroll.bounds toView:self.view.window];
    CGRect intersection = CGRectIntersection(visible, viewport);
    return !CGRectIsEmpty(intersection) && intersection.size.height >= MIN(visible.size.height, viewport.size.height) * 0.5;
}
/// 先检查有效期并通过 show，再挂载同一容器；重入不重复 show。
- (void)mountVisibleAd {
    HXDemoAdSession *session = self.session;
    if (!session.adView) return;
    if (![self canShowBanner]) { [session.adView removeFromSuperview]; return; }
    NSUInteger index = [self.slotIDs indexOfObject:self.adID];
    if (index == NSNotFound) return;
    UIView *slot = self.slots[index];
    if (!CGRectIntersectsRect(slot.frame, self.pager.bounds)) { [session.adView removeFromSuperview]; return; }
    if (!session.displayed) {
        if (!session.ready) { [session close]; return; }
        [session show];
    }
    if (session != self.session || !session.displayed || [@[@"关闭中", @"失败", @"已关闭"] containsObject:session.state]) return;
    if (session.adView.superview != slot) [slot addSubview:session.adView];
    session.adView.frame = CGRectMake(0, 0, self.layoutWidth, [self heightForSlot:index]);
}
/// 刷新或退出时先断开回调，再结束旧实例。
- (void)cancelAd {
    HXDemoAdSession *previous = self.session;
    self.session = nil;
    previous.onEvent = nil; previous.onChange = nil;
    [previous.adView removeFromSuperview];
    [previous close];
}
/// 前后台切换只影响轮播，广告监测仍由 SDK 自行维护。
- (void)applicationChanged:(NSNotification *)notification {
    self.applicationPaused = [notification.name isEqualToString:UIApplicationWillResignActiveNotification];
    if (self.applicationPaused) { [self stopTimer]; [self settlePaging]; [self.session.adView removeFromSuperview]; }
    else { if (self.pendingRebuild) [self scheduleRebuild]; [self mountVisibleAd]; [self updateTimer]; }
}
/// 中断转场时就近停靠，避免丢失系统结束回调后轮播永久暂停。
- (void)settlePaging {
    self.pagingAnimation = NO;
    if (!self.slotIDs.count || self.layoutWidth <= 0) return;
    NSUInteger slot = MIN(self.slotIDs.count - 1, (NSUInteger)MAX(0, llround(self.pager.contentOffset.x / self.layoutWidth)));
    self.currentID = self.slotIDs[slot];
    self.arranging = YES;
    [self.pager setContentOffset:CGPointMake(slot * self.layoutWidth, 0) animated:NO];
    self.arranging = NO;
    [self moveToCurrentPage];
    [self layoutPage];
    [self updatePageIndicator];
}
/// 计时使用弱引用，页面销毁后不会被保活。
- (void)updateTimer {
    if (![self canShowBanner] || self.pager.dragging || self.pager.decelerating || self.pageScroll.dragging || self.pageScroll.decelerating || self.pagingAnimation) { [self stopTimer]; return; }
    if (self.timer || self.identifiers.count < 2) return;
    __weak typeof(self) weakSelf = self;
    self.timer = [NSTimer scheduledTimerWithTimeInterval:3 repeats:YES block:^(NSTimer *timer) { [weakSelf advanceAutomatically]; }];
}
/// 弹窗期间不翻页；关闭后下一次计时继续检查可见性。
- (void)advanceAutomatically {
    if (![self canShowBanner] || self.pager.dragging || self.pager.decelerating || self.pageScroll.dragging || self.pageScroll.decelerating || self.pagingAnimation) return;
    NSUInteger slot = (NSUInteger)llround(self.pager.contentOffset.x / self.layoutWidth);
    [self scrollToSlot:MIN(slot + 1, self.slots.count - 1)];
}
/// 手动和自动翻页使用同一段系统分页动画。
- (void)scrollToSlot:(NSUInteger)slot {
    if (self.layoutWidth <= 0 || slot >= self.slots.count) return;
    if (fabs(slot * self.layoutWidth - self.pager.contentOffset.x) < 0.5) { [self finishScrolling:self.pager]; return; }
    [self stopTimer];
    self.pagingAnimation = YES;
    [self.pager setContentOffset:CGPointMake(slot * self.layoutWidth, 0) animated:YES];
}
/// 每次手动选页后重新计算三秒间隔。
- (void)selectPage:(UIPageControl *)control { [self scrollToSlot:(NSUInteger)control.currentPage + 1]; }
/// 手势开始即停止自动推进。
- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView { self.pagingAnimation = NO; [self stopTimer]; }
/// 拖动过程中只更新尺寸与实际可见广告，不模拟曝光。
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (self.arranging) return;
    if (scrollView == self.pager) [self layoutPage];
    [self mountVisibleAd];
}
/// 没有减速阶段时立即完成本次手势。
- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate { if (!decelerate) [self finishScrolling:scrollView]; }
/// 减速结束后恢复当前页的独立计时。
- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView { [self finishScrolling:scrollView]; }
/// 程序翻页结束后才继续自动轮播。
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)scrollView { [self finishScrolling:scrollView]; }
/// 首尾副本静默回到同内容原页，视觉与点击都保持连续。
- (void)finishScrolling:(UIScrollView *)scrollView {
    self.pagingAnimation = NO;
    if (scrollView == self.pager && self.layoutWidth > 0) {
        NSUInteger slot = MIN(self.slotIDs.count - 1, (NSUInteger)MAX(0, llround(self.pager.contentOffset.x / self.layoutWidth)));
        self.currentID = self.slotIDs[slot];
        [self moveToCurrentPage];
        [self layoutPage];
        [self updatePageIndicator];
    }
    if (self.pendingRebuild) [self scheduleRebuild];
    [self mountVisibleAd];
    [self updateTimer];
}
/// 页码反映真实内容数量，不计首尾衔接副本。
- (void)updatePageIndicator {
    NSUInteger index = [self.identifiers indexOfObject:self.currentID];
    self.pageControl.numberOfPages = self.identifiers.count;
    self.pageControl.currentPage = index == NSNotFound ? 0 : index;
    self.counter.text = [NSString stringWithFormat:@"%lu / %lu", (unsigned long)self.pageControl.currentPage + 1, (unsigned long)self.identifiers.count];
}
/// 暂停释放系统计时器，恢复时重新计满三秒。
- (void)stopTimer { [self.timer invalidate]; self.timer = nil; }
/// 以稳定标识找到普通内容，不依赖广告插入后的下标。
- (HXDemoFeedItem *)itemForIdentifier:(NSString *)identifier {
    for (HXDemoFeedItem *item in self.featuredItems) if ([item.identifier isEqualToString:identifier]) return item;
    return self.featuredItems.firstObject;
}
/// 阅读入口按压使用页面共用过渡。
- (void)pressReading:(UIControl *)sender { [HXDemoTheme animateView:sender changes:^{ sender.alpha = 0.65; }]; }
/// 抬手后恢复入口外观。
- (void)releaseReading:(UIControl *)sender { [HXDemoTheme animateView:sender changes:^{ sender.alpha = 1; }]; }
/// 下方推荐进入对应的普通文章。
- (void)openReading:(UIControl *)sender { if (sender.tag < self.readingItems.count) [self openItem:self.readingItems[sender.tag]]; }
/// 收藏使用现有内容流的存储键，返回后保持用户选择。
- (void)openItem:(HXDemoFeedItem *)item {
    if (!self.active || self.presentedViewController) return;
    [self stopTimer];
    NSString *key = @"HXDemo.feed.saved";
    NSSet *saved = [NSSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:key] ?: @[]];
    HXDemoFeedDetailViewController *detail = [[HXDemoFeedDetailViewController alloc] initWithItem:item saved:[saved containsObject:item.identifier] placementKey:self.placementKey];
    // 回调读取最新集合，不覆盖其他页面刚保存的状态。
    detail.onSaveChange = ^(BOOL selected) {
        NSMutableSet *next = [NSMutableSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:key] ?: @[]];
        if (selected) [next addObject:item.identifier]; else [next removeObject:item.identifier];
        [NSUserDefaults.standardUserDefaults setObject:next.allObjects forKey:key];
    };
    [self.navigationController pushViewController:detail animated:YES];
}
/// 场景参数收在自定义菜单，浏览区只呈现内容。
- (void)openMenu {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *menu = [HXDemoDialogViewController menuWithTitle:@"轮播设置" message:@"普通推荐与真实信息流广告混排" actions:@[
        [HXDemoDialogAction actionWithTitle:@"广告模式与代码位" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf chooseMode]; }],
        [HXDemoDialogAction actionWithTitle:@"重新请求广告" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf reloadAd]; }],
        [HXDemoDialogAction actionWithTitle:@"查看广告生命周期" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf openLifecycle]; }]
    ]];
    [self presentDialog:menu];
}
/// 两种模式使用原有配置，实际渲染分支以 SDK 为准。
- (void)chooseMode {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *menu = [HXDemoDialogViewController menuWithTitle:@"信息流广告模式" message:@"保留 SDK 返回的真实渲染方式" actions:@[
        [HXDemoDialogAction actionWithTitle:@"自渲染位" style:[self.placementKey isEqualToString:@"nativeCustom"] ? HXDemoDialogActionStylePrimary : HXDemoDialogActionStyleNormal handler:^{ [weakSelf editPlacement:@"nativeCustom" title:@"自渲染位"]; }],
        [HXDemoDialogAction actionWithTitle:@"模板位" style:[self.placementKey isEqualToString:@"native"] ? HXDemoDialogActionStylePrimary : HXDemoDialogActionStyleNormal handler:^{ [weakSelf editPlacement:@"native" title:@"模板位"]; }]
    ]];
    [self presentDialog:menu];
}
/// 输入校验通过后才更新共享覆盖值并重载。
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
/// 所有自定义弹窗打开时暂停，取消或确认完成后重新检查可见性。
- (void)presentDialog:(HXDemoDialogViewController *)dialog {
    [self stopTimer];
    [self settlePaging];
    [self.session.adView removeFromSuperview];
    __weak typeof(self) weakSelf = self;
    dialog.onDismiss = ^{ [weakSelf mountVisibleAd]; [weakSelf updateTimer]; };
    [dialog presentFrom:self];
}
/// 重新请求只替换广告，普通推广和当前阅读位置保留。
- (void)reloadAd { [self cancelAd]; [self requestAd]; [self scheduleRebuild]; }
/// 独立日志页持续接收当前会话的真实 SDK 回调。
- (void)openLifecycle {
    HXDemoBaseViewController *page = [HXDemoBaseViewController new];
    page.title = @"横幅广告生命周期";
    [page loadViewIfNeeded];
    [self.lifecycle removeFromSuperview];
    [page.contentStack addArrangedSubview:self.lifecycle];
    [self.navigationController pushViewController:page animated:YES];
}
/// 清理监听与计时器，不保留广告回调闭包。
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_timer invalidate];
    _session.onEvent = nil; _session.onChange = nil;
    [_session close];
}
@end
