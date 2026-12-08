#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>
#import "HXDemoNativeCreative.h"

NS_ASSUME_NONNULL_BEGIN

/// 自渲染容器每次加载仅创建一次，SDK 组件不得借给其他广告。
typedef UIView<HXDemoNativeCreative> * _Nullable (^HXDemoNativeCreativeFactory)(HXNativeAdRenderData *data, CGFloat width, UIView * _Nullable videoView, UIViewController *presenter);

/// 管理一次广告请求，统一转发生命周期。
@interface HXDemoAdSession : NSObject <HXSplashAdDelegate, HXInterstitialAdDelegate, HXNativeAdDelegate, HXRewardVideoAdDelegate>
/// 当前阶段，失败原因通过事件回调提供。
@property (nonatomic, copy, readonly) NSString *state;
/// 本轮广告是否允许展示。
@property (nonatomic, readonly) BOOL ready;
/// 本轮 show 已通过本地展示检查。
@property (nonatomic, readonly) BOOL displayed;
/// SDK 返回的真实推荐高度，未返回时为零。
@property (nonatomic, readonly) CGFloat recommendedHeight;
/// 信息流展示容器；全屏广告由 SDK 挂载。
@property (nonatomic, strong, readonly, nullable) UIView *adView;
/// SDK 回调与操作记录，均在主线程发出。
@property (nonatomic, copy, nullable) void (^onEvent)(NSString *event, NSString *detail);
/// 状态或容器高度变化后刷新页面。
@property (nonatomic, copy, nullable) void (^onChange)(void);
/// 可选自渲染容器工厂，未设置时沿用广告调试页面布局。
@property (nonatomic, copy, nullable) HXDemoNativeCreativeFactory nativeCreativeFactory;
/// 加载前设置是否静音。
@property (nonatomic) BOOL muted;
/// 开屏交互后是否自动关闭，默认不关闭。
@property (nonatomic) BOOL closeAdAfterClick;
/// 信息流是否使用媒体播放器。
@property (nonatomic) BOOL customVideo;
/// 信息流是否请求行为激励。
@property (nonatomic) BOOL actReward;
/// 使用当前页面及其实际容器尺寸创建会话。
- (instancetype)initWithFormat:(NSString *)format placement:(NSString *)placement presenter:(UIViewController *)presenter size:(CGSize)size;
/// 更新当前展示页面，保留原信息流广告及绑定。
- (void)updatePresenter:(UIViewController *)presenter;
/// 每个会话只发起一次请求，重试须新建会话。
- (void)load;
/// 仅已加载且未展示的广告可展示。
- (void)show;
/// 终止请求或展示，并释放视图资源。
- (void)close;
@end

NS_ASSUME_NONNULL_END
