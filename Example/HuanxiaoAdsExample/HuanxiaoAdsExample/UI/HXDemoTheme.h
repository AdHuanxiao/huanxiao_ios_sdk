#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// Demo 颜色、文字和动效的统一入口。
@interface HXDemoTheme : NSObject
/// 主操作使用的品牌蓝。
+ (UIColor *)accentColor;
/// 辅助文字颜色。
+ (UIColor *)secondaryTextColor;
/// 输入区和卡片的浅色底。
+ (UIColor *)surfaceColor;
/// 创建支持多行的文字。
+ (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight;
/// 创建带按压反馈的主按钮。
+ (UIButton *)button:(NSString *)title target:(nullable id)target action:(nullable SEL)action;
/// 窄卡片使用紧凑按钮，动效与主按钮共用。
+ (UIButton *)button:(NSString *)title compact:(BOOL)compact target:(nullable id)target action:(nullable SEL)action;
/// 创建独立图标按钮，保留 44pt 触控范围。
+ (UIButton *)iconButton:(NSString *)symbol accessibilityLabel:(NSString *)label;
/// 创建代码位输入框，统一键盘与触控尺寸。
+ (UITextField *)placementField:(NSString *)placeholder;
/// 页面已出现且视图完成布局时才允许内容动效。
+ (BOOL)canAnimateView:(UIView *)view;
/// 初始和离屏状态直接更新，可见交互使用短过渡。
+ (void)animateView:(UIView *)view changes:(void (^)(void))changes;
/// 文字或图片更新使用局部淡入淡出。
+ (void)transitionView:(UIView *)view changes:(void (^)(void))changes;
@end
NS_ASSUME_NONNULL_END
