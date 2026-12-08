#import "HXDemoBaseViewController.h"
#import "HXDemoDialogViewController.h"

@interface HXDemoBaseViewController ()
/// 统一的纵向内容区。
@property (nonatomic, strong, readwrite) UIStackView *contentStack;
/// 内容超出屏幕时滚动。
@property (nonatomic, strong, readwrite) UIScrollView *scrollView;
/// 初次布局和离屏期间保持关闭。
@property (nonatomic, readwrite) BOOL contentAnimationsEnabled;
@end

@implementation HXDemoBaseViewController
/// 建立白底页面和安全区布局。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    self.view.tintColor = HXDemoTheme.accentColor;
    self.scrollView = [UIScrollView new];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.scrollView.alwaysBounceVertical = YES;
    self.contentStack = [UIStackView new];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 16;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.scrollView];
    [self.scrollView addSubview:self.contentStack];
    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:20],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-28],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.leadingAnchor constant:20],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.trailingAnchor constant:-20],
        [self.contentStack.widthAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.widthAnchor constant:-40]
    ]];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:)
        name:UIKeyboardWillChangeFrameNotification object:nil];
}
/// 系统负责入场动画，此时不叠加内容动画。
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.contentAnimationsEnabled = NO;
}
/// 页面已完整展示，可以响应局部交互动效。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.contentAnimationsEnabled = YES;
}
/// 离屏回调只更新数据，不再驱动页面布局动画。
- (void)viewWillDisappear:(BOOL)animated {
    self.contentAnimationsEnabled = NO;
    [super viewWillDisappear:animated];
}
/// 先建立稳定布局，再过渡到新的内容尺寸。
- (void)updateContent:(void (^)(void))changes {
    if (![HXDemoTheme canAnimateView:self.view]) {
        [UIView performWithoutAnimation:changes];
        [self.view setNeedsLayout];
        return;
    }
    [self.view layoutIfNeeded];
    [HXDemoTheme animateView:self.view changes:^{ changes(); [self.view layoutIfNeeded]; }];
}
/// 键盘变化时调整滚动区，避免挡住输入框。
- (void)keyboardChanged:(NSNotification *)notification {
    if (!self.contentAnimationsEnabled || !self.view.window) return;
    CGRect frame = [self.view convertRect:[notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
    CGFloat overlap = MAX(0, CGRectGetMaxY(self.scrollView.frame) - CGRectGetMinY(frame));
    NSTimeInterval duration = [notification.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    [UIView animateWithDuration:duration animations:^{
        self.scrollView.contentInset = UIEdgeInsetsMake(0, 0, overlap, 0);
        self.scrollView.scrollIndicatorInsets = self.scrollView.contentInset;
    }];
}
/// 标题和说明遵守同一排版。
- (void)addHeading:(NSString *)title detail:(NSString *)detail {
    [self.contentStack addArrangedSubview:[HXDemoTheme label:title size:30 weight:UIFontWeightBold]];
    UILabel *label = [HXDemoTheme label:detail size:14 weight:UIFontWeightRegular];
    label.textColor = HXDemoTheme.secondaryTextColor;
    [self.contentStack addArrangedSubview:label];
}
/// 当前没有弹窗时展示提示。
- (void)showMessage:(NSString *)message {
    [[HXDemoDialogViewController messageWithTitle:@"提示" message:message] presentFrom:self];
}
/// 退出页面后移除监听。
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
@end
