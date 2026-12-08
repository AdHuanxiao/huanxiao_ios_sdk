#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>
#import "HXDemoNativeCreative.h"

NS_ASSUME_NONNULL_BEGIN

/// 自渲染布局共用容器，保留 SDK 视频、交互及合规组件。
@interface HXDemoCreativeView : UIView <HXDemoNativeCreative>
/// 实际广告点击区域，不包含关闭按钮与合规链接。
@property (nonatomic, copy, readonly) NSArray<UIView *> *clickableViews;
/// 图片加载失败时通知页面。
@property (nonatomic, copy, nullable) void (^onImageError)(NSString *message);
/// 构建全屏内容；容器暂不加入任何父视图。
- (instancetype)initWithFullscreenData:(HXFullscreenAdRenderData *)data size:(CGSize)size;
/// 构建信息流内容，播放器可由媒体提供。
- (instancetype)initWithNativeData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(nullable UIView *)videoView presenter:(UIViewController *)presenter;
/// 信息流自渲染的关闭入口。
@property (nonatomic, strong, readonly, nullable) UIButton *nativeCloseButton;
/// 按实际宽度测量完整内容，不重新绑定广告。
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
/// 取消该素材尚未完成的图片请求。
- (void)cancelImageRequests;
@end

NS_ASSUME_NONNULL_END
