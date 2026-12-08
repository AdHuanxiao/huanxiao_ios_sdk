#import "HXDemoDialogViewController.h"
#import "HXDemoTheme.h"

@implementation HXDemoDialogAction
/// 操作项创建后只读，回调由弹窗统一安排。
+ (instancetype)actionWithTitle:(NSString *)title style:(HXDemoDialogActionStyle)style handler:(void (^)(void))handler {
    HXDemoDialogAction *action = [self new];
    action->_title = [title copy];
    action->_style = style;
    action->_handler = [handler copy];
    return action;
}
@end

@interface HXDemoDialogViewController () <UIViewControllerTransitioningDelegate, UITextFieldDelegate>
/// 卡片标题。
@property (nonatomic, copy) NSString *heading;
/// 说明文字。
@property (nonatomic, copy) NSString *message;
/// 不可变操作列表。
@property (nonatomic, copy) NSArray<HXDemoDialogAction *> *actions;
/// 取消或关闭按钮的文案。
@property (nonatomic, copy) NSString *cancelTitle;
/// 输入模式的初始值。
@property (nonatomic, copy) NSString *initialValue;
/// 输入提示文字。
@property (nonatomic, copy) NSString *placeholder;
/// 是否需要输入区。
@property (nonatomic) BOOL inputMode;
/// 校验返回的错误直接显示在卡片内。
@property (nonatomic, copy) NSString * _Nullable (^validator)(NSString *value);
/// 校验通过并退出后的提交回调。
@property (nonatomic, copy) void (^onSubmit)(NSString *value);
/// 独立遮罩，不改变下层页面的缩放。
@property (nonatomic, strong) UIView *dimmingView;
/// 白色内容卡片。
@property (nonatomic, strong) UIView *cardView;
/// 长菜单和键盘场景可滚动。
@property (nonatomic, strong) UIScrollView *scrollView;
/// 顺序排布标题、输入与操作。
@property (nonatomic, strong) UIStackView *stack;
/// 统一的自定义输入框。
@property (nonatomic, strong) UITextField *inputField;
/// 输入校验错误。
@property (nonatomic, strong) UILabel *errorLabel;
/// 键盘变化时调整可用区域。
@property (nonatomic, strong) NSLayoutConstraint *scrollBottom;
/// 开始关闭后禁止重复提交。
@property (nonatomic) BOOL finishing;
@end

/// 仅对弹窗卡片做轻量过渡，底层页面保持原位。
@interface HXDemoDialogAnimator : NSObject <UIViewControllerAnimatedTransitioning>
/// 区分展示与退出。
@property (nonatomic) BOOL presenting;
@end

@implementation HXDemoDialogViewController

/// 菜单统一提供取消入口。
+ (instancetype)menuWithTitle:(NSString *)title message:(NSString *)message actions:(NSArray<HXDemoDialogAction *> *)actions {
    HXDemoDialogViewController *dialog = [self new];
    dialog.heading = title;
    dialog.message = message ?: @"";
    dialog.actions = [actions copy];
    dialog.cancelTitle = @"取消";
    return dialog;
}

/// 危险操作只在明确点击确认后执行。
+ (instancetype)confirmWithTitle:(NSString *)title message:(NSString *)message confirmTitle:(NSString *)confirmTitle destructive:(BOOL)destructive onConfirm:(void (^)(void))onConfirm {
    HXDemoDialogAction *action = [HXDemoDialogAction actionWithTitle:confirmTitle
        style:destructive ? HXDemoDialogActionStyleDestructive : HXDemoDialogActionStylePrimary handler:onConfirm];
    return [self menuWithTitle:title message:message actions:@[action]];
}

/// 输入值在提交时校验，失败后保留现场。
+ (instancetype)inputWithTitle:(NSString *)title message:(NSString *)message initialValue:(NSString *)value placeholder:(NSString *)placeholder confirmTitle:(NSString *)confirmTitle validator:(NSString * (^)(NSString *))validator onSubmit:(void (^)(NSString *))onSubmit {
    HXDemoDialogViewController *dialog = [self menuWithTitle:title message:message actions:@[]];
    dialog.inputMode = YES;
    dialog.initialValue = value ?: @"";
    dialog.placeholder = placeholder;
    dialog.validator = validator;
    dialog.onSubmit = onSubmit;
    dialog.actions = @[[HXDemoDialogAction actionWithTitle:confirmTitle style:HXDemoDialogActionStylePrimary handler:nil]];
    return dialog;
}

