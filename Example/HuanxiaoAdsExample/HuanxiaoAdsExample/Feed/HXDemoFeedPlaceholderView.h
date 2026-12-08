#import <UIKit/UIKit.h>

/// 新内容到达前的卡片占位，离屏后停止扫光。
@interface HXDemoFeedPlaceholderView : UIView
/// 与单列、双列卡片保持相同内容结构。
- (instancetype)initWithCompact:(BOOL)compact index:(NSUInteger)index;
/// 提前占好高度，加载完成后平滑替换内容。
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
@end
