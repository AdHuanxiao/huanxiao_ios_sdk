#import "HXDemoAdViewController.h"
#import "HXDemoAdSession.h"
#import "HXDemoLifecycleView.h"
#import "HXDemoConfiguration.h"
#import "HXDemoTheme.h"

/// 在广告自身完成布局后同步高度，避免旋转时读取旧尺寸。
@interface HXDemoAdHostView : UIView
/// 当前挂载的广告，由视图层级持有。
@property (nonatomic, weak) UIView *contentView;
/// 只回传尺寸，不在布局期间启动动画。
@property (nonatomic, copy) void (^onHeightChange)(CGFloat height);
@end

@implementation HXDemoAdHostView
/// 子视图按容器最终宽度完成布局，再通知页面调整高度。
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *content = self.contentView;
    CGFloat width = self.bounds.size.width;
    if (self.hidden || !content || width <= 0) return;
    if (fabs(content.bounds.size.width - width) > 0.5) {
        content.frame = CGRectMake(0, 0, width, content.bounds.size.height);
    }
    [content setNeedsLayout];
    [content layoutIfNeeded];
    CGFloat height = content.bounds.size.height;
    if (isfinite(height) && height > 0 && self.onHeightChange) self.onHeightChange(height);
}
@end

@interface HXDemoAdViewController () <UITextFieldDelegate>
/// 当前广告类型。
@property (nonatomic, copy) NSString *format;
/// 对应配置文件的广告位键。
@property (nonatomic, copy) NSArray<NSString *> *placementKeys;
/// 选择当前开放的广告位模式。
@property (nonatomic, strong) UISegmentedControl *modeControl;
/// 本次请求的广告代码位。
@property (nonatomic, strong) UITextField *placementField;
/// 加载入口，加载中禁用重复请求。
@property (nonatomic, strong) UIButton *loadButton;
/// 加载成功后独立展示。
@property (nonatomic, strong) UIButton *showButton;
/// 主动取消或关闭广告。
@property (nonatomic, strong) UIButton *closeButton;
/// 视频静音设置，下一次请求生效。
@property (nonatomic, strong) UISwitch *muteSwitch;
/// 自渲染信息流使用媒体播放器。
@property (nonatomic, strong) UISwitch *videoSwitch;
/// 开屏点击转化后是否由 SDK 自动关闭广告。
@property (nonatomic, strong) UISwitch *closeOnClickSwitch;
/// 当前会话阶段。
@property (nonatomic, strong) UILabel *statusLabel;
/// 本轮生命周期时间线。
@property (nonatomic, strong) HXDemoLifecycleView *lifecycle;
/// 信息流实际展示区域。
@property (nonatomic, strong) HXDemoAdHostView *nativeHost;
/// 随 SDK 推荐高度更新。
@property (nonatomic, strong) NSLayoutConstraint *hostHeight;
/// 在离开导航栈后终止会话，取消手势返回不受影响。
@property (nonatomic) BOOL leavingPage;
/// 当前请求，关闭后才允许新建。
@property (nonatomic, strong) HXDemoAdSession *session;
@end

@implementation HXDemoAdViewController

/// 保存入口类型，界面按类型选择广告位配置。
- (instancetype)initWithFormat:(NSString *)format {
    self = [super init];
    if (self) _format = [format copy];
    return self;
}

/// 建立参数、操作、状态及生命周期四个区域。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"demo.ad.page";
    self.title = @{@"splash":@"开屏广告", @"interstitial":@"插屏广告", @"native":@"信息流广告", @"reward":@"激励视频"}[self.format] ?: @"广告接入";
    [self addHeading:self.title detail:@"加载 → 就绪 → 展示 → 交互 → 关闭\n每一步均记录实际调用与 SDK 回调。"];
    [self buildConfiguration];
    [self buildActions];
    self.statusLabel = [HXDemoTheme label:@"待加载" size:18 weight:UIFontWeightSemibold];
    self.statusLabel.accessibilityIdentifier = @"ad.status";
    [self.contentStack addArrangedSubview:self.statusLabel];
    [self buildNativeHost];
    [self.contentStack addArrangedSubview:[HXDemoTheme label:@"生命周期" size:20 weight:UIFontWeightSemibold]];
    self.lifecycle = [HXDemoLifecycleView new];
    [self.contentStack addArrangedSubview:self.lifecycle];
    [self.contentStack addArrangedSubview:[HXDemoTheme button:@"清空记录" target:self action:@selector(clearLog)]];
    [self applyConfiguredPlacement];
    [self updateState];
}

