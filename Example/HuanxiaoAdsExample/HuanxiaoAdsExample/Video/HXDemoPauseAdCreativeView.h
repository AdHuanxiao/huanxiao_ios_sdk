#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>
#import "HXDemoNativeCreative.h"

NS_ASSUME_NONNULL_BEGIN
/// 播放器内使用的紧凑横向广告卡，SDK 负责点击和曝光。
@interface HXDemoPauseAdCreativeView : UIView <HXDemoNativeCreative>
/// 先加入真实媒体、交互与关闭组件，再由会话绑定。
- (instancetype)initWithData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(nullable UIView *)videoView presenter:(UIViewController *)presenter;
/// 实际素材点击区域，不包含关闭和合规链接。
@property (nonatomic, copy, readonly) NSArray<UIView *> *clickableViews;
/// 绑定给 SDK 的关闭按钮。
@property (nonatomic, strong, readonly, nullable) UIButton *nativeCloseButton;
/// 图片错误交给当前会话记录。
@property (nonatomic, copy, nullable) void (^onImageError)(NSString *message);
/// 按实际宽度测量完整内容，包括有效合规信息。
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
/// 切换横竖屏宿主后，合规链接从当前页面打开。
- (void)updatePresenter:(UIViewController *)presenter;
/// 结束当前素材下载并拒绝迟到回调。
- (void)cancelImageRequests;
@end
NS_ASSUME_NONNULL_END