/// 提示仅保留一个明确的关闭按钮。
+ (instancetype)messageWithTitle:(NSString *)title message:(NSString *)message {
    HXDemoDialogViewController *dialog = [self menuWithTitle:title message:message actions:@[]];
    dialog.cancelTitle = @"知道了";
    return dialog;
}

/// 使用透明全屏容器承载自定义过渡。
- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _keyboardType = UIKeyboardTypeASCIICapable;
        self.modalPresentationStyle = UIModalPresentationOverFullScreen;
        self.transitioningDelegate = self;
    }
    return self;
}

/// 避免与现有系统页面或广告展示冲突。
- (void)presentFrom:(UIViewController *)presenter {
    if (!presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed) return;
    [presenter presentViewController:self animated:YES completion:nil];
}

/// 初始化遮罩、滚动卡片和操作区。
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.view.backgroundColor = UIColor.clearColor;
    self.view.accessibilityIdentifier = @"dialog.root";
    self.view.accessibilityViewIsModal = YES;
    self.dimmingView = [UIView new];
    self.dimmingView.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.32];
    self.dimmingView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.dimmingView.frame = self.view.bounds;
    [self.view addSubview:self.dimmingView];
    [self buildCard];
    [self buildContents];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(backgroundTapped:)];
    tap.cancelsTouchesInView = NO;
    [self.view addGestureRecognizer:tap];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];
}

/// 卡片可垂直滚动，宽屏限制宽度，窄屏保留安全边距。
- (void)buildCard {
    self.scrollView = [UIScrollView new];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    UIView *content = [UIView new];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    self.cardView = [UIView new];
    self.cardView.translatesAutoresizingMaskIntoConstraints = NO;
    self.cardView.backgroundColor = UIColor.whiteColor;
    self.cardView.layer.cornerRadius = 24;
    self.cardView.layer.cornerCurve = kCACornerCurveContinuous;
    [self.view addSubview:self.scrollView];
    [self.scrollView addSubview:content];
    [content addSubview:self.cardView];
    self.scrollBottom = [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-20];
    NSLayoutConstraint *width = [self.cardView.widthAnchor constraintEqualToAnchor:content.widthAnchor];
    width.priority = 999;
    NSLayoutConstraint *height = [content.heightAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.heightAnchor];
    height.priority = UILayoutPriorityDefaultLow;
    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:20], self.scrollBottom,
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [content.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor],
        [content.leadingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.trailingAnchor],
        [content.widthAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.widthAnchor],
        [content.heightAnchor constraintGreaterThanOrEqualToAnchor:self.scrollView.frameLayoutGuide.heightAnchor], height,
        [self.cardView.centerXAnchor constraintEqualToAnchor:content.centerXAnchor],
        [self.cardView.centerYAnchor constraintEqualToAnchor:content.centerYAnchor], width,
        [self.cardView.widthAnchor constraintLessThanOrEqualToConstant:420],
        [self.cardView.topAnchor constraintGreaterThanOrEqualToAnchor:content.topAnchor constant:4],
        [self.cardView.bottomAnchor constraintLessThanOrEqualToAnchor:content.bottomAnchor constant:-4]
    ]];
}

/// 文案、输入和操作使用相同的垂直间距。
- (void)buildContents {
    self.stack = [UIStackView new];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = 12;
    self.stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.cardView addSubview:self.stack];
    [NSLayoutConstraint activateConstraints:@[
        [self.stack.topAnchor constraintEqualToAnchor:self.cardView.topAnchor constant:24],
        [self.stack.bottomAnchor constraintEqualToAnchor:self.cardView.bottomAnchor constant:-20],
        [self.stack.leadingAnchor constraintEqualToAnchor:self.cardView.leadingAnchor constant:20],
        [self.stack.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor constant:-20]
    ]];
    UILabel *title = [HXDemoTheme label:self.heading size:21 weight:UIFontWeightSemibold];
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    [self.stack addArrangedSubview:title];
    if (self.message.length) {
        UILabel *message = [HXDemoTheme label:self.message size:14 weight:UIFontWeightRegular];
        message.textColor = HXDemoTheme.secondaryTextColor;
        [self.stack addArrangedSubview:message];
    }
    if (self.inputMode) [self buildInput];
    for (NSUInteger index = 0; index < self.actions.count; index++) {
        HXDemoDialogAction *action = self.actions[index];
        UIButton *button = [HXDemoTheme button:action.title target:self action:@selector(actionTapped:)];
        button.tag = index;
        [self styleButton:button actionStyle:action.style];
        [self.stack addArrangedSubview:button];
    }
    UIButton *cancel = [HXDemoTheme button:self.cancelTitle target:self action:@selector(cancelTapped)];
    cancel.accessibilityIdentifier = @"dialog.cancel";
    [self styleButton:cancel actionStyle:self.actions.count ? HXDemoDialogActionStyleNormal : HXDemoDialogActionStylePrimary];
    [self.stack addArrangedSubview:cancel];
}

