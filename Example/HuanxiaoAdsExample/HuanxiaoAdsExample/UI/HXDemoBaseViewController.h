#import <UIKit/UIKit.h>
#import "HXDemoTheme.h"

NS_ASSUME_NONNULL_BEGIN
/// 共用滚动页面，集中处理安全区和键盘避让。
@interface HXDemoBaseViewController : UIViewController
/// 页面内容按顺序添加到此容器。
@property (nonatomic, strong, readonly) UIStackView *contentStack;
/// 子页面可监听滚动，用于判断内容的实际可见范围。
@property (nonatomic, strong, readonly) UIScrollView *scrollView;
/// 完成系统入场后才开启页面内部动效。
@property (nonatomic, readonly) BOOL contentAnimationsEnabled;
/// 更新内容并按页面可见状态决定是否平滑重排。
- (void)updateContent:(void (^)(void))changes;
/// 添加页面标题与说明。
- (void)addHeading:(NSString *)title detail:(NSString *)detail;
/// 用共用卡片弹窗展示操作提示。
- (void)showMessage:(NSString *)message;
@end
NS_ASSUME_NONNULL_END
