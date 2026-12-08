#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 等待系统允许展示 ATT，再决定本次初始化是否启用 IDFA。
@interface HXDemoTrackingAuthorization : NSObject
/// 全工程共用一个授权入口。
+ (instancetype)sharedAuthorization;
/// 明确允许或拒绝后在主线程回调，等待期间不会重复弹窗。
- (void)prepareForInitialization:(void (^)(BOOL idfaAllowed))completion;
/// 前台场景准备好后继续等待中的请求。
- (void)resumeIfPossible;
@end

NS_ASSUME_NONNULL_END
