#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>

NS_ASSUME_NONNULL_BEGIN
/// 信息流场景共用的关闭入口和 SDK 交互浮层。
@interface HXDemoAdOrnaments : NSObject
/// 点击范围始终为 44 点，紧凑样式只缩小白色底座。
+ (UIButton *)closeButtonCompact:(BOOL)compact;
/// 按完整标识的真实比例测量，避免 AspectFit 留白造成错位。
+ (CGFloat)badgeWidthForView:(UIView *)view height:(CGFloat)height maximum:(CGFloat)maximum;
/// 保留 SDK 动画、隐藏状态和事件，只统一外观与层级。
+ (void)installInteraction:(nullable HXInteractionContainerView *)interaction inView:(UIView *)view;
/// 逻辑尺寸为 55 点，视觉等比缩为 40 点并居中。
+ (void)layoutInteraction:(nullable HXInteractionContainerView *)interaction inView:(UIView *)view;
@end
NS_ASSUME_NONNULL_END
