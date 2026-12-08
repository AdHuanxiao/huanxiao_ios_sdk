#import "HXDemoFeedViewController.h"
#import "HXDemoFeedLayout.h"
#import "HXDemoFeedCell.h"
#import "HXDemoFeedCardView.h"
#import "HXDemoFeedItem.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoFeedDetailViewController.h"
#import "HXDemoAdSession.h"
#import "HXDemoConfiguration.h"
#import "HXDemoLifecycleView.h"
#import "HXDemoBaseViewController.h"
#import "HXDemoFeedPlaceholderView.h"
#import "HXDemoFeedLoadFooter.h"
#import "HXDemoDialogViewController.h"
#import "HXDemoNavigationController.h"
#import <float.h>

/// 修改字典副本，回调始终读取当前快照。
static NSDictionary *HXFeedDictionaryBySetting(NSDictionary *source, NSString *key, id value) {
    NSMutableDictionary *next = [source mutableCopy];
    if (value) next[key] = value; else [next removeObjectForKey:key];
    return [next copy];
}

@interface HXDemoFeedViewController () <UICollectionViewDelegate, HXDemoFeedLayoutDelegate>
/// 两种场景只改变列数和卡片版式。
@property (nonatomic) BOOL waterfall;
/// 当前使用的既有信息流配置键。
@property (nonatomic, copy) NSString *placementKey;
/// 当前内容分类。
@property (nonatomic, copy) NSString *category;
/// 是否只浏览已收藏内容。
@property (nonatomic) BOOL savedOnly;
/// 横向分类栏。
@property (nonatomic, strong) UIStackView *categoryStack;
/// 可复用的内容列表。
@property (nonatomic, strong) UICollectionView *collectionView;
/// 单列与双列的统一布局。
@property (nonatomic, strong) HXDemoFeedLayout *feedLayout;
/// 以稳定标识驱动增删，避免异步回调使用旧下标。
@property (nonatomic, strong) UICollectionViewDiffableDataSource<NSString *, NSString *> *dataSource;
/// 下拉刷新控件。
@property (nonatomic, strong) UIRefreshControl *refreshControl;
/// 分页提示与手动加载入口。
@property (nonatomic, strong) HXDemoFeedLoadFooter *footer;
/// 当前分类或收藏为空时的内容提示。
@property (nonatomic, strong) UILabel *emptyLabel;
/// 收藏只按已保存的内容分页。
@property (nonatomic, copy) NSArray<HXDemoFeedItem *> *savedPool;
/// 顶部刷新和底部追加共用页码，不重复交付内容。
@property (nonatomic) NSUInteger nextPage;
/// 普通内容持续生成，收藏加载完毕后结束。
@property (nonatomic) BOOL hasMore;
/// 筛选或退出后丢弃旧批次的延迟结果。
@property (nonatomic) NSUInteger contentGeneration;
/// 当前十张占位卡的稳定标识。
@property (nonatomic, copy) NSArray<NSString *> *placeholderIDs;
/// 加载结束立即释放占位视图。
@property (nonatomic, copy) NSDictionary<NSString *, HXDemoFeedPlaceholderView *> *placeholders;
/// 新内容首次可见时依次入场，不因复用重播。
@property (nonatomic, copy) NSDictionary<NSString *, NSNumber *> *entranceOrder;
/// 普通卡片高度缓存，长期浏览时不反复创建离屏视图。
@property (nonatomic, copy) NSDictionary<NSString *, NSNumber *> *cardHeights;
/// 高度缓存对应的列宽。
@property (nonatomic) CGFloat measuredCardWidth;
/// 防止分页滚动回调重入。
@property (nonatomic) BOOL loadingMore;
/// 当前排布的内容和广告标识。
@property (nonatomic, copy) NSArray<NSString *> *orderedIDs;
/// 已交付的普通内容。
@property (nonatomic, copy) NSDictionary<NSString *, HXDemoFeedItem *> *items;
/// 普通内容卡片缓存，避免滚动时重绘封面和图标。
@property (nonatomic, copy) NSDictionary<NSString *, HXDemoFeedCardView *> *cards;
/// 每条广告单独持有会话，滚动复用不会重新请求。
@property (nonatomic, copy) NSDictionary<NSString *, HXDemoAdSession *> *ads;
/// 日志中的短编号，与各个独立会话对应。
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *adLabels;
/// 尚未展示广告的内容插入锚点。
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *adAnchors;
/// 模板高度变化时才刷新布局。
@property (nonatomic, copy) NSDictionary<NSString *, NSNumber *> *adHeights;
/// 当前用户喜欢的普通内容标识。
@property (nonatomic, copy) NSSet<NSString *> *likedIDs;
/// 当前用户收藏的普通内容标识。
@property (nonatomic, copy) NSSet<NSString *> *savedIDs;
/// 刷新后使旧请求和异步闭包失效。
@property (nonatomic) NSUInteger generation;
/// 当前广告的请求列宽。
@property (nonatomic) CGFloat requestWidth;
/// 首次进入后才请求广告。
@property (nonatomic) BOOL started;
/// 离开导航栈后不再接收异步更新。
@property (nonatomic) BOOL stopped;
/// 合并同一轮主线程中的多次列表更新。
@property (nonatomic) BOOL updateScheduled;
/// 快照串行提交，避免加载和广告回调同时更新。
@property (nonatomic) BOOL applyingSnapshot;
/// 动画期间的变化合并到下一次快照。
@property (nonatomic) BOOL snapshotDirty;
/// 回收离屏广告时保持当前文章在屏幕上的位置。
@property (nonatomic, copy) NSString *viewportAnchor;
/// 锚点顶部相对可视区域的距离。
@property (nonatomic) CGFloat viewportAnchorOffset;
/// 真实 SDK 生命周期记录，按广告编号区分。
@property (nonatomic, strong) HXDemoLifecycleView *lifecycle;
/// 每个页面内的广告编号。
@property (nonatomic) NSUInteger adSequence;
@end

