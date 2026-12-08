#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>

NS_ASSUME_NONNULL_BEGIN

/// 媒体播放器示例，按实际播放进度回传 SDK。
@interface HXDemoVideoView : UIView <HXNativeAdCustomVideoDelegate>
/// 播放器状态同步到生命周期面板。
@property (nonatomic, copy, nullable) void (^onEvent)(NSString *event, NSString *detail);
/// 绑定当前广告的视频地址及回调对象。
- (instancetype)initWithAd:(HXNativeAd *)ad;
/// 解除观察并停止播放。
- (void)stop;
@end

NS_ASSUME_NONNULL_END
