#import "HXDemoVideoPresentationController.h"
@class HXDemoContentPlayerView;

NS_ASSUME_NONNULL_BEGIN
/// 横屏只更换容器，播放器与播放进度由来源页继续持有。
@interface HXDemoVideoFullscreenController : HXDemoVideoPresentationController
/// 全屏布局完成后重新测量暂停广告。
@property (nonatomic, copy, nullable) void (^onLayout)(void);
/// 从落地页返回后恢复当前暂停广告。
@property (nonatomic, copy, nullable) void (^onAppear)(void);
/// 方向请求失败时交给页面记录，不打断播放。
@property (nonatomic, copy, nullable) void (^onOrientationError)(NSString *message);
/// 将已有播放器放入横屏容器，不创建第二个播放器。
- (instancetype)initWithPlayerView:(HXDemoContentPlayerView *)playerView;
/// 对当前可见控制器所在场景申请方向变化。
+ (void)requestOrientation:(UIInterfaceOrientationMask)orientation fromController:(UIViewController *)controller onError:(nullable void (^)(NSString *message))onError;
@end
NS_ASSUME_NONNULL_END
