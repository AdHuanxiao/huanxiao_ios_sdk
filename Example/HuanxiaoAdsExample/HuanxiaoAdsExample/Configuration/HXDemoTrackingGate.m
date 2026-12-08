#import "HXDemoTrackingGate.h"

@interface HXDemoTrackingGate ()
/// 读取系统当前授权状态。
@property (nonatomic, copy) HXDemoTrackingStatus (^statusProvider)(void);
/// 当前窗口和页面是否允许弹窗。
@property (nonatomic, copy) BOOL (^canPresent)(void);
/// 发起一次系统授权请求。
@property (nonatomic, copy) void (^request)(void (^)(HXDemoTrackingStatus));
/// 将检查延后到页面稳定时执行。
@property (nonatomic, copy) void (^schedule)(NSTimeInterval, dispatch_block_t);
/// 所有等待明确授权结果的调用方。
@property (nonatomic, copy) NSArray<void (^)(BOOL)> *completions;
/// 应用当前是否活跃。
@property (nonatomic) BOOL active;
/// 已发出系统请求，正在等待回调。
@property (nonatomic) BOOL requesting;
/// 是否已有延迟检查，避免重复排队。
@property (nonatomic) BOOL scheduled;
/// 让退后台前排队的任务失效。
@property (nonatomic) NSUInteger scheduleVersion;
@end

@implementation HXDemoTrackingGate

/// 系统边界由外层提供，调度本身不依赖 UIKit。
- (instancetype)initWithStatusProvider:(HXDemoTrackingStatus (^)(void))statusProvider
                           canPresent:(BOOL (^)(void))canPresent
                              request:(void (^)(void (^)(HXDemoTrackingStatus)))request
                             schedule:(void (^)(NSTimeInterval, dispatch_block_t))schedule {
    self = [super init];
    if (self) {
        _statusProvider = [statusProvider copy];
        _canPresent = [canPresent copy];
        _request = [request copy];
        _schedule = [schedule copy];
        _completions = @[];
    }
    return self;
}

/// 合并调用方，已有明确状态时直接完成。
- (void)prepareWithCompletion:(void (^)(BOOL))completion {
    self.completions = [self.completions arrayByAddingObject:[completion copy]];
    [self resume];
}

/// 失活仅取消尚未发出的任务，系统弹窗继续等待回调。
- (void)updateActive:(BOOL)active {
    self.active = active;
    if (!active) {
        self.scheduleVersion++;
        self.scheduled = NO;
        return;
    }
    [self resume];
}

/// 重新读取状态，未决定时等待页面稳定。
- (void)resume {
    if (self.completions.count == 0 || self.requesting) return;
    HXDemoTrackingStatus status = self.statusProvider();
    if (status != HXDemoTrackingStatusUndetermined) {
        [self completeWithStatus:status];
        return;
    }
    [self scheduleAfter:0.5];
}

/// 只保留一个有效任务，退后台后旧任务会自动失效。
- (void)scheduleAfter:(NSTimeInterval)delay {
    if (!self.active || self.scheduled || self.requesting || self.completions.count == 0) return;
    self.scheduled = YES;
    NSUInteger version = ++self.scheduleVersion;
    __weak typeof(self) weakSelf = self;
    self.schedule(delay, ^{
        // 旧场景排队的检查不能触发新一轮授权。
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.scheduleVersion != version) return;
        self.scheduled = NO;
        [self attemptRequest];
    });
}

/// 发出请求前再检查状态，避免等待期间用户已在设置中作出选择。
- (void)attemptRequest {
    if (!self.active || self.requesting || self.completions.count == 0) return;
    HXDemoTrackingStatus status = self.statusProvider();
    if (status != HXDemoTrackingStatusUndetermined) {
        [self completeWithStatus:status];
        return;
    }
    if (!self.canPresent()) {
        [self scheduleAfter:0.5];
        return;
    }
    self.requesting = YES;
    __weak typeof(self) weakSelf = self;
    self.request(^(HXDemoTrackingStatus result) {
        // 未决定通常是系统暂时不能展示，保留调用方并延后再试。
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.requesting = NO;
        if (result == HXDemoTrackingStatusUndetermined) [self scheduleAfter:1.0];
        else [self completeWithStatus:result];
    });
}

/// 先清空等待队列再回调，允许完成回调中重新发起初始化。
- (void)completeWithStatus:(HXDemoTrackingStatus)status {
    NSArray<void (^)(BOOL)> *callbacks = self.completions;
    self.completions = @[];
    self.scheduleVersion++;
    self.scheduled = NO;
    for (void (^callback)(BOOL) in callbacks) callback(status == HXDemoTrackingStatusAuthorized);
}
@end
