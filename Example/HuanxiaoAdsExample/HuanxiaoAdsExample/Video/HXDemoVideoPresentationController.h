#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// 视频场景共用的合规浏览器生命周期，不接管 SDK 落地页代理。
@interface HXDemoVideoPresentationController : UIViewController
/// 合规页面遮挡时撤下广告，完整退出后恢复。
@property (nonatomic, copy, nullable) void (^onComplianceCoverChange)(BOOL covered);
@end
NS_ASSUME_NONNULL_END