/// 普通菜单用浅底，主要操作用蓝底，危险操作用红字明确区分。
- (void)styleButton:(UIButton *)button actionStyle:(HXDemoDialogActionStyle)style {
    if (style == HXDemoDialogActionStylePrimary) return;
    button.backgroundColor = HXDemoTheme.surfaceColor;
    [button setTitleColor:style == HXDemoDialogActionStyleDestructive ? UIColor.systemRedColor : UIColor.blackColor forState:UIControlStateNormal];
    button.titleLabel.numberOfLines = 0;
}

/// 输入区保留键盘返回提交和行内错误。
- (void)buildInput {
    self.inputField = [HXDemoTheme placementField:self.placeholder];
    self.inputField.text = self.initialValue;
    self.inputField.keyboardType = self.keyboardType;
    self.inputField.returnKeyType = UIReturnKeyDone;
    self.inputField.delegate = self;
    self.inputField.accessibilityIdentifier = @"dialog.input";
    [self.inputField addTarget:self action:@selector(inputChanged) forControlEvents:UIControlEventEditingChanged];
    [self.stack addArrangedSubview:self.inputField];
    self.errorLabel = [HXDemoTheme label:@"" size:12 weight:UIFontWeightRegular];
    self.errorLabel.textColor = UIColor.systemRedColor;
    self.errorLabel.hidden = YES;
    [self.stack addArrangedSubview:self.errorLabel];
}

/// 卡片进入后再弹键盘，避免与首次布局争用动画。
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.inputMode) [self.inputField becomeFirstResponder];
    else UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.stack.arrangedSubviews.firstObject);
}

