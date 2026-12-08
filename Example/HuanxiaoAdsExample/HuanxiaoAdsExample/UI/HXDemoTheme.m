#import "HXDemoTheme.h"
#import "HXDemoBaseViewController.h"

/// 共用按钮，提供轻量按压动效。
@interface HXDemoButton : UIButton
@end
@implementation HXDemoButton
/// 按下时缩放，松开时恢复。
- (void)setHighlighted:(BOOL)highlighted {
    if (self.highlighted == highlighted) return;
    [super setHighlighted:highlighted];
    [HXDemoTheme animateView:self changes:^{
        self.transform = highlighted ? CGAffineTransformMakeScale(0.98, 0.98) : CGAffineTransformIdentity;
        self.alpha = highlighted ? 0.78 : (self.enabled ? 1 : 0.4);
    }];
}
/// 禁用操作时同步视觉状态。
- (void)setEnabled:(BOOL)enabled {
    if (self.enabled == enabled) return;
    [super setEnabled:enabled];
    [HXDemoTheme animateView:self changes:^{ self.alpha = enabled ? 1 : 0.4; }];
}
@end

@implementation HXDemoTheme
/// 固定使用 #1F5AF4。
+ (UIColor *)accentColor { return [UIColor colorWithRed:31.0/255 green:90.0/255 blue:244.0/255 alpha:1]; }
/// 保证白底上的辅助文字可读。
+ (UIColor *)secondaryTextColor { return [UIColor colorWithWhite:0.40 alpha:1]; }
/// 给内容分区保留轻微层次。
+ (UIColor *)surfaceColor { return [UIColor colorWithRed:0.96 green:0.97 blue:0.99 alpha:1]; }
/// 字号随系统文字大小调整。
+ (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = UIColor.blackColor;
    label.font = [[UIFontMetrics defaultMetrics] scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    return label;
}
/// 所有主按钮保持相同触控高度和圆角。
+ (UIButton *)button:(NSString *)title target:(id)target action:(SEL)action {
    return [self button:title compact:NO target:target action:action];
}
/// 紧凑按钮同步收小字体、留白和高度，避免约束撑大。
+ (UIButton *)button:(NSString *)title compact:(BOOL)compact target:(id)target action:(SEL)action {
    HXDemoButton *button = [HXDemoButton buttonWithType:UIButtonTypeCustom];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:compact ? 12 : 16 weight:UIFontWeightSemibold];
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    button.backgroundColor = self.accentColor;
    button.layer.cornerRadius = compact ? 8 : 14;
    button.contentEdgeInsets = compact ? UIEdgeInsetsMake(8, 12, 8, 12) : UIEdgeInsetsMake(14, 18, 14, 18);
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:compact ? 34 : 50].active = YES;
    if (action) [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}
/// 图标按原比例居中，复用主按钮的按压动效。
+ (UIButton *)iconButton:(NSString *)symbol accessibilityLabel:(NSString *)label {
    HXDemoButton *button = [HXDemoButton buttonWithType:UIButtonTypeCustom];
    UIImageSymbolConfiguration *configuration = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    [button setImage:[UIImage systemImageNamed:symbol withConfiguration:configuration] forState:UIControlStateNormal];
    button.imageView.contentMode = UIViewContentModeScaleAspectFit;
    button.contentEdgeInsets = UIEdgeInsetsZero;
    button.tintColor = self.secondaryTextColor;
    button.backgroundColor = UIColor.clearColor;
    button.accessibilityLabel = label;
    [NSLayoutConstraint activateConstraints:@[
        [button.widthAnchor constraintGreaterThanOrEqualToConstant:44],
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:44]
    ]];
    return button;
}
/// 禁用自动纠错，避免系统改写广告位。
+ (UITextField *)placementField:(NSString *)placeholder {
    UITextField *field = [UITextField new];
    field.borderStyle = UITextBorderStyleNone;
    field.backgroundColor = self.surfaceColor;
    field.layer.cornerRadius = 12;
    field.layer.borderWidth = 0.75;
    field.layer.borderColor = [UIColor colorWithWhite:0.87 alpha:1].CGColor;
    UIView *padding = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)];
    field.leftView = padding;
    field.leftViewMode = UITextFieldViewModeAlways;
    field.textColor = UIColor.blackColor;
    field.placeholder = placeholder;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.returnKeyType = UIReturnKeyDone;
    [field.heightAnchor constraintEqualToConstant:48].active = YES;
    return field;
}
/// 系统导航转场期间不叠加页面内部动画。
+ (BOOL)canAnimateView:(UIView *)view {
    if (!view.window || CGRectIsEmpty(view.bounds) || UIAccessibilityIsReduceMotionEnabled()) return NO;
    if (view.window.windowScene && view.window.windowScene.activationState != UISceneActivationStateForegroundActive) return NO;
    for (UIResponder *responder = view; responder; responder = responder.nextResponder) {
        if ([responder isKindOfClass:HXDemoBaseViewController.class]) {
            return ((HXDemoBaseViewController *)responder).contentAnimationsEnabled;
        }
    }
    return YES;
}
/// 中断旧动画后平滑继续；未入场的视图不创建动画事务。
+ (void)animateView:(UIView *)view changes:(void (^)(void))changes {
    if (![self canAnimateView:view]) { [UIView performWithoutAnimation:changes]; return; }
    [UIView animateWithDuration:0.22 delay:0
        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
        animations:changes completion:nil];
}
/// 只对已显示的内容执行局部交叉淡化。
+ (void)transitionView:(UIView *)view changes:(void (^)(void))changes {
    if (![self canAnimateView:view]) { [UIView performWithoutAnimation:changes]; return; }
    [UIView transitionWithView:view duration:0.2 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:changes completion:nil];
}
@end
