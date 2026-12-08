#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 首页入口的原创矢量图形，统一使用 48pt 设计网格。
@interface HXDemoHomeArtwork : NSObject
/// 按广告或场景标识返回双色图标，不依赖系统符号。
+ (UIImage *)iconForFormat:(NSString *)format;
@end

NS_ASSUME_NONNULL_END