/// 键盘只压缩弹窗可用区域，长内容仍可滚动。
- (void)keyboardChanged:(NSNotification *)notification {
    if (!self.view.window || self.finishing) return;
    CGRect frame = [self.view convertRect:[notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
    CGFloat safeBottom = CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom;
    CGFloat overlap = CGRectIntersectsRect(frame, self.view.bounds) ? MAX(0, safeBottom - CGRectGetMinY(frame)) : 0;
    self.scrollBottom.constant = -20 - overlap;
    NSTimeInterval duration = [notification.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    // 跟随系统键盘时长，输入框滚到可见区域。
    [UIView animateWithDuration:duration animations:^{ [self.view layoutIfNeeded]; } completion:^(BOOL finished) {
        if (self.inputField.isFirstResponder) [self.scrollView scrollRectToVisible:[self.inputField convertRect:self.inputField.bounds toView:self.scrollView] animated:YES];
    }];
}

/// 编辑后清掉旧错误，新的值仍会在提交时重新校验。
- (void)inputChanged {
    if (self.errorLabel.hidden) return;
    self.errorLabel.hidden = YES;
    [UIView animateWithDuration:0.16 animations:^{ [self.view layoutIfNeeded]; }];
}

/// 点击内容外部只取消，不会误触确认。
- (void)backgroundTapped:(UITapGestureRecognizer *)gesture {
    if (!CGRectContainsPoint(self.cardView.bounds, [gesture locationInView:self.cardView])) [self cancelTapped];
}
/// 取消与遮罩关闭走相同的退出回调。
- (void)cancelTapped { [self finishWithHandler:self.onCancel]; }

/// 普通菜单先退出再执行；输入菜单先检查错误。
- (void)actionTapped:(UIButton *)sender {
    if (self.finishing || sender.tag < 0 || sender.tag >= self.actions.count) return;
    if (self.inputMode) { [self submitInput]; return; }
    [self finishWithHandler:self.actions[sender.tag].handler];
}

/// 校验失败保留弹窗和内容，成功后只提交一次。
- (void)submitInput {
    if (self.finishing) return;
    NSString *value = [self.inputField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    NSString *error = self.validator ? self.validator(value) : nil;
    if (error.length) {
        self.errorLabel.text = error;
        self.errorLabel.hidden = NO;
        [UIView animateWithDuration:0.18 animations:^{ [self.view layoutIfNeeded]; }];
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, error);
        return;
    }
    void (^submit)(NSString *) = self.onSubmit;
    // 输入快照在退出后交给调用方，避免与下一次 present 冲突。
    [self finishWithHandler:^{ if (submit) submit(value); }];
}
/// 键盘完成键与确认按钮复用同一校验。
- (BOOL)textFieldShouldReturn:(UITextField *)textField { [self submitInput]; return YES; }

/// dismiss 完成后才回调，退出期间忽略重复点击。
- (void)finishWithHandler:(void (^)(void))handler {
    if (self.finishing) return;
    self.finishing = YES;
    self.view.userInteractionEnabled = NO;
    [self.view endEditing:YES];
    void (^action)(void) = [handler copy];
    void (^closed)(void) = [self.onDismiss copy];
    self.onSubmit = nil;
    self.onCancel = nil;
    self.onDismiss = nil;
    self.actions = @[];
    // 先执行操作，再让来源页恢复计时等状态。
    [self dismissViewControllerAnimated:YES completion:^{ if (action) action(); if (closed) closed(); }];
}

/// 展示只缩放弹窗卡片，不改导航或页面转场。
- (id<UIViewControllerAnimatedTransitioning>)animationControllerForPresentedController:(UIViewController *)presented presentingController:(UIViewController *)presenting sourceController:(UIViewController *)source {
    HXDemoDialogAnimator *animator = [HXDemoDialogAnimator new];
    animator.presenting = YES;
    return animator;
}
/// 退出使用对应的淡出动画。
- (id<UIViewControllerAnimatedTransitioning>)animationControllerForDismissedController:(UIViewController *)dismissed {
    HXDemoDialogAnimator *animator = [HXDemoDialogAnimator new];
    animator.presenting = NO;
    return animator;
}
/// 销毁时清理键盘监听。
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
@end

@implementation HXDemoDialogAnimator
/// 减弱动态效果时缩短为单纯淡入淡出。
- (NSTimeInterval)transitionDuration:(id<UIViewControllerContextTransitioning>)context {
    return UIAccessibilityIsReduceMotionEnabled() ? 0.16 : (self.presenting ? 0.26 : 0.18);
}
/// 先完成真实布局，再设置小幅起始状态，避免从零尺寸展开。
- (void)animateTransition:(id<UIViewControllerContextTransitioning>)context {
    HXDemoDialogViewController *dialog = (id)[context viewControllerForKey:self.presenting ? UITransitionContextToViewControllerKey : UITransitionContextFromViewControllerKey];
    UIView *view = dialog.view;
    if (self.presenting) {
        view.frame = [context finalFrameForViewController:dialog];
        [context.containerView addSubview:view];
    }
    [view layoutIfNeeded];
    BOOL reduced = UIAccessibilityIsReduceMotionEnabled();
    CGAffineTransform offset = reduced ? CGAffineTransformIdentity : CGAffineTransformConcat(CGAffineTransformMakeTranslation(0, 10), CGAffineTransformMakeScale(0.97, 0.97));
    if (self.presenting) {
        dialog.dimmingView.alpha = 0;
        dialog.cardView.alpha = 0;
        dialog.cardView.transform = offset;
    }
    // 弹窗之外的视图不参与动画。
    [UIView animateWithDuration:[self transitionDuration:context] delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0
        options:UIViewAnimationOptionBeginFromCurrentState animations:^{
            dialog.dimmingView.alpha = self.presenting ? 1 : 0;
            dialog.cardView.alpha = self.presenting ? 1 : 0;
            dialog.cardView.transform = self.presenting ? CGAffineTransformIdentity : offset;
        } completion:^(BOOL finished) { [context completeTransition:!context.transitionWasCancelled]; }];
}
@end
