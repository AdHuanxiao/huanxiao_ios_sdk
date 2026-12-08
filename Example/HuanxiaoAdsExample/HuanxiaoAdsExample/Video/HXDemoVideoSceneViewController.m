#import "HXDemoVideoSceneViewController.h"
#import "HXDemoContentPlayerView.h"
#import "HXDemoVideoFullscreenController.h"
#import "HXDemoPauseAdController.h"
#import "HXDemoConfiguration.h"
#import "HXDemoNavigationController.h"
#import "HXDemoDialogViewController.h"
#import "HXDemoLifecycleView.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoTheme.h"

@interface HXDemoVideoSceneViewController () <HXDemoNavigationOrientation>
/// 横竖屏共用的真实播放器。
@property (nonatomic, strong) HXDemoContentPlayerView *player;
/// 竖屏顶部固定播放区域。
@property (nonatomic, strong) UIView *playerSlot;
/// 标题、作者、章节与评论的滚动容器。
@property (nonatomic, strong) UIScrollView *scrollView;
/// 竖屏内容从上到下排列。
@property (nonatomic, strong) UIStackView *contentStack;
/// 简介与章节区域。
@property (nonatomic, strong) UIStackView *detailsSection;
/// 评论列表区域。
@property (nonatomic, strong) UIStackView *commentsSection;
/// 两个内容标签页。
@property (nonatomic, copy) NSArray<UIButton *> *tabButtons;
/// 模板与自渲染选择按钮。
@property (nonatomic, copy) NSArray<UIButton *> *modeButtons;
/// 当前暂停广告实例及记录。
@property (nonatomic, strong) HXDemoPauseAdController *pauseAd;
/// 复用信息流配置键，不增加代码位类型。
@property (nonatomic, copy) NSString *placementKey;
/// iOS 13–15 使用原生全屏呈现完成指定方向切换。
@property (nonatomic, strong) HXDemoVideoFullscreenController *fullscreenController;
/// 合并快速连续的全屏点击。
@property (nonatomic) BOOL switchingFullscreen;
/// iOS 16 起在当前页面请求的方向。
@property (nonatomic) BOOL fullscreen;
/// 当前是否使用铺满页面的播放器布局。
@property (nonatomic) BOOL fullscreenLayout;
/// 最近一次完整完成的全屏状态，用于请求失败后恢复。
@property (nonatomic) BOOL settledFullscreen;
/// 系统正在执行旋转动画。
@property (nonatomic) BOOL rotating;
/// 控件布局动画期间不提前结束切换。
@property (nonatomic) BOOL settlingFullscreen;
/// 合并布局回调中的方向检查。
@property (nonatomic) BOOL orientationCheckScheduled;
/// 旧方向请求的回调不能修改新状态。
@property (nonatomic) NSUInteger orientationGeneration;
/// 普通观看页的播放器和正文约束。
@property (nonatomic, copy) NSArray<NSLayoutConstraint *> *portraitConstraints;
/// 全屏时只切约束，不搬移播放器。
@property (nonatomic, copy) NSArray<NSLayoutConstraint *> *fullscreenConstraints;
/// 返回竖屏后恢复原来的正文位置。
@property (nonatomic) CGPoint portraitContentOffset;
/// 本次用户暂停需要广告；手动关闭后清除。
@property (nonatomic) BOOL wantsPauseAd;
/// 拖动或定位期间不让广告遮住视频预览。
@property (nonatomic) BOOL seeking;
/// 首次入场自动播放，后续回来不擅自恢复。
@property (nonatomic) BOOL started;
/// 页面退出后不再处理迟到回调。
@property (nonatomic) BOOL stopped;
/// 当前应用是否活跃。
@property (nonatomic) BOOL applicationActive;
/// 本地关注状态及入口。
@property (nonatomic, strong) UIButton *followButton;
/// 本地点赞入口。
@property (nonatomic, strong) UIButton *likeButton;
/// 本地收藏入口。
@property (nonatomic, strong) UIButton *saveButton;
/// 本次浏览的关注状态。
@property (nonatomic) BOOL followed;
/// 本次浏览的点赞状态。
@property (nonatomic) BOOL liked;
/// 本次浏览的收藏状态。
@property (nonatomic) BOOL saved;
/// 当前评论数量，新增内容只留在当前页面。
@property (nonatomic) NSUInteger commentCount;
/// 可展开的广告记录入口。
@property (nonatomic, strong) UIButton *lifecycleButton;
@end

