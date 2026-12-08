#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>
#import "HXDemoNativeCreative.h"
@class HXDemoFeedItem;

NS_ASSUME_NONNULL_BEGIN

/// 普通内容与真实广告共用的列表、瀑布流卡片。
@interface HXDemoFeedCardView : UIView <HXDemoNativeCreative>
/// 打开普通内容，广告点击始终交给 SDK。
@property (nonatomic, copy, nullable) void (^onOpen)(void);
/// 普通内容点赞操作。
@property (nonatomic, copy, nullable) void (^onLike)(void);
/// 普通内容收藏操作。
@property (nonatomic, copy, nullable) void (^onSave)(void);
/// 素材尺寸变化后请页面重新测量布局。
@property (nonatomic, copy, nullable) void (^onContentChange)(void);
/// 图片失败交给广告生命周期记录。
@property (nonatomic, copy, nullable) void (^onImageError)(NSString *message);
/// SDK 点击区域只包含真实广告素材和 CTA。
@property (nonatomic, copy, readonly) NSArray<UIView *> *clickableViews;
/// 广告关闭入口，普通内容不提供。
@property (nonatomic, strong, readonly, nullable) UIButton *nativeCloseButton;
/// 创建普通内容；compact 为 YES 时使用双列版式。
- (instancetype)initWithItem:(HXDemoFeedItem *)item compact:(BOOL)compact;
/// 创建广告内容，布局后由会话统一绑定 SDK。
- (instancetype)initWithAdData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(nullable UIView *)videoView presenter:(UIViewController *)presenter compact:(BOOL)compact;
/// 页面持有点赞、收藏状态，卡片只负责刷新显示。
- (void)setLiked:(BOOL)liked saved:(BOOL)saved;
/// 按给定宽度返回完整卡片高度。
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
/// 停止当前广告的图片请求，保留 SDK 组件身份。
- (void)cancelImageRequests;
@end

NS_ASSUME_NONNULL_END
