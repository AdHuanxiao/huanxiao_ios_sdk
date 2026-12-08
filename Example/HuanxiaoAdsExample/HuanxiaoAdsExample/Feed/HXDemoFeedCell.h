#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// 只承载现有卡片，不持有广告请求或重新绑定 SDK。
@interface HXDemoFeedCell : UICollectionViewCell
/// 把同一内容视图挂载到当前可见单元格。
- (void)displayView:(UIView *)view;
/// 离屏时移出窗口，SDK 随真实可见性停止曝光检测。
- (void)detachContent;
@end
NS_ASSUME_NONNULL_END
