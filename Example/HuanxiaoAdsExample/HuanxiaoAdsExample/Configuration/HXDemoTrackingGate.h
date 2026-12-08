#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 授权状态由系统适配层转换，不缓存用户的选择。
typedef NS_ENUM(NSInteger, HXDemoTrackingStatus) {
    HXDemoTrackingStatusUndetermined,
    HXDemoTrackingStatusRestricted,
    HXDemoTrackingStatusDenied,
    HXDemoTrackingStatusAuthorized
};

/// 合并授权请求，所有状态在主线程串行处理。
@interface HXDemoTrackingGate : NSObject
/// 注入系统状态、展示条件、授权入口和延迟调度。
- (instancetype)initWithStatusProvider:(HXDemoTrackingStatus (^)(void))statusProvider
                           canPresent:(BOOL (^)(void))canPresent
                              request:(void (^)(void (^)(HXDemoTrackingStatus)))request
                             schedule:(void (^)(NSTimeInterval, dispatch_block_t))schedule;
/// 等待明确的授权结果；重复调用共用一次系统请求。
- (void)prepareWithCompletion:(void (^)(BOOL))completion;
/// 失活时取消尚未发出的请求，保留已展示的授权弹窗。
- (void)updateActive:(BOOL)active;
/// 窗口或页面可见性变化后重新检查展示条件。
- (void)resume;
@end

NS_ASSUME_NONNULL_END
