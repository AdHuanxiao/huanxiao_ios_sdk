#import "HXDemoAdOrnaments.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoTheme.h"

@implementation HXDemoAdOrnaments
/// 图片使用原比例，文字使用实际排版宽度。
+ (CGFloat)badgeWidthForView:(UIView *)view height:(CGFloat)height maximum:(CGFloat)maximum {
    if ([view isKindOfClass:UIImageView.class]) {
        CGSize size = ((UIImageView *)view).image.size;
        if (size.height > 0) return MIN(maximum, height * size.width / size.height);
    }
    return MIN(maximum, [view sizeThatFits:CGSizeMake(maximum, height)].width);
}
/// 底座不接收事件，关闭动作仍由 SDK 绑定到按钮。
+ (UIButton *)closeButtonCompact:(BOOL)compact {
    UIButton *button = [HXDemoTheme iconButton:@"xmark" accessibilityLabel:@"关闭广告"];
    [button setImage:[HXDemoFeedArtwork iconNamed:@"close" size:18 color:HXDemoTheme.secondaryTextColor] forState:UIControlStateNormal];
    UIView *backdrop = [UIView new];
    backdrop.userInteractionEnabled = NO;
    backdrop.translatesAutoresizingMaskIntoConstraints = NO;
    backdrop.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.94];
    backdrop.layer.cornerRadius = compact ? 10 : 14;
    [button insertSubview:backdrop atIndex:0];
    CGFloat side = compact ? 20 : 44;
    [NSLayoutConstraint activateConstraints:@[
        [backdrop.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
        [backdrop.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [backdrop.widthAnchor constraintEqualToConstant:side],
        [backdrop.heightAnchor constraintEqualToConstant:side]
    ]];
    return button;
}
/// 摇一摇使用模板白色图标，扭转和滑动沿用 SDK 的内部动画。
+ (void)installInteraction:(HXInteractionContainerView *)interaction inView:(UIView *)view {
    if (!interaction) return;
    interaction.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
    interaction.layer.cornerRadius = 12;
    interaction.clipsToBounds = YES;
    interaction.tintColor = UIColor.whiteColor;
    UIView *animation = interaction.defaultAnimationView;
    animation.backgroundColor = UIColor.clearColor;
    if ([animation isKindOfClass:UIImageView.class] && interaction.interactionType == HXInteractionTypeShake) {
        UIImageView *icon = (UIImageView *)animation;
        icon.tintColor = UIColor.whiteColor;
        icon.image = [icon.image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    [view addSubview:interaction];
}
/// 仅调整外框，不重启监测或修改 SDK 的显示状态。
+ (void)layoutInteraction:(HXInteractionContainerView *)interaction inView:(UIView *)view {
    if (!interaction) return;
    CGSize size = view.bounds.size;
    CGFloat side = MIN(40, MIN(size.width, size.height));
    interaction.bounds = CGRectMake(0, 0, 55, 55);
    interaction.center = CGPointMake(size.width / 2, size.height / 2);
    interaction.transform = CGAffineTransformMakeScale(side / 55.0, side / 55.0);
}
@end
