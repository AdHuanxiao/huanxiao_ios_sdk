#import "HXDemoDiagnosticsViewController.h"
#if DEBUG
#import "HXDemoDialogViewController.h"
#import "HXDemoTheme.h"
#import "DemoCrashTestRunner.h"
#import "DemoCrashAdTestViewController.h"
#import <HuanxiaoAds/HuanxiaoAds.h>

@interface HXDemoDiagnosticsViewController ()
/// 异常操作执行器。
@property (nonatomic, strong) DemoCrashTestRunner *runner;
/// 最近一次操作结果。
@property (nonatomic, copy) NSString *lastResult;
/// 防止重复安排真实崩溃。
@property (nonatomic) BOOL fatalScheduled;
/// SDK 状态与测试结果。
@property (nonatomic, strong) UILabel *statusLabel;
/// 本地结果详情。
@property (nonatomic, strong) UILabel *resultLabel;
/// 五个 Demo 异常测试入口。
@property (nonatomic, copy) NSArray<UIButton *> *scenarioButtons;
@end

@implementation HXDemoDiagnosticsViewController
/// 按捕获异常与真实崩溃分组展示。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"崩溃测试";
    self.view.accessibilityIdentifier = @"crash.testPage";
    if (!self.runner) self.runner = [[DemoCrashTestRunner alloc] initWithSDK:HXAdsSDK.sharedInstance];
    self.lastResult = @"尚未执行测试。测试编号仅用于本地日志关联。";
    [self buildScenarios];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshStatus)
        name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshStatus)
        name:@"HXDemoConfigurationDidChangeNotification" object:nil];
    [self refreshStatus];
}

/// 创建状态卡片和分组操作。
- (void)buildScenarios {
    [self addHeading:@"验证异常保护" detail:@"捕获异常检查 Demo 是否继续运行；真实崩溃检查重启后的补报。"];
    self.statusLabel = [HXDemoTheme label:@"" size:17 weight:UIFontWeightSemibold];
    self.statusLabel.accessibilityIdentifier = @"crash.sdkStatus";
    [self.contentStack addArrangedSubview:self.statusLabel];
    [self.contentStack addArrangedSubview:[HXDemoTheme button:@"刷新 SDK 状态" target:self action:@selector(refreshStatus)]];
    self.resultLabel = [HXDemoTheme label:self.lastResult size:13 weight:UIFontWeightRegular];
    self.resultLabel.accessibilityIdentifier = @"crash.result";
    [self.contentStack addArrangedSubview:self.resultLabel];
    [self addHeading:@"SDK 捕获异常" detail:@"展示与转化测试需要加载真实广告；执行结果不代表服务端已收到上报。"];
    NSArray *names = @[@"初始化入口异常", @"广告展示异常", @"广告点击转化异常", @"媒体主线程崩溃", @"媒体后台线程崩溃"];
    NSArray *identifiers = @[@"crash.initialization", @"crash.adDisplay", @"crash.adConversion", @"crash.hostUncaught", @"crash.hostBackground"];
    self.scenarioButtons = @[];
    for (NSUInteger index = 0; index < names.count; index++) {
        if (index == 3) [self addHeading:@"真实崩溃" detail:@"确认后 Demo 将退出。SDK 自动本地记录，重启并完成 SDK 初始化后补报；媒体无需手动上报。"];
        UIButton *button = [HXDemoTheme button:names[index] target:self action:@selector(selectScenario:)];
        button.tag = index;
        button.accessibilityIdentifier = identifiers[index];
        self.scenarioButtons = [self.scenarioButtons arrayByAddingObject:button];
        [self.contentStack addArrangedSubview:button];
    }
}
/// 返回页面时重新读取 SDK 状态。
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStatus];
}
/// 更新结果时保持卡片布局平滑。
- (void)refreshStatus {
    if (!self.isViewLoaded) return;
    for (UIButton *button in self.scenarioButtons) {
        button.enabled = !self.fatalScheduled;
    }
    NSString *status = self.runner.isReady ? @"SDK 已初始化 · 可以测试" : @"等待 SDK 初始化成功";
    if ([self.statusLabel.text isEqualToString:status] && [self.resultLabel.text isEqualToString:self.lastResult]) return;
    [self updateContent:^{ self.statusLabel.text = status; self.resultLabel.text = self.lastResult; }];
}
/// 未就绪时说明原因；危险操作先确认。
- (void)selectScenario:(UIButton *)sender {
    if (self.fatalScheduled || sender.tag < 0 || sender.tag >= self.scenarioButtons.count) return;
    if (!self.runner.isReady) { [self showMessage:@"请先完成 SDK 初始化，再进行异常测试。"]; return; }
    if (sender.tag == 0) { [self runInitialization]; return; }
    if (sender.tag < 3) {
        [self.navigationController pushViewController:[[DemoCrashAdTestViewController alloc]
            initWithScenario:sender.tag == 1 ? DemoCrashAdScenarioDisplay : DemoCrashAdScenarioConversion] animated:YES];
        return;
    }
    NSArray *scenarios = @[@(DemoCrashTestScenarioHostUncaught), @(DemoCrashTestScenarioHostBackgroundThread)];
    [self confirmFatalScenario:[scenarios[sender.tag - 3] integerValue]];
}
/// 记录真实初始化边界测试的本地结果。
- (void)runInitialization {
    NSString *identifier = NSUUID.UUID.UUIDString;
    BOOL passed = [self.runner runCaughtScenario:DemoCrashTestScenarioInitializationCaught identifier:identifier];
    self.lastResult = [NSString stringWithFormat:@"编号：%@\n%@", identifier,
        passed ? @"异常已触发，Demo 已继续执行。请核对控制台与 hx_caught 记录。" : @"测试未完成，请检查 SDK 状态与控制台。"];
    [self refreshStatus];
}
/// 确认后只触发 Demo 异常，SDK 自动收集并补报。
- (void)confirmFatalScenario:(DemoCrashTestScenario)scenario {
    NSString *message = @"Demo 代码将执行真实数组越界，应用会退出。SDK 自动本地记录，重启并完成 SDK 初始化后以 host_carsh 补报，媒体无需手动上报。触发不代表服务端已收到。";
    __weak typeof(self) weakSelf = self;
    // 重复确认及状态失效都由执行器和本页再次拦截。
    HXDemoDialogViewController *dialog = [HXDemoDialogViewController confirmWithTitle:@"确认执行真实崩溃" message:message confirmTitle:@"模拟崩溃" destructive:YES onConfirm:^{
        typeof(self) self = weakSelf;
        if (!self || self.fatalScheduled) return;
        NSString *identifier = NSUUID.UUID.UUIDString;
        self.fatalScheduled = [self.runner scheduleFatalScenario:scenario identifier:identifier];
        self.lastResult = [NSString stringWithFormat:@"编号：%@\n%@", identifier,
            self.fatalScheduled ? @"已安排真实崩溃；重启后核对补报。" : @"未安排崩溃，请检查初始化状态及 Debug 入口。"];
        [self refreshStatus];
    }];
    [dialog presentFrom:self];
}
/// 退出后移除状态监听。
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
@end
#endif