@implementation HXDemoVideoSceneViewController
/// 创建白底观看页，视频区域与正文独立排版。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"视频播放";
    self.extendedLayoutIncludesOpaqueBars = YES;
    self.view.backgroundColor = UIColor.whiteColor;
    self.placementKey = @"nativeCustom";
    self.applicationActive = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    self.commentCount = 3;
    self.navigationItem.rightBarButtonItem = [HXDemoNavigationController itemWithIcon:@"more" accessibilityLabel:@"暂停广告设置" target:self action:@selector(openMenu)];
    [self buildLayout];
    [self buildPlayer];
    [self buildContent];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationChanged:) name:UIApplicationWillResignActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationChanged:) name:UIApplicationDidBecomeActiveNotification object:nil];
}
/// 视频固定在导航下，正文可独立滚动。
- (void)buildLayout {
    self.playerSlot = [UIView new];
    self.playerSlot.backgroundColor = UIColor.blackColor;
    self.scrollView = [UIScrollView new];
    self.scrollView.backgroundColor = UIColor.whiteColor;
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.contentStack = [self verticalStack];
    for (UIView *view in @[self.playerSlot, self.scrollView, self.contentStack]) view.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.playerSlot];
    [self.view addSubview:self.scrollView];
    [self.scrollView addSubview:self.contentStack];
    self.portraitConstraints = @[
        [self.playerSlot.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.playerSlot.heightAnchor constraintEqualToAnchor:self.playerSlot.widthAnchor multiplier:9.0 / 16.0],
        [self.scrollView.topAnchor constraintEqualToAnchor:self.playerSlot.bottomAnchor]
    ];
    self.fullscreenConstraints = @[
        [self.playerSlot.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.playerSlot.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor]
    ];
    [NSLayoutConstraint activateConstraints:self.portraitConstraints];
    [NSLayoutConstraint activateConstraints:@[
        [self.playerSlot.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.playerSlot.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:18],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-28],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.leadingAnchor constant:20],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.trailingAnchor constant:-20],
        [self.contentStack.widthAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.widthAnchor constant:-40]
    ]];
}
/// 本地素材支持离线播放，暂停与恢复分别控制广告。
- (void)buildPlayer {
    NSURL *url = [NSBundle.mainBundle URLForResource:@"hx_demo_city_walk" withExtension:@"mp4"];
    if (!url) url = [NSBundle.mainBundle URLForResource:@"hx_demo_city_walk" withExtension:@"mp4" subdirectory:@"Resources"];
    if (!url) {
        UILabel *error = [HXDemoTheme label:@"视频资源未找到，请检查工程资源。" size:14 weight:UIFontWeightMedium];
        error.textColor = UIColor.whiteColor;
        error.frame = CGRectMake(20, 20, 280, 80);
        [self.playerSlot addSubview:error];
        return;
    }
    self.player = [[HXDemoContentPlayerView alloc] initWithURL:url poster:[HXDemoFeedArtwork coverNamed:@"HXFeedTerrace"]];
    [self attachPlayerToPortrait];
    self.pauseAd = [[HXDemoPauseAdController alloc] initWithHost:self.player.advertisementHost];
    __weak typeof(self) weakSelf = self;
    // 只有用户明确暂停才进入广告场景。
    self.player.onUserPause = ^{ weakSelf.wantsPauseAd = YES; [weakSelf restorePauseAd]; };
    // 继续播放结束本轮广告，下次用户暂停再请求新广告。
    self.player.onResume = ^{ weakSelf.started = YES; weakSelf.wantsPauseAd = NO; [weakSelf.pauseAd reset]; };
    // 全屏和横屏返回复用同一个操作入口。
    self.player.onFullscreenToggle = ^{ [weakSelf toggleFullscreen]; };
    // 定位完成后下一轮主队列再恢复，先让前后台通知更新完毕。
    self.player.onSeekingChange = ^(BOOL seeking) {
        weakSelf.seeking = seeking;
        if (seeking) [weakSelf.pauseAd hide];
        else dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf restorePauseAd]; });
    };
    // 播放故障记录在当前页，不伪造正常播放状态。
    self.player.onFailure = ^(NSString *message) {
        weakSelf.wantsPauseAd = NO;
        [weakSelf.pauseAd hide];
        [weakSelf.pauseAd.lifecycle appendEvent:@"视频播放失败" detail:message];
    };
    // 关闭广告后保持暂停，直到用户继续或再次主动暂停。
    self.pauseAd.onDismiss = ^{ weakSelf.wantsPauseAd = NO; };
    // 合规浏览器关闭后仍使用原广告实例。
    self.onComplianceCoverChange = ^(BOOL covered) { [weakSelf.pauseAd setCoveredByCompliance:covered]; };
}
/// 普通容器用 frame 跟随尺寸，跨控制器移动不留下旧约束。
- (void)attachPlayerToPortrait {
    [self.player removeFromSuperview];
    self.player.translatesAutoresizingMaskIntoConstraints = YES;
    self.player.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.player.frame = self.playerSlot.bounds;
    [self.playerSlot addSubview:self.player];
    [self.player setFullscreen:NO];
}
/// 共用纵向排版，标题与内容留白一致。
- (UIStackView *)verticalStack {
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    return stack;
}
/// 次级操作复用按压反馈，避免满屏主色按钮。
- (UIButton *)textButton:(NSString *)title action:(SEL)action {
    UIButton *button = [HXDemoTheme button:title compact:YES target:self action:action];
    button.backgroundColor = HXDemoTheme.surfaceColor;
    [button setTitleColor:HXDemoTheme.secondaryTextColor forState:UIControlStateNormal];
    return button;
}
/// 简介、互动和章节构成可操作的观看场景。
- (void)buildContent {
    [self.contentStack addArrangedSubview:[HXDemoTheme label:@"周末漫游｜把生活调成慢速，去城市里吹吹风" size:21 weight:UIFontWeightSemibold]];
    UILabel *meta = [HXDemoTheme label:@"12.8 万次观看  ·  生活记录  ·  00:24" size:12 weight:UIFontWeightRegular];
    meta.textColor = HXDemoTheme.secondaryTextColor;
    [self.contentStack addArrangedSubview:meta];
    [self buildAuthor];
    [self buildActions];
    [self buildModePicker];
    [self buildTabs];
    [self buildDetails];
    [self buildComments];
    self.lifecycleButton = [self textButton:@"查看暂停广告记录" action:@selector(toggleLifecycle)];
    [self.contentStack addArrangedSubview:self.lifecycleButton];
    if (self.pauseAd) {
        self.pauseAd.lifecycle.hidden = YES;
        [self.contentStack addArrangedSubview:self.pauseAd.lifecycle];
    }
}
/// 作者头像、简介与关注入口对齐。
- (void)buildAuthor {
    UIImageView *avatar = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork avatarForSeed:42 size:40]];
    [avatar.widthAnchor constraintEqualToConstant:40].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:40].active = YES;
    UIStackView *text = [self verticalStack];
    text.spacing = 3;
    [text addArrangedSubview:[HXDemoTheme label:@"拾光旅行记" size:15 weight:UIFontWeightSemibold]];
    UILabel *bio = [HXDemoTheme label:@"记录那些值得慢下来的日常" size:11 weight:UIFontWeightRegular];
    bio.textColor = HXDemoTheme.secondaryTextColor;
    [text addArrangedSubview:bio];
    self.followButton = [HXDemoTheme button:@"＋ 关注" compact:YES target:self action:@selector(toggleFollow)];
    [self.followButton.widthAnchor constraintEqualToConstant:76].active = YES;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[avatar, text, self.followButton]];
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentCenter;
    [self.contentStack addArrangedSubview:row];
}
/// 点赞、收藏和评论都有本地反馈。
- (void)buildActions {
    self.likeButton = [self textButton:@"喜欢  1,286" action:@selector(toggleLike)];
    self.saveButton = [self textButton:@"收藏  628" action:@selector(toggleSave)];
    UIButton *comment = [self textButton:@"写评论" action:@selector(writeComment)];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[self.likeButton, self.saveButton, comment]];
    row.spacing = 10;
    row.distribution = UIStackViewDistributionFillEqually;
    [self.contentStack addArrangedSubview:row];
}
/// 模式选择直接复用现有两个信息流配置。
- (void)buildModePicker {
    UIButton *custom = [self textButton:@"自渲染" action:@selector(changeMode:)];
    UIButton *template = [self textButton:@"模板" action:@selector(changeMode:)];
    template.tag = 1;
    self.modeButtons = @[custom, template];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[[HXDemoTheme label:@"暂停广告" size:13 weight:UIFontWeightMedium], [UIView new], custom, template]];
    row.spacing = 8;
    row.alignment = UIStackViewAlignmentCenter;
    [self.contentStack addArrangedSubview:row];
    [self updateSelection:self.modeButtons index:0];
}
/// 简介与评论使用轻量标签，不替换播放器。
- (void)buildTabs {
    UIButton *intro = [self textButton:@"简介" action:@selector(changeTab:)];
    UIButton *comments = [self textButton:@"评论 3" action:@selector(changeTab:)];
    comments.tag = 1;
    self.tabButtons = @[intro, comments];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[intro, comments, [UIView new]]];
    row.spacing = 10;
    [self.contentStack addArrangedSubview:row];
    [self updateSelection:self.tabButtons index:0];
}
/// 每个章节都跳到本地影片的对应时间。
- (void)buildDetails {
    self.detailsSection = [self verticalStack];
    UILabel *description = [HXDemoTheme label:@"从一杯咖啡出发，沿着街角走到河边。没有赶路的计划，只有留给自己的这段时间。" size:14 weight:UIFontWeightRegular];
    description.textColor = HXDemoTheme.secondaryTextColor;
    [self.detailsSection addArrangedSubview:description];
    [self.detailsSection addArrangedSubview:[HXDemoTheme label:@"视频章节" size:16 weight:UIFontWeightSemibold]];
    NSArray *chapters = @[@[@"HXFeedTerrace", @"01  露台上的慢时光", @"00:00 · 给周末留一点空白"], @[@"HXFeedCoffee", @"02  从一杯咖啡开始", @"00:06 · 街角的咖啡香"], @[@"HXFeedShop", @"03  发现街角小店", @"00:15 · 沿着街巷慢慢走"]];
    NSArray<NSNumber *> *times = @[@0, @6, @15];
    for (NSUInteger index = 0; index < chapters.count; index++) [self.detailsSection addArrangedSubview:[self chapter:chapters[index] index:times[index].unsignedIntegerValue]];
    [self.contentStack addArrangedSubview:self.detailsSection];
}
/// 章节卡片共用封面与文字，整张卡片可点击。
- (UIButton *)chapter:(NSArray<NSString *> *)chapter index:(NSUInteger)index {
    UIButton *button = [self textButton:@"" action:@selector(openChapter:)];
    button.tag = index;
    button.accessibilityLabel = [chapter[1] stringByAppendingString:chapter[2]];
    UIImageView *cover = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork coverNamed:chapter[0]]];
    cover.contentMode = UIViewContentModeScaleAspectFill;
    cover.clipsToBounds = YES;
    cover.layer.cornerRadius = 9;
    [cover.widthAnchor constraintEqualToConstant:100].active = YES;
    [cover.heightAnchor constraintEqualToConstant:62].active = YES;
    UIStackView *labels = [self verticalStack];
    labels.spacing = 7;
    [labels addArrangedSubview:[HXDemoTheme label:chapter[1] size:13 weight:UIFontWeightSemibold]];
    UILabel *subtitle = [HXDemoTheme label:chapter[2] size:10 weight:UIFontWeightRegular];
    subtitle.textColor = HXDemoTheme.secondaryTextColor;
    [labels addArrangedSubview:subtitle];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[cover, labels]];
    row.spacing = 12; row.alignment = UIStackViewAlignmentCenter; row.userInteractionEnabled = NO;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [button addSubview:row];
    [NSLayoutConstraint activateConstraints:@[[row.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:10], [row.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-10], [row.topAnchor constraintEqualToAnchor:button.topAnchor constant:10], [row.bottomAnchor constraintEqualToAnchor:button.bottomAnchor constant:-10]]];
    return button;
}
/// 评论为本地场景数据，新增评论不发送到服务端。
- (void)buildComments {
    self.commentsSection = [self verticalStack];
    NSArray *comments = @[@[@"阿柚", @"喜欢这种不赶路的节奏，周末也想去河边走走。"], @[@"山间小路", @"咖啡那段的光线好温柔。"], @[@"慢半拍", @"短短二十四秒，把周末的心情装进去了。"]];
    for (NSUInteger index = 0; index < comments.count; index++) [self.commentsSection addArrangedSubview:[self commentRow:comments[index][1] author:comments[index][0] seed:index + 6]];
    self.commentsSection.hidden = YES;
    [self.contentStack addArrangedSubview:self.commentsSection];
}
/// 头像与评论文本按顶部对齐，长评论自然换行。
- (UIView *)commentRow:(NSString *)text author:(NSString *)author seed:(NSUInteger)seed {
    UIImageView *avatar = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork avatarForSeed:seed size:30]];
    [avatar.widthAnchor constraintEqualToConstant:30].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:30].active = YES;
    UIStackView *labels = [self verticalStack]; labels.spacing = 7;
    UILabel *name = [HXDemoTheme label:author size:12 weight:UIFontWeightMedium];
    name.textColor = HXDemoTheme.secondaryTextColor;
    [labels addArrangedSubview:name];
    [labels addArrangedSubview:[HXDemoTheme label:text size:14 weight:UIFontWeightRegular]];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[avatar, labels]];
    row.spacing = 10; row.alignment = UIStackViewAlignmentTop;
    return row;
}
/// 选中态统一使用品牌蓝，不改变控件尺寸。
- (void)updateSelection:(NSArray<UIButton *> *)buttons index:(NSUInteger)index {
    for (NSUInteger position = 0; position < buttons.count; position++) {
        UIButton *button = buttons[position];
        button.selected = position == index;
        button.accessibilityTraits = UIAccessibilityTraitButton | (button.selected ? UIAccessibilityTraitSelected : 0);
        button.backgroundColor = button.selected ? [HXDemoTheme.accentColor colorWithAlphaComponent:0.09] : HXDemoTheme.surfaceColor;
        [button setTitleColor:button.selected ? HXDemoTheme.accentColor : HXDemoTheme.secondaryTextColor forState:UIControlStateNormal];
    }
}
/// 模式切换立即更新已暂停的广告，播放中则等下一次暂停。
- (void)changeMode:(UIButton *)sender {
    NSString *key = sender.tag == 1 ? @"native" : @"nativeCustom";
    if ([self.placementKey isEqualToString:key]) return;
    self.placementKey = key;
    [HXDemoTheme transitionView:sender.superview changes:^{ [self updateSelection:self.modeButtons index:sender.tag]; }];
    [self.pauseAd reset];
    self.wantsPauseAd = self.player.userPaused;
    [self restorePauseAd];
}
/// 标签切换只对正文淡入，不给整个页面做缩放。
- (void)changeTab:(UIButton *)sender {
    [HXDemoTheme transitionView:self.contentStack changes:^{
        [self updateSelection:self.tabButtons index:sender.tag];
        self.detailsSection.hidden = sender.tag == 1;
        self.commentsSection.hidden = sender.tag == 0;
        [self.view layoutIfNeeded];
    }];
}
/// 点击章节时继续播放并收起暂停广告。
- (void)openChapter:(UIButton *)sender { [self.player seekToSeconds:sender.tag playAfterSeek:YES]; }
/// 关注状态只影响当前示例作者。
- (void)toggleFollow {
    self.followed = !self.followed;
    [HXDemoTheme transitionView:self.followButton changes:^{ [self.followButton setTitle:self.followed ? @"已关注" : @"＋ 关注" forState:UIControlStateNormal]; }];
}
/// 点赞即时更新数字，重复点击可撤销。
- (void)toggleLike {
    self.liked = !self.liked;
    [HXDemoTheme transitionView:self.likeButton changes:^{ [self.likeButton setTitle:self.liked ? @"已喜欢  1,287" : @"喜欢  1,286" forState:UIControlStateNormal]; }];
}
/// 收藏状态与按钮文案保持一致。
- (void)toggleSave {
    self.saved = !self.saved;
    [HXDemoTheme transitionView:self.saveButton changes:^{ [self.saveButton setTitle:self.saved ? @"已收藏  629" : @"收藏  628" forState:UIControlStateNormal]; }];
}
/// 使用共用输入卡片，提交后插入评论区。
- (void)writeComment {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *dialog = [HXDemoDialogViewController inputWithTitle:@"说点什么" message:@"评论仅展示在本次浏览中。" initialValue:nil placeholder:@"分享你的观看感受" confirmTitle:@"发布评论" validator:^NSString *(NSString *value) {
        NSString *text = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        return text.length > 0 && text.length <= 200 ? nil : @"请输入 1～200 字评论。";
    } onSubmit:^(NSString *value) {
        // 本地新增评论，不执行网络发布。
        typeof(self) self = weakSelf;
        if (!self || self.stopped) return;
        self.commentCount++;
        [self.commentsSection insertArrangedSubview:[self commentRow:[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] author:@"我" seed:99] atIndex:0];
        [self.tabButtons[1] setTitle:[NSString stringWithFormat:@"评论 %lu", (unsigned long)self.commentCount] forState:UIControlStateNormal];
        [self changeTab:self.tabButtons[1]];
    }];
    dialog.keyboardType = UIKeyboardTypeDefault;
    [self presentDialog:dialog];
}
/// 广告记录按需展开，不打断视频。
- (void)toggleLifecycle {
    [HXDemoTheme animateView:self.view changes:^{
        self.pauseAd.lifecycle.hidden = !self.pauseAd.lifecycle.hidden;
        [self.lifecycleButton setTitle:self.pauseAd.lifecycle.hidden ? @"查看暂停广告记录" : @"收起暂停广告记录" forState:UIControlStateNormal];
        [self.view layoutIfNeeded];
    }];
}
/// 右侧菜单只提供本场景需要的广告设置。
- (void)openMenu {
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *dialog = [HXDemoDialogViewController menuWithTitle:@"暂停广告设置" message:@"竖屏与横屏共用所选信息流代码位。" actions:@[
        [HXDemoDialogAction actionWithTitle:@"修改当前广告代码位" style:HXDemoDialogActionStylePrimary handler:^{ [weakSelf editPlacement]; }],
        [HXDemoDialogAction actionWithTitle:@"重新加载暂停广告" style:HXDemoDialogActionStyleNormal handler:^{
            [weakSelf.pauseAd reset]; weakSelf.wantsPauseAd = weakSelf.player.userPaused; [weakSelf restorePauseAd];
        }]
    ]];
    [self presentDialog:dialog];
}
/// 修改只对本次运行生效，冷启动仍读取 Info。
- (void)editPlacement {
    NSString *key = self.placementKey;
    __weak typeof(self) weakSelf = self;
    HXDemoDialogViewController *dialog = [HXDemoDialogViewController inputWithTitle:@"信息流代码位" message:@"默认读取 Info，修改仅在本次运行有效。" initialValue:[HXDemoConfiguration.sharedConfiguration placementForFormat:key] placeholder:@"广告代码位" confirmTitle:@"应用" validator:^NSString *(NSString *value) {
        return [HXDemoConfiguration isValidIdentifier:value] ? nil : @"仅支持字母、数字、横线和下划线。";
    } onSubmit:^(NSString *value) {
        // 新广告使用新值，旧实例先取消。
        if (![HXDemoConfiguration.sharedConfiguration setPlacement:value forFormat:key]) return;
        [weakSelf.pauseAd reset];
        [weakSelf restorePauseAd];
    }];
    [self presentDialog:dialog];
}
/// 编辑期间暂停内容并收起广告，取消弹窗后恢复原实例。
- (void)presentDialog:(HXDemoDialogViewController *)dialog {
    if (self.presentedViewController || self.switchingFullscreen) return;
    [self.player pauseForInterruption];
    [self.pauseAd hide];
    __weak typeof(self) weakSelf = self;
    dialog.onDismiss = ^{ [weakSelf restorePauseAd]; };
    [dialog presentFrom:self];
}
/// 用户暂停且页面可见时恢复广告，已有会话不会重新请求。
- (void)restorePauseAd {
    UIViewController *presenter = self.fullscreenController ?: self;
    if (!self.wantsPauseAd || !self.player.userPaused || self.seeking || self.stopped || self.switchingFullscreen || self.rotating || !self.applicationActive || !presenter.view.window || presenter.presentedViewController) return;
    [self.pauseAd showForPresenter:presenter placementKey:self.placementKey];
}
/// 全屏操作按完成回调串行，连续点击不会重复呈现。
- (void)toggleFullscreen {
    if (self.switchingFullscreen || self.rotating || self.stopped || !self.player) return;
    if (@available(iOS 16.0, *)) [self changeFullscreen:!self.fullscreen];
    else if (self.fullscreenController) [self leaveLegacyFullscreen];
    else [self enterLegacyFullscreen];
}
/// 新系统在当前页面转向，播放器和导航项始终保持原实例。
- (void)changeFullscreen:(BOOL)fullscreen {
    if (self.presentedViewController || !self.view.window || !self.applicationActive) return;
    self.switchingFullscreen = YES;
    self.fullscreen = fullscreen;
    NSUInteger generation = ++self.orientationGeneration;
    [self.pauseAd hide];
    if (!fullscreen) { [self requestVideoOrientation:generation]; return; }
    self.portraitContentOffset = self.scrollView.contentOffset;
    self.settlingFullscreen = YES;
    __weak typeof(self) weakSelf = self;
    // 先连续展开视频，再让系统旋转，避免同时切换两个页面。
    [self applyFullscreenLayout:YES animated:YES completion:^{
        if (weakSelf.orientationGeneration != generation || weakSelf.stopped) return;
        weakSelf.settlingFullscreen = NO;
        [weakSelf requestVideoOrientation:generation];
    }];
}
/// 方向请求本身不代表成功，必须等待真实场景和旋转动画完成。
- (void)requestVideoOrientation:(NSUInteger)generation {
    UIInterfaceOrientationMask mask = self.fullscreen ? UIInterfaceOrientationMaskLandscapeRight : UIInterfaceOrientationMaskPortrait;
    __weak typeof(self) weakSelf = self;
    [HXDemoVideoFullscreenController requestOrientation:mask fromController:self onError:^(NSString *message) {
        if (weakSelf.orientationGeneration != generation || !weakSelf.switchingFullscreen || weakSelf.stopped) return;
        if ([weakSelf requestedOrientationMatches]) [weakSelf scheduleOrientationCheck];
        else [weakSelf rollbackFullscreen:message];
    }];
    // 已在目标方向时可能没有系统旋转回调，也要能正常收尾。
    [self scheduleOrientationCheck];
}
/// 方向与实际尺寸都一致才允许显示导航栏。
- (BOOL)requestedOrientationMatches {
    UIWindowScene *scene = self.view.window.windowScene;
    if (!scene) return NO;
    CGSize size = self.view.bounds.size;
    return self.fullscreen ? (UIInterfaceOrientationIsLandscape(scene.interfaceOrientation) && size.width > size.height)
        : (scene.interfaceOrientation == UIInterfaceOrientationPortrait && size.height > size.width);
}
/// 不在布局回调里直接改约束，合并到下一次主队列执行。
- (void)scheduleOrientationCheck {
    if (self.fullscreenController || !self.switchingFullscreen || self.orientationCheckScheduled) return;
    self.orientationCheckScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.orientationCheckScheduled = NO;
        if (self.stopped || !self.switchingFullscreen || self.rotating || self.settlingFullscreen || ![self requestedOrientationMatches]) return;
        [self finishFullscreenChange];
    });
}
/// 转向完成后，原位收回视频并渐显竖屏正文。
- (void)finishFullscreenChange {
    self.settlingFullscreen = YES;
    NSUInteger generation = self.orientationGeneration;
    __weak typeof(self) weakSelf = self;
    [self applyFullscreenLayout:self.fullscreen animated:!self.fullscreen completion:^{
        typeof(self) self = weakSelf;
        if (!self || self.stopped || self.orientationGeneration != generation) return;
        self.settledFullscreen = self.fullscreen;
        self.settlingFullscreen = NO;
        self.switchingFullscreen = NO;
        [self.player layoutIfNeeded];
        [self restorePauseAd];
    }];
}
/// 系统拒绝时回到上一次完成的状态，保留可用的退出入口。
- (void)rollbackFullscreen:(NSString *)message {
    self.fullscreen = self.settledFullscreen;
    self.settlingFullscreen = YES;
    NSUInteger generation = ++self.orientationGeneration;
    [self.pauseAd.lifecycle appendEvent:@"方向切换未完成" detail:message];
    if (@available(iOS 16.0, *)) {
        [self setNeedsUpdateOfSupportedInterfaceOrientations];
        [self.navigationController setNeedsUpdateOfSupportedInterfaceOrientations];
    }
    __weak typeof(self) weakSelf = self;
    [self applyFullscreenLayout:self.fullscreen animated:YES completion:^{
        if (weakSelf.orientationGeneration != generation || weakSelf.stopped) return;
        weakSelf.settlingFullscreen = NO;
        weakSelf.switchingFullscreen = NO;
        [weakSelf restorePauseAd];
    }];
}
/// 播放器在同一容器中缩放，导航只在稳定的竖屏坐标中出现。
- (void)applyFullscreenLayout:(BOOL)fullscreen animated:(BOOL)animated completion:(void (^)(void))completion {
    [self.view layoutIfNeeded];
    BOOL changed = self.fullscreenLayout != fullscreen;
    self.fullscreenLayout = fullscreen;
    self.scrollView.hidden = NO;
    self.scrollView.userInteractionEnabled = NO;
    if (!fullscreen && changed) self.navigationController.navigationBar.alpha = 0;
    void (^layout)(void) = ^{
        [self.navigationController setNavigationBarHidden:fullscreen animated:NO];
        [NSLayoutConstraint deactivateConstraints:fullscreen ? self.portraitConstraints : self.fullscreenConstraints];
        [NSLayoutConstraint activateConstraints:fullscreen ? self.fullscreenConstraints : self.portraitConstraints];
        self.view.backgroundColor = fullscreen ? UIColor.blackColor : UIColor.whiteColor;
        self.scrollView.alpha = fullscreen ? 0 : 1;
        self.navigationController.navigationBar.alpha = 1;
        [self.player setFullscreen:fullscreen];
        [self setNeedsStatusBarAppearanceUpdate];
        [self.navigationController setNeedsStatusBarAppearanceUpdate];
        [self setNeedsUpdateOfHomeIndicatorAutoHidden];
        [self.navigationController.view setNeedsLayout];
        [self.navigationController.view layoutIfNeeded];
        [self.navigationController.navigationBar setNeedsLayout];
        [self.navigationController.navigationBar layoutIfNeeded];
        [self.view layoutIfNeeded];
        self.player.frame = self.playerSlot.bounds;
        [self.player layoutIfNeeded];
        if (!fullscreen && changed) {
            CGFloat maximum = MAX(0, self.scrollView.contentSize.height - self.scrollView.bounds.size.height);
            self.scrollView.contentOffset = CGPointMake(0, MIN(maximum, MAX(0, self.portraitContentOffset.y)));
        }
    };
    void (^finish)(BOOL) = ^(BOOL finished) {
        self.scrollView.hidden = fullscreen;
        self.scrollView.userInteractionEnabled = !fullscreen;
        if (completion) completion();
    };
    if (animated && changed && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView animateWithDuration:0.28 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseInOut animations:layout completion:finish];
    } else { [UIView performWithoutAnimation:layout]; finish(YES); }
}
/// 旧系统通过原生呈现选择横屏，保持同一播放器与进度。
- (void)enterLegacyFullscreen {
    if (self.presentedViewController || !self.view.window) return;
    self.switchingFullscreen = YES;
    [self.pauseAd hide];
    self.fullscreenController = [[HXDemoVideoFullscreenController alloc] initWithPlayerView:self.player];
    __weak typeof(self) weakSelf = self;
    self.fullscreenController.onLayout = ^{ [weakSelf.pauseAd layoutForBoundsChange]; };
    self.fullscreenController.onAppear = ^{ [weakSelf restorePauseAd]; };
    self.fullscreenController.onComplianceCoverChange = ^(BOOL covered) { [weakSelf.pauseAd setCoveredByCompliance:covered]; };
    self.fullscreenController.onOrientationError = ^(NSString *message) { [weakSelf.pauseAd.lifecycle appendEvent:@"横屏请求未完成" detail:message]; };
    // 入场完成后才允许广告曝光和点击。
    [self presentViewController:self.fullscreenController animated:YES completion:^{
        weakSelf.switchingFullscreen = NO;
        [weakSelf restorePauseAd];
    }];
}
/// 旧系统先把播放器放回，再退场，不暴露空播放器位置。
- (void)leaveLegacyFullscreen {
    if (self.fullscreenController.presentedViewController) return;
    self.switchingFullscreen = YES;
    [self.pauseAd hide];
    [self attachPlayerToPortrait];
    __weak typeof(self) weakSelf = self;
    [self.fullscreenController dismissViewControllerAnimated:YES completion:^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.fullscreenController.onLayout = nil;
        self.fullscreenController.onAppear = nil;
        self.fullscreenController = nil;
        [self.view layoutIfNeeded];
        self.player.frame = self.playerSlot.bounds;
        [self.player layoutIfNeeded];
        self.switchingFullscreen = NO;
        [self restorePauseAd];
    }];
}
/// 同页全屏显式向导航提供目标方向，其他页面继续使用竖屏。
- (UIInterfaceOrientationMask)demoSupportedOrientations { return self.fullscreen ? UIInterfaceOrientationMaskLandscape : UIInterfaceOrientationMaskPortrait; }
/// 全屏与转向期间禁止边缘返回，防止导航栈中途变化。
- (BOOL)demoAllowsNavigationBack { return !self.fullscreen && !self.switchingFullscreen && !self.rotating; }
/// 当前页面和导航容器使用同一方向范围。
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return [self demoSupportedOrientations]; }
/// 状态栏跟随实际布局，旋转回竖屏后再显示。
- (BOOL)prefersStatusBarHidden { return self.fullscreenLayout; }
/// 全屏时底部指示条自动退场。
- (BOOL)prefersHomeIndicatorAutoHidden { return self.fullscreenLayout; }
/// 系统旋转与内容布局同步，不再叠加第二次模态退场。
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    self.rotating = YES;
    if (!self.presentedViewController && !self.fullscreenController) [self.pauseAd hide];
    __weak typeof(self) weakSelf = self;
    [coordinator animateAlongsideTransition:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        [weakSelf.view layoutIfNeeded];
        [weakSelf.player layoutIfNeeded];
    } completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        typeof(self) self = weakSelf;
        if (!self) return;
        self.rotating = NO;
        if (!self.fullscreenController && context.isCancelled && self.switchingFullscreen && ![self requestedOrientationMatches]) [self rollbackFullscreen:@"系统取消了方向切换"];
        else [self scheduleOrientationCheck];
        if (!self.switchingFullscreen) [self restorePauseAd];
    }];
}
/// 竖屏顶部播放器随页面宽度排版。
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.player.superview == self.playerSlot) self.player.frame = self.playerSlot.bounds;
    [self.pauseAd layoutForBoundsChange];
    if (!self.fullscreenController) [self scheduleOrientationCheck];
}
/// 初次入场播放；从弹窗或横屏回来只恢复待展示的广告。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.started && self.applicationActive) { self.started = YES; [self.player play]; }
    [self restorePauseAd];
    [self scheduleOrientationCheck];
}
/// 导航转场先收起广告，交互返回取消时仍能恢复原实例。
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.fullscreenController) return;
    [self.player pauseForInterruption];
    if (self.isMovingFromParentViewController || self.navigationController.isBeingDismissed) {
        [self.pauseAd hide];
        if (self.fullscreen || self.switchingFullscreen) {
            self.orientationGeneration++;
            self.fullscreen = NO;
            self.fullscreenLayout = NO;
            self.switchingFullscreen = NO;
            [self.navigationController setNavigationBarHidden:NO animated:NO];
            self.navigationController.navigationBar.alpha = 1;
            if (@available(iOS 16.0, *)) [self.navigationController setNeedsUpdateOfSupportedInterfaceOrientations];
        }
    }
}
/// 真正离开导航栈后停止资源，交互返回取消不会误释放。
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.fullscreenController) return;
    if (!self.navigationController || ![self.navigationController.viewControllers containsObject:self]) {
        self.stopped = YES;
        self.orientationGeneration++;
        [self.navigationController setNavigationBarHidden:NO animated:NO];
        self.navigationController.navigationBar.alpha = 1;
        [self.pauseAd reset];
        [self.player stop];
    }
}
/// 失活即停止内容和广告，返回前台不自动恢复视频声音。
- (void)applicationChanged:(NSNotification *)notification {
    self.applicationActive = [notification.name isEqualToString:UIApplicationDidBecomeActiveNotification];
    if (!self.applicationActive) [self.player pauseForInterruption];
    [self.pauseAd setApplicationActive:self.applicationActive];
    if (self.applicationActive) [self restorePauseAd];
    if (self.applicationActive) [self scheduleOrientationCheck];
}
/// 释放通知和媒体资源，避免页面退出后继续播放。
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [self.pauseAd reset];
    [self.player stop];
}
@end
