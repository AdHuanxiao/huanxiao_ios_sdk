#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 日常场景的原创封面与共用矢量图形。
@interface HXDemoFeedArtwork : NSObject
/// 绘制搜索、喜欢、收藏、分享等图标，尺寸单位为 pt。
+ (UIImage *)iconNamed:(NSString *)name size:(CGFloat)size color:(UIColor *)color;
/// 根据种子绘制头像，相同种子始终保持一致。
+ (UIImage *)avatarForSeed:(NSUInteger)seed size:(CGFloat)size;
/// 读取本地封面，缺失资源时返回中性占位图。
+ (UIImage *)coverNamed:(NSString *)name;
@end

NS_ASSUME_NONNULL_END
