#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
/// 按实际列宽询问卡片高度。
@protocol HXDemoFeedLayoutDelegate <NSObject>
/// 内容卡与广告分别返回自己的展示高度。
- (CGFloat)collectionView:(UICollectionView *)collectionView heightAtIndexPath:(NSIndexPath *)indexPath width:(CGFloat)width;
@end

/// 单列和双列共用布局，双列始终放入较短的一列。
@interface HXDemoFeedLayout : UICollectionViewLayout
/// 页面提供真实卡片高度。
@property (nonatomic, weak) id<HXDemoFeedLayoutDelegate> sizingDelegate;
/// 创建单列列表或双列瀑布流。
- (instancetype)initWithWaterfall:(BOOL)waterfall;
/// 当前容器下的一张卡片宽度。
- (CGFloat)cardWidth;
@end
NS_ASSUME_NONNULL_END
