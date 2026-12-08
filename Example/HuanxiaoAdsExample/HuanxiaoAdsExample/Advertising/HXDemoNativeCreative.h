#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 信息流容器只负责素材布局，SDK 绑定与生命周期由会话管理。
@protocol HXDemoNativeCreative <NSObject>
/// 广告点击区域，不包含关闭按钮或合规链接。
@property (nonatomic, copy, readonly) NSArray<UIView *> *clickableViews;
/// 注册到 SDK 的独立关闭入口。
@property (nonatomic, strong, readonly, nullable) UIButton *nativeCloseButton;
/// 图片下载或解码失败时通知会话。
@property (nonatomic, copy, nullable) void (^onImageError)(NSString *message);
/// 结束当前容器的图片请求，忽略迟到结果。
- (void)cancelImageRequests;
/// 按实际宽度排版并返回完整内容高度。
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
@optional
/// 容器跨页面展示时更新合规入口，不改变素材绑定。
- (void)updatePresenter:(UIViewController *)presenter;
@end

NS_ASSUME_NONNULL_END
