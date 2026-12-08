#import "HXDemoFeedCell.h"

@interface HXDemoFeedCell ()
/// 卡片由页面缓存，单元格不延长其生命周期。
@property (nonatomic, weak) UIView *hostedView;
@end

@implementation HXDemoFeedCell
/// 移走旧卡片后挂载新卡片，不调用广告 close 或 bind。
- (void)displayView:(UIView *)view {
    if (self.hostedView == view && view.superview == self.contentView && CGRectEqualToRect(view.frame, self.contentView.bounds)) return;
    if (self.hostedView != view) [self detachContent];
    self.hostedView = view;
    if (view.superview != self.contentView) [self.contentView addSubview:view];
    view.frame = self.contentView.bounds;
    [view setNeedsLayout];
}
/// 容器变化时，卡片按实际可见宽度布局。
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.hostedView.superview == self.contentView) self.hostedView.frame = self.contentView.bounds;
}
/// 防止旧单元格把已被新单元格接管的卡片移除。
- (void)detachContent {
    [self.contentView.layer removeAllAnimations];
    self.contentView.alpha = 1;
    self.contentView.transform = CGAffineTransformIdentity;
    if (self.hostedView.superview == self.contentView) [self.hostedView removeFromSuperview];
    self.hostedView = nil;
}
/// 回收只清理视图层级，广告实例仍属于对应数据项。
- (void)prepareForReuse { [super prepareForReuse]; [self detachContent]; }
@end