@implementation HXDemoFeedViewController
/// 默认展示自渲染位，设置中可切换到模板位。
- (instancetype)initWithWaterfall:(BOOL)waterfall {
    self = [super init];
    if (!self) return nil;
    _waterfall = waterfall;
    _placementKey = @"nativeCustom";
    _category = @"推荐";
    _orderedIDs = @[]; _items = @{}; _cards = @{}; _ads = @{}; _adLabels = @{}; _adAnchors = @{}; _adHeights = @{};
    _placeholderIDs = @[]; _placeholders = @{}; _entranceOrder = @{}; _cardHeights = @{}; _savedPool = @[]; _hasMore = YES;
    _likedIDs = [NSSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:@"HXDemo.feed.likes"] ?: @[]];
    _savedIDs = [NSSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:@"HXDemo.feed.saved"] ?: @[]];
    return self;
}
/// 浏览页保持商业内容流结构，接入参数收在导航菜单中。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.waterfall ? @"日常 · 发现" : @"日常 · 关注";
    self.view.backgroundColor = UIColor.whiteColor;
    self.view.tintColor = HXDemoTheme.accentColor;
    self.navigationItem.rightBarButtonItem = [HXDemoNavigationController itemWithIcon:@"more" accessibilityLabel:@"浏览选项" target:self action:@selector(openMenu)];
    self.lifecycle = [HXDemoLifecycleView new];
    [self buildFeed];
    [self buildCategories];
    [self rebuildContent];
}
/// 集合视图只承载卡片，SDK 组件的状态由各自会话维护。
- (void)buildFeed {
    self.feedLayout = [[HXDemoFeedLayout alloc] initWithWaterfall:self.waterfall];
    self.feedLayout.sizingDelegate = self;
    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:self.feedLayout];
    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    self.collectionView.backgroundColor = [UIColor colorWithRed:0.965 green:0.970 blue:0.980 alpha:1];
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:HXDemoFeedCell.class forCellWithReuseIdentifier:@"content"];
    self.refreshControl = [UIRefreshControl new];
    self.refreshControl.tintColor = HXDemoTheme.accentColor;
    [self.refreshControl addTarget:self action:@selector(refreshContent) forControlEvents:UIControlEventValueChanged];
    self.collectionView.refreshControl = self.refreshControl;
    self.footer = [HXDemoFeedLoadFooter new];
    [self.footer addTarget:self action:@selector(loadNextPage) forControlEvents:UIControlEventTouchUpInside];
    [self.collectionView addSubview:self.footer];
    self.emptyLabel = [HXDemoTheme label:@"" size:15 weight:UIFontWeightRegular];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.textColor = HXDemoTheme.secondaryTextColor;
    self.collectionView.backgroundView = self.emptyLabel;
    [self.view addSubview:self.collectionView];
    __weak typeof(self) weakSelf = self;
    // cell 只按标识取当前卡片，不捕获旧 indexPath。
    self.dataSource = [[UICollectionViewDiffableDataSource alloc] initWithCollectionView:self.collectionView cellProvider:^UICollectionViewCell *(UICollectionView *collection, NSIndexPath *path, NSString *identifier) {
        HXDemoFeedCell *cell = [collection dequeueReusableCellWithReuseIdentifier:@"content" forIndexPath:path];
        // 广告在 willDisplay 中先校验有效期，再进入窗口。
        UIView *content = weakSelf.ads[identifier] ? nil : [weakSelf viewForIdentifier:identifier];
        if (content) [cell displayView:content]; else [cell detachContent];
        return cell;
    }];
}
/// 分类紧接导航栏，内容区不再保留搜索栏占位。
- (void)buildCategories {
    UIScrollView *categories = [UIScrollView new];
    categories.translatesAutoresizingMaskIntoConstraints = NO;
    categories.showsHorizontalScrollIndicator = NO;
    self.categoryStack = [UIStackView new];
    self.categoryStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.categoryStack.spacing = 8;
    [categories addSubview:self.categoryStack];
    for (NSString *category in HXDemoFeedItem.categories) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        [button setTitle:category forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        button.contentEdgeInsets = UIEdgeInsetsMake(8, 15, 8, 15);
        button.layer.cornerRadius = 16;
        [button addTarget:self action:@selector(selectCategory:) forControlEvents:UIControlEventTouchUpInside];
        [self.categoryStack addArrangedSubview:button];
    }
    [self.view addSubview:categories];
    [NSLayoutConstraint activateConstraints:@[
        [categories.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [categories.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [categories.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [categories.heightAnchor constraintEqualToConstant:48],
        [self.categoryStack.leadingAnchor constraintEqualToAnchor:categories.contentLayoutGuide.leadingAnchor constant:16],
        [self.categoryStack.trailingAnchor constraintEqualToAnchor:categories.contentLayoutGuide.trailingAnchor constant:-16],
        [self.categoryStack.topAnchor constraintEqualToAnchor:categories.contentLayoutGuide.topAnchor constant:4],
        [self.categoryStack.bottomAnchor constraintEqualToAnchor:categories.contentLayoutGuide.bottomAnchor constant:-8],
        [self.categoryStack.heightAnchor constraintEqualToConstant:36],
        [self.collectionView.topAnchor constraintEqualToAnchor:categories.bottomAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    [self updateCategories];
}
/// 首屏尺寸稳定后请求广告；从详情返回时继续当前会话。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.started) { self.started = YES; self.requestWidth = self.feedLayout.cardWidth; [self requestAdsForVisibleContent]; }
    [self displayVisibleAds];
}
/// 页面离开可见区域时拆下广告，暂时保留会话。
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self detachVisibleAds];
}
/// 真正离开导航栈后结束所有请求。
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (!self.navigationController || ![self.navigationController.viewControllers containsObject:self]) {
        self.stopped = YES;
        self.contentGeneration++;
        [self cancelAds];
    }
}
/// 旋转后重新按列宽请求广告，普通内容与阅读位置仍保留。
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self placeFooter];
    CGFloat width = self.feedLayout.cardWidth;
    if (!self.started || width <= 1 || fabs(width - self.requestWidth) <= 0.5) return;
    self.requestWidth = width;
    self.cardHeights = @{};
    [self cancelAds];
    [self scheduleSnapshot];
    __weak typeof(self) weakSelf = self;
    // 离开布局回调后创建 SDK 对象，避免布局重入。
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf requestAdsForVisibleContent]; });
}
/// 记录广告关闭原因，断开所有旧请求回调后再释放。
- (void)cancelAds {
    self.generation++;
    NSDictionary *previous = self.ads;
    self.orderedIDs = [self.orderedIDs filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *identifier, NSDictionary *bindings) { return previous[identifier] == nil; }]];
    self.ads = @{}; self.adAnchors = @{}; self.adHeights = @{};
    for (NSString *identifier in previous) {
        HXDemoAdSession *session = previous[identifier];
        [self.lifecycle appendEvent:[NSString stringWithFormat:@"%@ · 请求关闭", self.adLabels[identifier]] detail:@"当前浏览批次结束，停止请求并释放素材"];
        session.onChange = nil; session.onEvent = nil;
        [session close];
    }
    self.adLabels = @{};
}
/// 每次筛选构造新数据快照，旧广告回调不能写回新列表。
- (void)rebuildContent {
    [self cancelAds];
    self.contentGeneration++;
    self.loadingMore = NO; self.hasMore = YES; self.nextPage = 0;
    self.viewportAnchor = nil;
    self.title = self.savedOnly ? @"我的收藏" : (self.waterfall ? @"日常 · 发现" : @"日常 · 关注");
    self.orderedIDs = @[]; self.items = @{};
    self.placeholderIDs = @[]; self.placeholders = @{}; self.entranceOrder = @{};
    NSMutableArray *saved = [NSMutableArray array];
    for (NSString *identifier in [self.savedIDs.allObjects sortedArrayUsingSelector:@selector(compare:)]) {
        HXDemoFeedItem *item = [HXDemoFeedItem itemForIdentifier:identifier];
        if (!item || (![self.category isEqualToString:@"推荐"] && ![item.category isEqualToString:self.category])) continue;
        [saved addObject:item];
    }
    self.savedPool = [saved copy];
    [self loadNextPage];
    [self.collectionView setContentOffset:CGPointMake(0, -self.collectionView.adjustedContentInset.top) animated:NO];
}
/// 下拉插入十条新内容；收藏页重新读取保存结果。
- (void)refreshContent {
    if (self.loadingMore) { [self.refreshControl endRefreshing]; return; }
    if (self.savedOnly) { [self rebuildContent]; return; }
    [self.lifecycle appendEvent:@"刷新内容" detail:@"在顶部补充十条新内容，原有内容继续保留"];
    [self loadPageAtTop:YES];
}
/// 底部持续追加，每批十条普通内容。
- (void)loadNextPage { [self loadPageAtTop:NO]; }
/// 先占好十张卡片的位置，再交付同一批内容。
- (void)loadPageAtTop:(BOOL)prepend {
    if (self.loadingMore || self.stopped || !self.hasMore) { [self.refreshControl endRefreshing]; return; }
    self.loadingMore = YES;
    NSUInteger generation = self.contentGeneration, page = self.nextPage;
    NSArray *batch;
    if (self.savedOnly) {
        NSUInteger start = MIN(page * HXDemoFeedItem.pageSize, self.savedPool.count);
        batch = [self.savedPool subarrayWithRange:NSMakeRange(start, MIN(HXDemoFeedItem.pageSize, self.savedPool.count - start))];
    } else batch = [HXDemoFeedItem itemsForPage:page category:self.category];
    NSMutableArray *identifiers = [NSMutableArray array];
    NSMutableDictionary *placeholders = [NSMutableDictionary dictionary];
    for (NSUInteger index = 0; index < batch.count; index++) {
        NSString *identifier = [NSString stringWithFormat:@"loading-%lu-%lu-%lu", (unsigned long)generation, (unsigned long)page, (unsigned long)index];
        [identifiers addObject:identifier];
        placeholders[identifier] = [[HXDemoFeedPlaceholderView alloc] initWithCompact:self.waterfall index:index];
    }
    self.placeholderIDs = [identifiers copy]; self.placeholders = [placeholders copy];
    self.orderedIDs = prepend ? [identifiers arrayByAddingObjectsFromArray:self.orderedIDs] : [self.orderedIDs arrayByAddingObjectsFromArray:identifiers];
    [self updateFooter]; [self scheduleSnapshot];
    __weak typeof(self) weakSelf = self;
    // 模拟内容接口延迟，切换筛选后不把旧结果插入新页面。
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.65 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self || self.stopped || self.contentGeneration != generation) return;
        [self finishPage:batch atTop:prepend];
    });
}
/// 用真实内容替换占位，首次出现时按批次顺序淡入。
- (void)finishPage:(NSArray<HXDemoFeedItem *> *)batch atTop:(BOOL)prepend {
    NSArray *remaining = [self.orderedIDs filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *identifier, NSDictionary *bindings) { return ![self.placeholderIDs containsObject:identifier]; }]];
    NSMutableArray *identifiers = [NSMutableArray array];
    for (HXDemoFeedItem *item in batch) {
        self.items = HXFeedDictionaryBySetting(self.items, item.identifier, item);
        self.entranceOrder = HXFeedDictionaryBySetting(self.entranceOrder, item.identifier, @(identifiers.count));
        [identifiers addObject:item.identifier];
    }
    self.orderedIDs = prepend ? [identifiers arrayByAddingObjectsFromArray:remaining] : [remaining arrayByAddingObjectsFromArray:identifiers];
    self.placeholderIDs = @[]; self.placeholders = @{};
    self.nextPage++;
    self.hasMore = self.savedOnly ? self.nextPage * HXDemoFeedItem.pageSize < self.savedPool.count : batch.count > 0;
    self.loadingMore = NO;
    [self.refreshControl endRefreshing];
    [self scheduleSnapshot];
    if (batch.count && self.started) [self requestAdAfterItem:((HXDemoFeedItem *)batch[MIN(2, batch.count - 1)]).identifier];
}
/// 分类改变时用局部淡化切换内容，不叠加导航缩放。
- (void)selectCategory:(UIButton *)sender {
    if ([self.category isEqualToString:sender.currentTitle]) return;
    self.category = sender.currentTitle;
    [HXDemoTheme transitionView:self.categoryStack changes:^{ [self updateCategories]; }];
    [self rebuildContent];
}
/// 选中分类使用品牌蓝，其他分类保持黑字。
- (void)updateCategories {
    for (UIButton *button in self.categoryStack.arrangedSubviews) {
        BOOL selected = [button.currentTitle isEqualToString:self.category];
        button.backgroundColor = selected ? HXDemoTheme.accentColor : UIColor.clearColor;
        [button setTitleColor:selected ? UIColor.whiteColor : UIColor.blackColor forState:UIControlStateNormal];
        button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
    }
}
/// 合并 SDK 同轮回调，在主线程末尾更新稳定标识快照。
- (void)scheduleSnapshot {
    if (self.stopped) return;
    if (self.applyingSnapshot) { self.snapshotDirty = YES; return; }
    if (self.updateScheduled) return;
    self.updateScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.updateScheduled = NO;
        if (self.stopped) return;
        NSDiffableDataSourceSnapshot *snapshot = [NSDiffableDataSourceSnapshot new];
        [snapshot appendSectionsWithIdentifiers:@[@"feed"]];
        [snapshot appendItemsWithIdentifiers:self.orderedIDs];
        [self.feedLayout invalidateLayout];
        BOOL animated = self.started && self.view.window && self.navigationController.topViewController == self && !self.transitionCoordinator && !self.viewportAnchor;
        self.applyingSnapshot = YES;
        // 一次更新完成后再处理期间积累的 SDK 和分页结果。
        [self.dataSource applySnapshot:snapshot animatingDifferences:animated completion:^{
            typeof(self) self = weakSelf;
            if (!self) return;
            self.applyingSnapshot = NO;
            [self restoreViewport];
            [self updateFooter]; [self displayVisibleAds]; [self trimCardCache];
            if (self.snapshotDirty) { self.snapshotDirty = NO; [self scheduleSnapshot]; }
        }];
        self.emptyLabel.text = (self.items.count || self.loadingMore) ? @"" : (self.savedOnly ? @"还没有收藏\n遇到喜欢的内容，点一下收藏图标吧" : @"当前分类暂无内容\n试试其他分类");
    });
}
/// 普通内容缓存与广告容器分开存储，始终返回同一视图实例。
- (UIView *)viewForIdentifier:(NSString *)identifier {
    if (!identifier.length) return nil;
    if (self.placeholders[identifier]) return self.placeholders[identifier];
    if (self.ads[identifier]) return self.ads[identifier].adView;
    HXDemoFeedItem *item = self.items[identifier];
    if (!item) return nil;
    HXDemoFeedCardView *card = self.cards[identifier];
    if (card) return card;
    card = [[HXDemoFeedCardView alloc] initWithItem:item compact:self.waterfall];
    [card setLiked:[self.likedIDs containsObject:identifier] saved:[self.savedIDs containsObject:identifier]];
    __weak typeof(self) weakSelf = self;
    // 操作只携带内容标识，分页后也不会改到其他卡片。
    card.onOpen = ^{ [weakSelf openItem:identifier]; };
    card.onLike = ^{ [weakSelf toggleItem:identifier saved:NO]; };
    card.onSave = ^{ [weakSelf toggleItem:identifier saved:YES]; };
    self.cards = HXFeedDictionaryBySetting(self.cards, identifier, card);
    return card;
}
/// 布局查询使用数据源当前下标，避免快照动画期间索引错位。
- (CGFloat)collectionView:(UICollectionView *)collectionView heightAtIndexPath:(NSIndexPath *)indexPath width:(CGFloat)width {
    if (fabs(width - self.measuredCardWidth) > 0.5) { self.measuredCardWidth = width; self.cardHeights = @{}; }
    NSString *identifier = [self.dataSource itemIdentifierForIndexPath:indexPath];
    if (!identifier.length) return width * 0.8 + 100;
    if (self.placeholders[identifier]) return [self.placeholders[identifier] preferredHeightForWidth:width];
    if (self.items[identifier] && self.cardHeights[identifier]) return self.cardHeights[identifier].doubleValue;
    UIView *view = [self viewForIdentifier:identifier];
    if ([view conformsToProtocol:@protocol(HXDemoNativeCreative)]) {
        CGFloat height = [(id<HXDemoNativeCreative>)view preferredHeightForWidth:width];
        if (self.items[identifier]) self.cardHeights = HXFeedDictionaryBySetting(self.cardHeights, identifier, @(height));
        return height;
    }
    CGFloat height = [self.adHeights[identifier] doubleValue];
    if (height <= 0) height = view.bounds.size.height;
    return isfinite(height) && height > 0 ? height : width * 0.8 + 100;
}
/// 可见时才调用会话展示；SDK 自行确认实际曝光。
- (void)collectionView:(UICollectionView *)collectionView willDisplayCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)indexPath {
    NSString *identifier = [self.dataSource itemIdentifierForIndexPath:indexPath];
    if (!identifier.length) return;
    if (self.ads[identifier]) { [self displayAd:identifier inCell:(HXDemoFeedCell *)cell]; return; }
    UIView *view = [self viewForIdentifier:identifier];
    if (view) { [(HXDemoFeedCell *)cell displayView:view]; [self animateEntrance:cell identifier:identifier]; }
}
/// 新卡片轻微上移并淡入，复用后保持静止。
- (void)animateEntrance:(UICollectionViewCell *)cell identifier:(NSString *)identifier {
    NSNumber *order = self.entranceOrder[identifier];
    if (!order || !self.started) return;
    self.entranceOrder = HXFeedDictionaryBySetting(self.entranceOrder, identifier, nil);
    if (UIAccessibilityIsReduceMotionEnabled() || !self.view.window || self.transitionCoordinator) return;
    cell.contentView.alpha = 0;
    cell.contentView.transform = CGAffineTransformMakeTranslation(0, 14);
    // 只动当前卡片内容，不叠加页面 push 动画。
    [UIView animateWithDuration:0.34 delay:MIN(order.unsignedIntegerValue * 0.035, 0.21) options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseOut animations:^{
        cell.contentView.alpha = 1; cell.contentView.transform = CGAffineTransformIdentity;
    } completion:nil];
}
/// 只保留可见卡片和最近一批，数据与高度仍可用于回看。
- (void)trimCardCache {
    if (self.applyingSnapshot || self.updateScheduled) return;
    NSMutableSet *keep = [NSMutableSet set];
    for (NSIndexPath *path in self.collectionView.indexPathsForVisibleItems) {
        NSString *identifier = [self.dataSource itemIdentifierForIndexPath:path];
        if (identifier) [keep addObject:identifier];
    }
    NSUInteger start = self.orderedIDs.count > 20 ? self.orderedIDs.count - 20 : 0;
    [keep addObjectsFromArray:[self.orderedIDs subarrayWithRange:NSMakeRange(start, self.orderedIDs.count - start)]];
    NSMutableDictionary *next = [self.cards mutableCopy];
    for (NSString *identifier in self.cards) if (![keep containsObject:identifier]) [next removeObjectForKey:identifier];
    self.cards = [next copy];
}
/// 可见广告首次挂载前检查有效期，已展示广告允许正常滚动复用。
- (void)displayAd:(NSString *)identifier inCell:(HXDemoFeedCell *)cell {
    HXDemoAdSession *session = self.ads[identifier];
    if (!cell || !session.adView || self.navigationController.topViewController != self || self.presentedViewController) return;
    if (!session.displayed) {
        if (!session.ready) {
            [self.lifecycle appendEvent:[NSString stringWithFormat:@"%@ · 展示前已失效", self.adLabels[identifier]] detail:@"移除未展示的过期素材，刷新时重新请求"];
            [self removeAd:identifier];
            return;
        }
        [session show];
        if (!session.displayed) return;
    }
    [cell displayView:session.adView];
}
/// 只处理屏幕上可见的广告，预加载条目不提前进入展示状态。
- (void)displayVisibleAds {
    if (self.stopped || self.navigationController.topViewController != self || self.presentedViewController) return;
    for (NSIndexPath *path in self.collectionView.indexPathsForVisibleItems) {
        NSString *identifier = [self.dataSource itemIdentifierForIndexPath:path];
        if (identifier.length && self.ads[identifier]) [self displayAd:identifier inCell:(HXDemoFeedCell *)[self.collectionView cellForItemAtIndexPath:path]];
    }
}
/// 页面或弹窗遮住内容时拆下广告，返回后复用同一会话。
- (void)detachVisibleAds {
    for (NSIndexPath *path in self.collectionView.indexPathsForVisibleItems) {
        NSString *identifier = [self.dataSource itemIdentifierForIndexPath:path];
        if (identifier && self.ads[identifier]) [(HXDemoFeedCell *)[self.collectionView cellForItemAtIndexPath:path] detachContent];
    }
}
/// 离屏只拆下视图，不销毁会话、不重新绑定素材。
- (void)collectionView:(UICollectionView *)collectionView didEndDisplayingCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)indexPath {
    [(HXDemoFeedCell *)cell detachContent];
    [self trimCardCache];
}
/// 接近底部继续追加，加载期间不重复请求。
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    [self displayVisibleAds];
    if (!self.started || self.loadingMore || !self.hasMore || (!scrollView.dragging && !scrollView.decelerating)) return;
    if (scrollView.contentOffset.y + scrollView.bounds.size.height > scrollView.contentSize.height - 320) [self loadNextPage];
}
/// 分页结束时给出明确反馈，避免持续转圈。
- (void)updateFooter {
    [self.footer updateLoading:self.loadingMore hasMore:self.hasMore];
    self.footer.hidden = !self.loadingMore && self.items.count == 0;
    [self.collectionView layoutIfNeeded];
    [self placeFooter];
}
/// 底部提示随内容高度移动。
- (void)placeFooter {
    self.footer.frame = CGRectMake(16, MAX(0, self.feedLayout.collectionViewContentSize.height - 60), MAX(1, self.collectionView.bounds.size.width - 32), 44);
}
/// 首次进入或宽度变化后按现有内容页补齐广告。
- (void)requestAdsForVisibleContent {
    if (self.stopped || !self.started || self.savedOnly) return;
    NSArray *content = [self.orderedIDs filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *identifier, NSDictionary *bindings) { return self.items[identifier] != nil; }]];
    if (!content.count) return;
    NSMutableIndexSet *pages = [NSMutableIndexSet indexSet];
    for (NSIndexPath *path in self.collectionView.indexPathsForVisibleItems) {
        NSUInteger index = [content indexOfObject:[self.dataSource itemIdentifierForIndexPath:path]];
        if (index != NSNotFound) [pages addIndex:index / HXDemoFeedItem.pageSize];
    }
    if (!pages.count) [pages addIndex:0];
    // 旋转或修改代码位时只补可见附近页面，不重放所有历史请求。
    [pages enumerateIndexesUsingBlock:^(NSUInteger page, BOOL *stop) {
        [self requestAdAfterItem:content[MIN(page * HXDemoFeedItem.pageSize + 2, content.count - 1)]];
    }];
}
/// 一页一条独立请求，继续使用原有信息流代码位。
- (void)requestAdAfterItem:(NSString *)anchor {
    if (self.stopped || self.savedOnly || !self.view.window || [self.adAnchors.allValues containsObject:anchor]) return;
    if (self.ads.count >= 8 && self.applyingSnapshot) {
        NSUInteger generation = self.generation;
        __weak typeof(self) weakSelf = self;
        // 等当前布局完成后再回收，避免使用过渡中的下标。
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (weakSelf.generation == generation && weakSelf.items[anchor]) [weakSelf requestAdAfterItem:anchor];
        });
        return;
    }
    HXDemoConfiguration *configuration = HXDemoConfiguration.sharedConfiguration;
    NSString *placement = [configuration placementForFormat:self.placementKey];
    if (!configuration.ready || !placement.length) {
        [self.lifecycle appendEvent:@"广告暂未请求" detail:configuration.ready ? @"请在菜单的广告设置中填写信息流代码位" : configuration.initializationStatus];
        return;
    }
    if (![self makeRoomForAd]) return;
    NSString *identifier = [@"ad-" stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUInteger generation = self.generation;
    NSString *label = [NSString stringWithFormat:@"广告 %lu", (unsigned long)++self.adSequence];
    HXDemoAdSession *session = [[HXDemoAdSession alloc] initWithFormat:@"native" placement:placement presenter:self size:CGSizeMake(self.feedLayout.cardWidth, 0)];
    self.ads = HXFeedDictionaryBySetting(self.ads, identifier, session);
    self.adLabels = HXFeedDictionaryBySetting(self.adLabels, identifier, label);
    self.adAnchors = HXFeedDictionaryBySetting(self.adAnchors, identifier, anchor);
    __weak typeof(self) weakSelf = self;
    // 同款自渲染卡在绑定前完成媒体、标识、交互和关闭布局。
    session.nativeCreativeFactory = ^UIView<HXDemoNativeCreative> *(HXNativeAdRenderData *data, CGFloat width, UIView *video, UIViewController *presenter) {
        HXDemoFeedCardView *card = [[HXDemoFeedCardView alloc] initWithAdData:data width:width videoView:video presenter:presenter compact:weakSelf.waterfall];
        card.onContentChange = ^{ if (weakSelf.generation == generation && weakSelf.ads[identifier]) [weakSelf updateAdHeight:identifier]; };
        return card;
    };
    // 真实事件写入统一时间线，不用滚动事件模拟曝光。
    session.onEvent = ^(NSString *event, NSString *detail) {
        if (weakSelf.generation == generation && weakSelf.ads[identifier]) [weakSelf.lifecycle appendEvent:[NSString stringWithFormat:@"%@ · %@", label, event] detail:detail];
    };
    session.onChange = ^{ if (weakSelf.generation == generation) [weakSelf adChanged:identifier]; };
    [session load];
}
/// 最多保留八个会话，优先释放远离当前阅读位置的广告。
- (BOOL)makeRoomForAd {
    if (self.ads.count < 8) return YES;
    NSArray *visible = [self.collectionView.indexPathsForVisibleItems sortedArrayUsingSelector:@selector(compare:)];
    NSMutableSet *visibleIDs = [NSMutableSet set];
    NSString *anchor = nil;
    for (NSIndexPath *path in visible) {
        NSString *identifier = [self.dataSource itemIdentifierForIndexPath:path];
        if (!identifier) continue;
        [visibleIDs addObject:identifier];
        if (!anchor && self.items[identifier]) anchor = identifier;
    }
    NSUInteger center = anchor ? [self.orderedIDs indexOfObject:anchor] : 0;
    NSString *candidate = nil;
    double greatestDistance = -1;
    for (NSString *identifier in self.ads) {
        if ([visibleIDs containsObject:identifier]) continue;
        NSUInteger index = [self.orderedIDs indexOfObject:self.adAnchors[identifier]];
        double distance = index == NSNotFound ? DBL_MAX : fabs((double)index - (double)center);
        if (distance > greatestDistance) { candidate = identifier; greatestDistance = distance; }
    }
    if (!candidate) return NO;
    if (anchor && !self.viewportAnchor) {
        NSIndexPath *path = [self.dataSource indexPathForItemIdentifier:anchor];
        self.viewportAnchor = anchor;
        self.viewportAnchorOffset = [self.feedLayout layoutAttributesForItemAtIndexPath:path].frame.origin.y - self.collectionView.contentOffset.y;
    }
    [self.lifecycle appendEvent:[NSString stringWithFormat:@"%@ · 释放离屏素材", self.adLabels[candidate]] detail:@"保留当前阅读位置，控制长时间浏览的内存占用"];
    [self removeAd:candidate];
    return YES;
}
/// 回收上方条目后按文章标识还原位置，不滚动到旧下标。
- (void)restoreViewport {
    if (!self.viewportAnchor) return;
    [self.collectionView layoutIfNeeded];
    NSIndexPath *path = [self.dataSource indexPathForItemIdentifier:self.viewportAnchor];
    if (path) {
        CGFloat y = [self.feedLayout layoutAttributesForItemAtIndexPath:path].frame.origin.y - self.viewportAnchorOffset;
        CGFloat minimum = -self.collectionView.adjustedContentInset.top;
        CGFloat maximum = MAX(minimum, self.collectionView.contentSize.height - self.collectionView.bounds.size.height + self.collectionView.adjustedContentInset.bottom);
        [self.collectionView setContentOffset:CGPointMake(0, MAX(minimum, MIN(maximum, y))) animated:NO];
    }
    self.viewportAnchor = nil;
}
/// 成功后才插入广告；失败和关闭均移除对应记录。
- (void)adChanged:(NSString *)identifier {
    HXDemoAdSession *session = self.ads[identifier];
    if (!session || self.stopped) return;
    if ([@[@"失败", @"已关闭"] containsObject:session.state]) {
        [self removeAd:identifier];
        return;
    }
    if (session.adView && [session.state isEqualToString:@"已就绪"] && ![self.orderedIDs containsObject:identifier]) {
        NSUInteger index = [self.orderedIDs indexOfObject:self.adAnchors[identifier]];
        if (index == NSNotFound) return;
        // 迟到的广告放在当前阅读位置之后，避免把正在看的内容往下挤。
        for (NSIndexPath *path in self.collectionView.indexPathsForVisibleItems) index = MAX(index, (NSUInteger)path.item);
        NSMutableArray *next = [self.orderedIDs mutableCopy];
        [next insertObject:identifier atIndex:MIN(index + 1, next.count)];
        self.orderedIDs = [next copy];
        [self scheduleSnapshot];
    }
    [self updateAdHeight:identifier];
}
/// 先从当前快照注销，再关闭会话，迟到回调不会影响其他广告。
- (void)removeAd:(NSString *)identifier {
    HXDemoAdSession *session = self.ads[identifier];
    session.onEvent = nil; session.onChange = nil;
    self.ads = HXFeedDictionaryBySetting(self.ads, identifier, nil);
    self.adLabels = HXFeedDictionaryBySetting(self.adLabels, identifier, nil);
    self.adAnchors = HXFeedDictionaryBySetting(self.adAnchors, identifier, nil);
    self.adHeights = HXFeedDictionaryBySetting(self.adHeights, identifier, nil);
    self.orderedIDs = [self.orderedIDs filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *value, NSDictionary *bindings) { return ![value isEqualToString:identifier]; }]];
    [session close];
    [self scheduleSnapshot];
}
/// 模板推荐高度和自渲染测量各用各的，不互相覆盖。
- (void)updateAdHeight:(NSString *)identifier {
    UIView *view = self.ads[identifier].adView;
    if (!view) return;
    CGFloat height = [view conformsToProtocol:@protocol(HXDemoNativeCreative)] ? [(id<HXDemoNativeCreative>)view preferredHeightForWidth:self.feedLayout.cardWidth] : self.ads[identifier].recommendedHeight;
    if (height <= 0) height = view.bounds.size.height;
    if (!isfinite(height) || height <= 0 || fabs([self.adHeights[identifier] doubleValue] - height) < 0.5) return;
    self.adHeights = HXFeedDictionaryBySetting(self.adHeights, identifier, @(height));
    [self.feedLayout invalidateLayout];
    [self.collectionView setNeedsLayout];
}
/// 喜欢和收藏仅作用于普通内容，使用新的状态集合。
- (void)toggleItem:(NSString *)identifier saved:(BOOL)saved {
    NSSet *current = saved ? self.savedIDs : self.likedIDs;
    NSMutableSet *next = [current mutableCopy];
    if ([next containsObject:identifier]) [next removeObject:identifier]; else [next addObject:identifier];
    if (saved) self.savedIDs = [next copy]; else self.likedIDs = [next copy];
    [NSUserDefaults.standardUserDefaults setObject:next.allObjects forKey:saved ? @"HXDemo.feed.saved" : @"HXDemo.feed.likes"];
    [self.cards[identifier] setLiked:[self.likedIDs containsObject:identifier] saved:[self.savedIDs containsObject:identifier]];
    if (saved && self.savedOnly) [self rebuildContent];
}
/// 普通文章进入原生详情页，返回时保留内容流位置。
- (void)openItem:(NSString *)identifier {
    HXDemoFeedItem *item = self.items[identifier];
    if (!item || self.navigationController.topViewController != self) return;
    HXDemoFeedDetailViewController *detail = [[HXDemoFeedDetailViewController alloc] initWithItem:item saved:[self.savedIDs containsObject:identifier] placementKey:self.placementKey];
    __weak typeof(self) weakSelf = self;
    // 详情里的收藏状态只更新同一篇内容。
    detail.onSaveChange = ^(BOOL saved) { if ([weakSelf.savedIDs containsObject:identifier] != saved) [weakSelf toggleItem:identifier saved:YES]; };
    [self.navigationController pushViewController:detail animated:YES];
}
/// 场景设置和生命周期收在菜单内，内容区域专注浏览。
- (void)openMenu {
    __weak typeof(self) weakSelf = self;
    // 菜单退出后再切换内容，避免弹层和页面同时过渡。
    NSArray *actions = @[
        [HXDemoDialogAction actionWithTitle:self.savedOnly ? @"查看全部内容" : @"我的收藏" style:HXDemoDialogActionStyleNormal handler:^{ weakSelf.savedOnly = !weakSelf.savedOnly; [weakSelf rebuildContent]; [weakSelf finishOverlay]; }],
        [HXDemoDialogAction actionWithTitle:@"广告模式与代码位" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf chooseAdMode]; }],
        [HXDemoDialogAction actionWithTitle:@"查看广告生命周期" style:HXDemoDialogActionStyleNormal handler:^{ [weakSelf openLifecycle]; }]
    ];
    [self presentOverlay:[HXDemoDialogViewController menuWithTitle:@"浏览选项" message:@"内容、收藏和广告设置" actions:actions]];
}
/// 两种场景均可选择既有模板位和自渲染位。
- (void)chooseAdMode {
    __weak typeof(self) weakSelf = self;
    NSMutableArray *actions = [NSMutableArray array];
    for (NSArray *option in @[@[@"模板位", @"native"], @[@"自渲染位", @"nativeCustom"]]) {
        BOOL selected = [self.placementKey isEqualToString:option[1]];
        NSString *title = selected ? [option[0] stringByAppendingString:@" · 当前"] : option[0];
        // 模式选择后打开同一个输入组件。
        [actions addObject:[HXDemoDialogAction actionWithTitle:title style:selected ? HXDemoDialogActionStylePrimary : HXDemoDialogActionStyleNormal handler:^{ [weakSelf editPlacementForKey:option[1] title:option[0]]; }]];
    }
    [self presentOverlay:[HXDemoDialogViewController menuWithTitle:@"信息流广告配置" message:@"复用现有代码位，实际渲染方式以 SDK 返回为准。" actions:actions]];
}
/// 输入错误留在弹窗内提示，应用后只重新请求广告。
- (void)editPlacementForKey:(NSString *)key title:(NSString *)title {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *editor = [HXDemoDialogViewController inputWithTitle:title message:@"默认读取 Info，修改仅在本次运行有效。应用后刷新当前内容流广告。" initialValue:[HXDemoConfiguration.sharedConfiguration placementForFormat:key] placeholder:@"广告代码位" confirmTitle:@"应用并刷新" validator:^NSString *(NSString *value) {
        return [HXDemoConfiguration isValidIdentifier:value] ? nil : @"仅支持字母、数字、横线和下划线。";
    } onSubmit:^(NSString *value) {
        if (![HXDemoConfiguration.sharedConfiguration setPlacement:value forFormat:key]) { [weakSelf showNotice:@"代码位应用失败，请重新填写。"]; return; }
        weakSelf.placementKey = key;
        [weakSelf cancelAds];
        [weakSelf scheduleSnapshot];
        [weakSelf requestAdsForVisibleContent];
        [weakSelf finishOverlay];
    }];
    [self presentOverlay:editor];
}
/// 参数错误共用白色卡片提示。
- (void)showNotice:(NSString *)message {
    [self presentOverlay:[HXDemoDialogViewController messageWithTitle:@"请检查输入" message:message]];
}
/// 共用弹窗负责进退动画与键盘避让。
- (void)presentOverlay:(HXDemoDialogViewController *)controller {
    if (self.stopped || !self.view.window) return;
    [self detachVisibleAds];
    __weak typeof(self) weakSelf = self;
    // 弹窗退出后补挂可见广告，下一层弹窗出现时继续暂停。
    controller.onDismiss = ^{ [weakSelf finishOverlay]; };
    [controller presentFrom:self];
}
/// 弹窗回调已处于退出完成状态，直接恢复可见广告。
- (void)finishOverlay { [self displayVisibleAds]; }
/// 日志页继续复用统一导航和真实回调时间线。
- (void)openLifecycle {
    HXDemoBaseViewController *page = [HXDemoBaseViewController new];
    page.title = @"广告生命周期";
    [page loadViewIfNeeded];
    [page addHeading:@"本次浏览记录" detail:@"按广告编号区分请求、加载、曝光、交互和关闭。"];
    [self.lifecycle removeFromSuperview];
    [page.contentStack addArrangedSubview:self.lifecycle];
    [page.contentStack addArrangedSubview:[HXDemoTheme button:@"清空记录" target:self.lifecycle action:@selector(clear)]];
    [self.navigationController pushViewController:page animated:YES];
}
/// 页面释放时解除回调并结束尚未完成的请求。
- (void)dealloc {
    for (HXDemoAdSession *session in _ads.allValues) {
        session.onChange = nil; session.onEvent = nil;
        [session close];
    }
}
@end
