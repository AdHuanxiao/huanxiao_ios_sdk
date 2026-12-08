#import <UIKit/UIKit.h>
/// 只有显式接入的页面可以改变导航容器的方向。
@protocol HXDemoNavigationOrientation <NSObject>
/// 当前页面需要的方向范围。
- (UIInterfaceOrientationMask)demoSupportedOrientations;
/// 全屏或转向期间禁止导航返回和边缘手势。
- (BOOL)demoAllowsNavigationBack;
@end

/// 全工程共用的导航样式和系统滑动返回。
@interface HXDemoNavigationController : UINavigationController
/// 自绘图标导航项，保持 44pt 点击范围与统一按压反馈。
+ (UIBarButtonItem *)itemWithIcon:(NSString *)icon accessibilityLabel:(NSString *)label target:(id)target action:(SEL)action;
@end
