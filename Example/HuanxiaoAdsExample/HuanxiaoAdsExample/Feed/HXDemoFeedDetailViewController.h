#import "HXDemoBaseViewController.h"
@class HXDemoFeedItem;

NS_ASSUME_NONNULL_BEGIN
/// 普通内容的阅读页，广告仍由 SDK 打开落地页。
@interface HXDemoFeedDetailViewController : HXDemoBaseViewController
/// 展示同一篇模拟内容，收藏状态回传列表。
- (instancetype)initWithItem:(HXDemoFeedItem *)item saved:(BOOL)saved;
/// 继承来源页面的信息流模式，广告实例在详情中独立创建。
- (instancetype)initWithItem:(HXDemoFeedItem *)item saved:(BOOL)saved placementKey:(NSString *)placementKey;
/// 用户收藏或取消后更新列表中的对应内容。
@property (nonatomic, copy, nullable) void (^onSaveChange)(BOOL saved);
@end
NS_ASSUME_NONNULL_END
