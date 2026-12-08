#import <UIKit/UIKit.h>

/// 共用分页提示，点击可继续加载。
@interface HXDemoFeedLoadFooter : UIControl
/// 加载中显示转圈，结束后根据是否有更多内容更新文字。
- (void)updateLoading:(BOOL)loading hasMore:(BOOL)hasMore;
@end
