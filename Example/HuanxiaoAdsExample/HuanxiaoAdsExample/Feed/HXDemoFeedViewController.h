#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// 在真实内容浏览场景中展示模板或自渲染信息流。
@interface HXDemoFeedViewController : UIViewController
/// 列表与瀑布流复用数据、交互和广告生命周期。
- (instancetype)initWithWaterfall:(BOOL)waterfall;
@end
NS_ASSUME_NONNULL_END
