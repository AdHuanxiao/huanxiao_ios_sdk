#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// 播放器使用的原创线条图标。
@interface HXDemoPlayerArtwork : NSObject
/// 在 24pt 网格绘制播放、暂停、声音、全屏和返回。
+ (UIImage *)iconNamed:(NSString *)name;
@end
NS_ASSUME_NONNULL_END
