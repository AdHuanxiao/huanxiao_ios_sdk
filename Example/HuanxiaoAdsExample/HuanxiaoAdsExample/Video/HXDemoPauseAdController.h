#import <UIKit/UIKit.h>
@class HXDemoLifecycleView;

NS_ASSUME_NONNULL_BEGIN
/// 同一次暂停复用广告，继续播放后结束会话。
@interface HXDemoPauseAdController : NSObject
/// 宿主应位于视频层之上、播放器控制条之下。
- (instancetype)initWithHost:(UIView *)host;
/// 恢复已有广告，仅首次展示、切模式或已关闭后才新建会话。
- (void)showForPresenter:(UIViewController *)presenter placementKey:(NSString *)key;
/// 暂时收起广告，保留素材、请求和回调。
- (void)hide;
/// 继续播放、主动重载、修改配置或退出页面时结束会话。
- (void)reset;
/// 宿主尺寸变化只重排当前广告，不重新请求。
- (void)layoutForBoundsChange;
/// 后台移走广告，前台恢复同一会话，保留外跳和落地页链路。
- (void)setApplicationActive:(BOOL)active;
/// 合规浏览器覆盖时保留会话，仅停止视图展示。
- (void)setCoveredByCompliance:(BOOL)covered;
/// 只包含真实 SDK 回调与本页操作。
@property (nonatomic, strong, readonly) HXDemoLifecycleView *lifecycle;
/// 广告本轮被关闭，用户视频仍保持暂停。
@property (nonatomic, copy, nullable) void (^onDismiss)(void);
@end
NS_ASSUME_NONNULL_END
