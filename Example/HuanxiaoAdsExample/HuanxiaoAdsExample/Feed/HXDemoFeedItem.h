#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 本地生活内容，创建后不再修改。
@interface HXDemoFeedItem : NSObject
/// 跨页面共用的内容标识。
@property (nonatomic, copy, readonly) NSString *identifier;
/// 卡片和详情页标题。
@property (nonatomic, copy, readonly) NSString *title;
/// 可直接用于详情页的分段正文。
@property (nonatomic, copy, readonly) NSString *summary;
/// 内容作者昵称。
@property (nonatomic, copy, readonly) NSString *author;
/// 内容所属分类。
@property (nonatomic, copy, readonly) NSString *category;
/// 初始喜欢数，交互状态由页面维护。
@property (nonatomic, readonly) NSUInteger likes;
/// Assets 中的原创封面名称。
@property (nonatomic, copy, readonly) NSString *artworkName;
/// 封面展示宽高比。
@property (nonatomic, readonly) CGFloat aspectRatio;
/// 用于生成固定头像的种子。
@property (nonatomic, readonly) NSUInteger avatarSeed;
/// 分类选项，推荐包含所有内容。
+ (NSArray<NSString *> *)categories;
/// 内容流和收藏列表共用每页 10 条。
+ (NSUInteger)pageSize;
/// 页码从 0 开始，命中分类时每页生成 10 条内容。
+ (NSArray<HXDemoFeedItem *> *)itemsForPage:(NSUInteger)page category:(nullable NSString *)category;
/// 先筛选目录再分页，无匹配或页码超出整数范围时返回空数组。
+ (NSArray<HXDemoFeedItem *> *)itemsForPage:(NSUInteger)page category:(nullable NSString *)category query:(nullable NSString *)query;
/// 还原完整收藏内容，兼容早期 daily-001 等标识。
+ (nullable HXDemoFeedItem *)itemForIdentifier:(nullable NSString *)identifier;
/// 内容只从固定数据源创建。
- (instancetype)init NS_UNAVAILABLE;
/// 内容只从固定数据源创建。
+ (instancetype)new NS_UNAVAILABLE;
@end

NS_ASSUME_NONNULL_END
