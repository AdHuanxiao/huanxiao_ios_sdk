#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// 记录本页真实操作与回调，保留最近八十条。
@interface HXDemoLifecycleView : UIView
/// 添加带相对时间的生命周期节点。
- (void)appendEvent:(NSString *)event detail:(NSString *)detail;
/// 清空当前记录并重新计时。
- (void)clear;
@end
NS_ASSUME_NONNULL_END
