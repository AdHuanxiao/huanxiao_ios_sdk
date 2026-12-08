#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>
#import "HXDemoNativeCreative.h"
@class HXDemoFeedItem;

NS_ASSUME_NONNULL_BEGIN
/// 普通推荐和自渲染广告共用的横幅焦点卡片。
@interface HXDemoBannerCardView : UIView <HXDemoNativeCreative>
/// 本地内容使用真实详情数据，不参与广告统计。
- (instancetype)initWithItem:(HXDemoFeedItem *)item;
/// SDK 组件先加入视图，随后由会话统一绑定。
- (instancetype)initWithAdData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(nullable UIView *)videoView presenter:(UIViewController *)presenter;
/// 普通推荐进入对应内容详情。
@property (nonatomic, copy, nullable) void (^onOpen)(void);
/// 图片失败由会话写入生命周期。
@property (nonatomic, copy, nullable) void (^onImageError)(NSString *message);
/// 广告点击区域不包含关闭与合规链接。
@property (nonatomic, copy, readonly) NSArray<UIView *> *clickableViews;
/// 关闭事件只交给 SDK。
@property (nonatomic, strong, readonly, nullable) UIButton *nativeCloseButton;
/// 返回完整卡片高度，包含实际合规字段。
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
/// 终止图片请求并丢弃迟到回调。
- (void)cancelImageRequests;
@end
NS_ASSUME_NONNULL_END
