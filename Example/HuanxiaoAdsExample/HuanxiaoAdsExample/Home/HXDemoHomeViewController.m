#import "HXDemoHomeViewController.h"
#import "HXDemoConfiguration.h"
#import "HXDemoAdViewController.h"
#if DEBUG
#import "HXDemoDiagnosticsViewController.h"
#endif
#import "HXDemoFeedViewController.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoBannerViewController.h"
#import "HXDemoHomeArtwork.h"
#import "HXDemoVideoSceneViewController.h"
#import <HuanxiaoAds/HuanxiaoAds.h>

/// 广告入口卡片，复用文字、图标和点击反馈。
@interface HXDemoEntryButton : UIControl
/// 卡片对应的广告格式。
@property (nonatomic, copy) NSString *format;
/// 创建一个广告入口。
- (instancetype)initWithTitle:(NSString *)title detail:(NSString *)detail image:(UIImage *)image;
@end
@implementation HXDemoEntryButton
/// 使用约束适配不同屏幕和文字大小。
- (instancetype)initWithTitle:(NSString *)title detail:(NSString *)detail image:(UIImage *)image {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.backgroundColor = HXDemoTheme.surfaceColor;
        self.layer.cornerRadius = 20;
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = [NSString stringWithFormat:@"%@，%@", title, detail];
        self.accessibilityTraits = UIAccessibilityTraitButton;
        UIImageView *icon = [[UIImageView alloc] initWithImage:image];
        icon.tintColor = HXDemoTheme.accentColor;
        icon.contentMode = UIViewContentModeScaleAspectFit;
        [icon.widthAnchor constraintEqualToConstant:48].active = YES;
        [icon.heightAnchor constraintEqualToConstant:48].active = YES;
        UILabel *subtitle = [HXDemoTheme label:detail size:13 weight:UIFontWeightRegular];
        subtitle.textColor = HXDemoTheme.secondaryTextColor;
        UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[[HXDemoTheme label:title size:18 weight:UIFontWeightSemibold], subtitle]];
        text.axis = UILayoutConstraintAxisVertical;
        text.spacing = 6;
        UIImageView *chevron = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork iconNamed:@"arrow.right" size:16 color:HXDemoTheme.secondaryTextColor]];
        chevron.tintColor = HXDemoTheme.secondaryTextColor;
        chevron.contentMode = UIViewContentModeScaleAspectFit;
        [chevron.widthAnchor constraintEqualToConstant:12].active = YES;
        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[icon, text, chevron]];
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 16;
        row.userInteractionEnabled = NO;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:row];
        [NSLayoutConstraint activateConstraints:@[
            [row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20],
            [row.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20],
            [row.topAnchor constraintEqualToAnchor:self.topAnchor constant:24],
            [row.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-24]
        ]];
    }
    return self;
}
/// 点击卡片时给出轻量反馈。
- (void)setHighlighted:(BOOL)highlighted {
    if (self.highlighted == highlighted) return;
    [super setHighlighted:highlighted];
    [HXDemoTheme animateView:self changes:^{ self.transform = highlighted ? CGAffineTransformMakeScale(0.98, 0.98) : CGAffineTransformIdentity; }];
}
@end

@interface HXDemoHomeViewController ()
/// 首页 SDK 状态文字。
@property (nonatomic, strong) UILabel *statusLabel;
/// 初始化完成或进行中时禁止重复点击。
@property (nonatomic, strong) UIButton *initializeButton;
@end
@implementation HXDemoHomeViewController
/// 建立四类广告与内容场景入口。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"欢效广告";
    [self addHeading:@"广告接入 Demo" detail:@"从加载到关闭，每一步都看得见。"];
    [self buildSDKStatus];
    [self.contentStack addArrangedSubview:[HXDemoTheme label:@"广告类型" size:19 weight:UIFontWeightSemibold]];
    NSArray *entries = @[
        @[@"splash", @"开屏广告", @"应用启动展示 · 模板 / 自渲染"],
        @[@"interstitial", @"插屏广告", @"页面间展示 · 模板 / 自渲染"],
        @[@"native", @"信息流广告", @"内容内展示 · 模板 / 自渲染"],
        @[@"reward", @"激励视频", @"视频播放 · 奖励回调"]
    ];
    for (NSArray *entry in entries) {
        HXDemoEntryButton *button = [[HXDemoEntryButton alloc] initWithTitle:entry[1] detail:entry[2] image:[HXDemoHomeArtwork iconForFormat:entry[0]]];
        button.format = entry[0];
        button.accessibilityIdentifier = [@"demo.ad." stringByAppendingString:entry[0]];
        [button addTarget:self action:@selector(openAd:) forControlEvents:UIControlEventTouchUpInside];
        [self.contentStack addArrangedSubview:button];
    }
    [self buildFeedScenes];