/// 配置模式只选择广告位，实际渲染方式以服务端返回为准。
- (void)buildConfiguration {
    NSArray *titles;
    if ([self.format isEqualToString:@"native"]) {
        // 行为激励入口暂不展示，配置与接入逻辑保留。
        self.placementKeys = @[@"native", @"nativeCustom"];
        titles = @[@"模板位", @"自渲染位"];
    } else if ([self.format isEqualToString:@"reward"]) {
        self.placementKeys = @[@"reward"];
        titles = @[];
    } else {
        self.placementKeys = @[self.format, [self.format stringByAppendingString:@"Custom"]];
        titles = @[@"模板位", @"自渲染位"];
    }
    if (titles.count > 1) {
        self.modeControl = [[UISegmentedControl alloc] initWithItems:titles];
        self.modeControl.selectedSegmentIndex = 0;
        self.modeControl.selectedSegmentTintColor = HXDemoTheme.accentColor;
        [self.modeControl setTitleTextAttributes:@{NSForegroundColorAttributeName:UIColor.whiteColor} forState:UIControlStateSelected];
        [self.modeControl addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
        [self.contentStack addArrangedSubview:self.modeControl];
    }
    [self.contentStack addArrangedSubview:[HXDemoTheme label:@"广告代码位" size:14 weight:UIFontWeightMedium]];
    self.placementField = [HXDemoTheme placementField:@"在配置文件填写，或在此输入"];
    self.placementField.delegate = self;
    self.placementField.accessibilityIdentifier = @"ad.slot";
    [self.contentStack addArrangedSubview:self.placementField];
    NSString *placementHint = [self.format isEqualToString:@"reward"]
        ? @"默认读取激励视频配置位；手动修改后用于下一次请求。"
        : @"默认读取所选类型的配置位；手动修改后用于下一次请求。自渲染模式由服务端决定。";
    [self.contentStack addArrangedSubview:[HXDemoTheme label:placementHint size:12 weight:UIFontWeightRegular]];
    self.muteSwitch = [self addSwitch:@"视频静音" enabled:YES];
    if ([self.format isEqualToString:@"native"]) self.videoSwitch = [self addSwitch:@"自渲染使用媒体播放器" enabled:NO];
    if ([self.format isEqualToString:@"splash"]) {
        self.closeOnClickSwitch = [self addSwitch:@"点击后关闭广告" enabled:NO];
        self.closeOnClickSwitch.accessibilityIdentifier = @"ad.closeOnClick";
        [self.contentStack addArrangedSubview:[HXDemoTheme label:@"默认不自动关闭；开启后不影响跳转和点击上报。" size:12 weight:UIFontWeightRegular]];
    }
}

/// 统一开关行，原生控件自带状态动画。
- (UISwitch *)addSwitch:(NSString *)title enabled:(BOOL)enabled {
    UILabel *label = [HXDemoTheme label:title size:14 weight:UIFontWeightRegular];
    UISwitch *toggle = [UISwitch new];
    toggle.on = enabled;
    toggle.onTintColor = HXDemoTheme.accentColor;
    toggle.accessibilityLabel = title;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[label, toggle]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    [self.contentStack addArrangedSubview:row];
    return toggle;
}

/// 操作按钮复用公共主题与按压动画。
- (void)buildActions {
    self.loadButton = [HXDemoTheme button:@"加载广告" target:self action:@selector(loadAd)];
    self.showButton = [HXDemoTheme button:@"展示广告" target:self action:@selector(showAd)];
    self.closeButton = [HXDemoTheme button:@"关闭 / 取消" target:self action:@selector(closeAd)];
    self.loadButton.accessibilityIdentifier = @"ad.load";
    self.showButton.accessibilityIdentifier = @"ad.show";
    self.closeButton.accessibilityIdentifier = @"ad.close";
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[self.loadButton, self.showButton]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 12;
    [self.contentStack addArrangedSubview:row];
    [self.contentStack addArrangedSubview:self.closeButton];
}

/// 信息流容器初始隐藏，用户展示后平滑展开。
- (void)buildNativeHost {
    self.nativeHost = [HXDemoAdHostView new];
    self.nativeHost.hidden = YES;
    self.nativeHost.clipsToBounds = YES;
    self.nativeHost.layer.cornerRadius = 16;
    self.hostHeight = [self.nativeHost.heightAnchor constraintEqualToConstant:1];
    self.hostHeight.priority = 999;
    self.hostHeight.active = YES;
    __weak typeof(self) weakSelf = self;
    // 高度变化只更新约束，由当前 UIKit 布局流程收敛。
    self.nativeHost.onHeightChange = ^(CGFloat height) {
        typeof(self) self = weakSelf;
        if (self && fabs(self.hostHeight.constant - height) > 0.5) self.hostHeight.constant = height;
    };
    [self.contentStack addArrangedSubview:self.nativeHost];
}

/// 没有模式切换时直接使用唯一配置位。
- (NSString *)selectedPlacementKey { return self.modeControl ? self.placementKeys[MAX(0, self.modeControl.selectedSegmentIndex)] : self.placementKeys.firstObject; }
/// 从配置和本地覆盖值读取默认代码位。
- (void)applyConfiguredPlacement { self.placementField.text = [[HXDemoConfiguration sharedConfiguration] placementForFormat:self.selectedPlacementKey]; }

/// 模式切换不发送网络请求，淡入新的默认值。
- (void)modeChanged {
    [HXDemoTheme transitionView:self.placementField changes:^{ [self applyConfiguredPlacement]; }];
}

/// 输入校验通过后新建一轮广告，所有页面复用同一会话实现。
- (void)loadAd {
    if ([@[@"加载中", @"已就绪", @"展示中", @"已曝光", @"关闭中"] containsObject:self.session.state ?: @""]) return;
    [self.view endEditing:YES];
    HXDemoConfiguration *config = HXDemoConfiguration.sharedConfiguration;
    if (![config setPlacement:self.placementField.text ?: @"" forFormat:self.selectedPlacementKey] || ![config placementForFormat:self.selectedPlacementKey].length) {
        [self showMessage:@"请填写有效的广告代码位"];
        return;
    }
    if (!config.ready) {
        [self showMessage:[NSString stringWithFormat:@"SDK 尚未就绪：%@。请填写 Info.plist，并在首页初始化 SDK。", config.initializationStatus]];
        return;
    }
    [self.view layoutIfNeeded];
    self.session = [[HXDemoAdSession alloc] initWithFormat:self.format placement:[config placementForFormat:self.selectedPlacementKey] presenter:self size:CGSizeMake(self.contentStack.bounds.size.width, self.view.bounds.size.height)];
    self.session.muted = self.muteSwitch.on;
    self.session.closeAdAfterClick = self.closeOnClickSwitch.on;
    self.session.customVideo = self.videoSwitch.on;
    self.session.actReward = [self.selectedPlacementKey isEqualToString:@"nativeReward"];
    __weak typeof(self) weakSelf = self;
    self.session.onEvent = ^(NSString *event, NSString *detail) { [weakSelf.lifecycle appendEvent:event detail:detail]; };
    self.session.onChange = ^{ [weakSelf updateState]; };
    [self.lifecycle appendEvent:@"新一轮请求" detail:self.selectedPlacementKey];
    [self.session load];
}

/// 展示由会话检查有效期与页面可见性。
- (void)showAd { [self.session show]; }
/// 关闭当前请求或广告，不据此推断奖励。
- (void)closeAd { [self.session close]; }
/// 清空界面记录，不修改 SDK 状态。
- (void)clearLog { [self.lifecycle clear]; }
/// 输入完成后平滑收起键盘。
- (BOOL)textFieldShouldReturn:(UITextField *)textField { [textField resignFirstResponder]; return YES; }

/// 阶段驱动控件状态，避免重复加载与重复展示。
- (void)updateState {
    NSString *state = self.session.state ?: @"待加载";
    BOOL active = [@[@"加载中", @"已就绪", @"展示中", @"已曝光", @"关闭中"] containsObject:state];
    self.loadButton.enabled = !active;
    self.showButton.enabled = self.session.ready;
    self.closeButton.enabled = active && ![state isEqualToString:@"关闭中"];
    self.placementField.enabled = !active;
    self.modeControl.enabled = !active;
    self.muteSwitch.enabled = !active;
    self.videoSwitch.enabled = !active;
    self.closeOnClickSwitch.enabled = !active;
    if (![self.statusLabel.text isEqualToString:state]) [HXDemoTheme transitionView:self.statusLabel changes:^{ self.statusLabel.text = state; }];
    [self updateNativeView];
}

/// 信息流实际挂载后由 SDK 判断曝光，页面不手动补报。
- (void)updateNativeView {
    BOOL visible = [@[@"展示中", @"已曝光"] containsObject:self.session.state ?: @""] && self.session.adView;
    UIView *adView = visible ? self.session.adView : nil;
    CGFloat height = visible ? MAX(1, adView.bounds.size.height) : 1;
    BOOL changed = self.nativeHost.contentView != adView || self.nativeHost.hidden == visible || fabs(self.hostHeight.constant - height) > 0.5;
    if (!changed) return;
    [self updateContent:^{
        if (adView && adView.superview != self.nativeHost) {
            [self.nativeHost addSubview:adView];
            adView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        }
        self.nativeHost.contentView = adView;
        self.hostHeight.constant = height;
        self.nativeHost.hidden = !visible;
        [self.nativeHost setNeedsLayout];
    }];
}

/// 记录真实离栈意图，系统广告或落地页覆盖不算退出。
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.leavingPage = self.isMovingFromParentViewController || self.isBeingDismissed || self.navigationController.isBeingDismissed;
}
/// 取消交互返回后恢复页面状态。
- (void)viewDidAppear:(BOOL)animated { [super viewDidAppear:animated]; self.leavingPage = NO; }

/// 离开页面后结束广告；覆盖落地页时不误关闭。
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.leavingPage || !self.navigationController) [self.session close];
}
/// 页面销毁后不再更新 UI。
- (void)dealloc { _session.onEvent = nil; _session.onChange = nil; [_session close]; }
@end
