#import "HXDemoFeedLayout.h"

@interface HXDemoFeedLayout ()
/// 是否使用双列。
@property (nonatomic) BOOL waterfall;
/// 本轮布局属性，滚动时直接复用。
@property (nonatomic, copy) NSArray<UICollectionViewLayoutAttributes *> *attributes;
/// 所有列排布完成后的内容高度。
@property (nonatomic) CGFloat contentHeight;
@end

@implementation HXDemoFeedLayout
/// 保存布局方式，不在滚动时改变列数。
- (instancetype)initWithWaterfall:(BOOL)waterfall {
    self = [super init];
    if (self) { _waterfall = waterfall; _attributes = @[]; }
    return self;
}
/// 列间留白与外侧边距统一，广告请求也使用这个宽度。
- (CGFloat)cardWidth {
    CGFloat available = MAX(0, self.collectionView.bounds.size.width - 32);
    return self.waterfall ? MAX(1, (available - 12) / 2) : MAX(1, available);
}
/// 逐条计算位置，不使用等高网格假装瀑布流。
- (void)prepareLayout {
    [super prepareLayout];
    CGFloat width = self.cardWidth;
    CGFloat columns[2] = {16, 16};
    NSMutableArray *next = [NSMutableArray array];
    NSInteger count = self.collectionView.numberOfSections > 0 ? [self.collectionView numberOfItemsInSection:0] : 0;
    for (NSInteger index = 0; index < count; index++) {
        NSIndexPath *path = [NSIndexPath indexPathForItem:index inSection:0];
        CGFloat height = [self.sizingDelegate collectionView:self.collectionView heightAtIndexPath:path width:width];
        if (!isfinite(height) || height <= 0) height = 220;
        NSUInteger column = self.waterfall && columns[1] < columns[0] ? 1 : 0;
        UICollectionViewLayoutAttributes *item = [UICollectionViewLayoutAttributes layoutAttributesForCellWithIndexPath:path];
        item.frame = CGRectMake(16 + column * (width + 12), columns[column], width, ceil(height));
        columns[column] = CGRectGetMaxY(item.frame) + 16;
        [next addObject:item];
    }
    self.attributes = [next copy];
    self.contentHeight = MAX(columns[0], columns[1]) + 64;
}
/// 内容高度来自最长列，底部给加载提示留出空间。
- (CGSize)collectionViewContentSize { return CGSizeMake(self.collectionView.bounds.size.width, self.contentHeight); }
/// 只交付当前屏幕附近的布局属性。
- (NSArray<UICollectionViewLayoutAttributes *> *)layoutAttributesForElementsInRect:(CGRect)rect {
    return [self.attributes filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(UICollectionViewLayoutAttributes *item, NSDictionary *bindings) {
        return CGRectIntersectsRect(rect, item.frame);
    }]];
}
/// 通过稳定顺序取回单个位置。
- (UICollectionViewLayoutAttributes *)layoutAttributesForItemAtIndexPath:(NSIndexPath *)indexPath {
    return indexPath.item < self.attributes.count ? self.attributes[indexPath.item] : nil;
}
/// 普通滚动不重排，宽度变化才重新测量。
- (BOOL)shouldInvalidateLayoutForBoundsChange:(CGRect)newBounds {
    return fabs(newBounds.size.width - self.collectionView.bounds.size.width) > 0.5;
}
@end