#if DEBUG
    UIButton *tests = [HXDemoTheme button:@"崩溃测试中心" target:self action:@selector(openDiagnostics)];
    tests.accessibilityIdentifier = @"demo.crashTests";
    [self.contentStack addArrangedSubview:tests];
#endif
    UILabel *version = [HXDemoTheme label:[NSString stringWithFormat:@"HuanxiaoAds SDK %@", HXAdsSDK.sdkVersion] size:12 weight:UIFontWeightMedium];
    version.textColor = HXDemoTheme.secondaryTextColor;
    version.textAlignment = NSTextAlignmentCenter;
    [self.contentStack addArrangedSubview:version];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshStatus) name:HXDemoConfigurationDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshStatus) name:UIApplicationDidBecomeActiveNotification object:nil];
}
/// 内容场景共用既有信息流广告位。
- (void)buildFeedScenes {
    [self.contentStack addArrangedSubview:[HXDemoTheme label:@"内容流场景" size:19 weight:UIFontWeightSemibold]];
    NSArray *scenes = @[
        @[@"feed-list", @"列表信息流", @"城市生活 · 图文阅读与收藏"],
        @[@"feed-waterfall", @"瀑布流信息流", @"发现灵感 · 双列浏览与分页"],
        @[@"feed-banner", @"Banner 轮播", @"精选推荐 · 三秒轮播与横向浏览"],
        @[@"feed-video", @"视频播放", @"横竖屏观看 · 暂停广告与继续播放"]
    ];
    for (NSArray *scene in scenes) {
        HXDemoEntryButton *button = [[HXDemoEntryButton alloc] initWithTitle:scene[1] detail:scene[2] image:[HXDemoHomeArtwork iconForFormat:scene[0]]];
        button.format = scene[0];
        button.accessibilityIdentifier = [@"demo.scene." stringByAppendingString:scene[0]];
        [button addTarget:self action:@selector(openAd:) forControlEvents:UIControlEventTouchUpInside];
        [self.contentStack addArrangedSubview:button];
    }
}
/// SDK 状态和重试操作使用同一块区域。
- (void)buildSDKStatus {
    self.statusLabel = [HXDemoTheme label:@"" size:14 weight:UIFontWeightMedium];
    self.statusLabel.accessibilityIdentifier = @"demo.sdk.status";
    [self.contentStack addArrangedSubview:self.statusLabel];
    self.initializeButton = [HXDemoTheme button:@"初始化 SDK" target:self action:@selector(retryInitialization)];
    self.initializeButton.accessibilityIdentifier = @"demo.sdk.initialize";
    [self.contentStack addArrangedSubview:self.initializeButton];
    [self refreshStatus];
}
/// 返回首页时同步最新状态。
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStatus];
}
/// 状态变化以淡入淡出衔接。
- (void)refreshStatus {
    HXDemoConfiguration *configuration = HXDemoConfiguration.sharedConfiguration;
    BOOL ready = configuration.ready;
    BOOL initializing = configuration.initializing;
    self.initializeButton.enabled = !ready && !initializing;
    NSString *title = ready ? @"初始化已完成" : (initializing ? @"初始化中…" : @"初始化 SDK");
    if (![self.initializeButton.currentTitle isEqualToString:title]) {
        [HXDemoTheme transitionView:self.initializeButton changes:^{ [self.initializeButton setTitle:title forState:UIControlStateNormal]; }];
    }
    NSString *status = configuration.initializationStatus;
    if ([self.statusLabel.text isEqualToString:status]) return;
    [HXDemoTheme transitionView:self.statusLabel changes:^{ self.statusLabel.text = status; }];
}
/// 只有未完成且没有正在执行的请求时才允许重试。
- (void)retryInitialization {
    HXDemoConfiguration *configuration = HXDemoConfiguration.sharedConfiguration;
    if (!configuration.ready && !configuration.initializing) [configuration initializeSDK];
    [self refreshStatus];
}
/// 通过系统导航动画打开广告演示。
- (void)openAd:(HXDemoEntryButton *)sender {
    if ([sender.format isEqualToString:@"feed-video"]) {
        [self.navigationController pushViewController:[HXDemoVideoSceneViewController new] animated:YES];
        return;
    }
    if ([sender.format isEqualToString:@"feed-banner"]) {
        [self.navigationController pushViewController:[HXDemoBannerViewController new] animated:YES];
        return;
    }
    if ([sender.format hasPrefix:@"feed-"]) {
        [self.navigationController pushViewController:[[HXDemoFeedViewController alloc] initWithWaterfall:[sender.format isEqualToString:@"feed-waterfall"]] animated:YES];
        return;
    }
    [self.navigationController pushViewController:[[HXDemoAdViewController alloc] initWithFormat:sender.format] animated:YES];
}
#if DEBUG
/// 真机运行和归档打包都只在 Debug 编译测试入口。
- (void)openDiagnostics {
    [self.navigationController pushViewController:[HXDemoDiagnosticsViewController new] animated:YES];
}
#endif
@end
