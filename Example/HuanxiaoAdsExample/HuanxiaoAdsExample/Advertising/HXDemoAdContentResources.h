#import <UIKit/UIKit.h>
#import <HuanxiaoAds/HuanxiaoAds.h>

NS_ASSUME_NONNULL_BEGIN

/// 广告素材下载与应用信息共用工具，不处理广告点击或曝光。
@interface HXDemoAdContentResources : NSObject
/// 图片异常交给所在页面展示。
@property (nonatomic, copy, nullable) void (^onImageError)(NSString *message);
/// 合规链接由所属页面打开，不延长页面生命周期。
@property (nonatomic, weak, nullable) UIViewController *presenter;
/// 异步下载并解码图片，完成回调始终在主线程。
- (void)loadImageAtURL:(nullable NSString *)address completion:(void (^)(UIImage *image))completion;
/// 构建实际应用字段与有效合规链接，空信息自动隐藏。
- (UITextView *)applicationInfoView:(nullable HXNativeAdAppInfo *)info;
/// 取消当前任务，停止后不再交付图片。
- (void)cancelImageRequests;
@end

NS_ASSUME_NONNULL_END
