#import "DemoCrashTestRunner.h"
#if DEBUG
#import <HuanxiaoAds/HXAdsSDK.h>
#import <UIKit/UIKit.h>

/// 在 SDK 清理初始化参数时触发越界。
@interface DemoCrashThrowingString : NSString
/// 是否进入错误操作。
@property (nonatomic, readonly) BOOL didAttempt;
/// 错误操作是否意外返回。
@property (nonatomic, readonly) BOOL didReturn;
@end

@implementation DemoCrashThrowingString
/// 提供 NSString 子类所需的长度。
- (NSUInteger)length { return 4; }
/// 提供 NSString 子类所需的字符读取。
- (unichar)characterAtIndex:(NSUInteger)index { return [@"demo" characterAtIndex:index]; }
/// 由公开初始化入口触发真实数组越界。
- (NSString *)stringByTrimmingCharactersInSet:(NSCharacterSet *)set {
    _didAttempt = YES;
    NSArray *items = @[@"Demo"];
    NSString *result = [items objectAtIndex:items.count];
    _didReturn = YES;
    return result;
}
@end

/// 保留媒体类名，避免将宿主异常误归因给 SDK。
@interface DemoHostUncaughtCrash : NSObject
/// 在主线程抛出真实越界异常。
+ (void)raiseWithIdentifier:(NSString *)identifier __attribute__((disable_tail_calls));
/// 启动独立线程，避免经过 dispatch 的异常边界。
+ (void)startBackgroundWithIdentifier:(NSString *)identifier;
/// 在后台线程抛出真实越界异常。
+ (void)raiseBackgroundWithIdentifier:(NSString *)identifier __attribute__((disable_tail_calls));
@end

@implementation DemoHostUncaughtCrash
/// 编号仅写本地日志，不改写系统异常。
+ (void)raiseWithIdentifier:(NSString *)identifier {
    NSLog(@"[DemoCrashTest] local_test_id=%@ operation=host_array_bounds", identifier);
    NSArray *items = @[@"Demo"];
    (void)[items objectAtIndex:items.count];
}
/// 让系统在线程入口记录真实崩溃。
+ (void)startBackgroundWithIdentifier:(NSString *)identifier {
    [NSThread detachNewThreadSelector:@selector(raiseBackgroundWithIdentifier:) toTarget:self withObject:identifier];
}
/// 后台异常不由 Demo 捕获。
+ (void)raiseBackgroundWithIdentifier:(NSString *)identifier {
    @autoreleasepool {
        NSLog(@"[DemoCrashTest] local_test_id=%@ operation=host_background_array_bounds", identifier);
        NSArray *items = @[@"Demo"];
        (void)[items objectAtIndex:items.count];
    }
}
@end

@interface DemoCrashTestRunner ()
/// 本轮使用的 SDK 实例。
@property (nonatomic, strong) HXAdsSDK *sdk;
@end

@implementation DemoCrashTestRunner
/// 保存依赖，构造时不触发任何测试。
- (instancetype)initWithSDK:(HXAdsSDK *)sdk {
    if ((self = [super init])) _sdk = sdk;
    return self;
}
/// 状态读取异常时禁止测试。
- (BOOL)isReady {
    @try { return self.sdk.isInitialized; }
    @catch (NSException *exception) {
        NSLog(@"[DemoCrashTest] 状态读取失败：%@", exception.name);
        return NO;
    }
}
/// 仅接受主线程、已初始化实例和非空编号。
- (BOOL)acceptsIdentifier:(NSString *)identifier {
    return NSThread.isMainThread && self.isReady && [identifier isKindOfClass:NSString.class] &&
        [identifier stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0;
}
/// 通过公开参数边界确认 SDK 自身完成捕获。
- (BOOL)runCaughtScenario:(DemoCrashTestScenario)scenario identifier:(NSString *)identifier {
    @try {
        if (scenario != DemoCrashTestScenarioInitializationCaught || ![self acceptsIdentifier:identifier]) return NO;
        NSLog(@"[DemoCrashTest] local_test_id=%@ operation=initialization_input_array_bounds", identifier);
        DemoCrashThrowingString *input = [DemoCrashThrowingString new];
        __block BOOL rejected = NO;
        // 仅失败回调和原状态保持同时成立才算通过。
        [self.sdk initializeWithAppID:input completion:^(BOOL success, NSError *error) {
            rejected = !success && error != nil;
        }];
        return input.didAttempt && !input.didReturn && rejected && self.sdk.isInitialized;
    } @catch (NSException *exception) {
        NSLog(@"[DemoCrashTest] SDK 未安全返回：%@", exception.name);
        return NO;
    }
}
/// 延后执行，确保真实崩溃发生在本方法的捕获范围之外。
- (BOOL)scheduleFatalScenario:(DemoCrashTestScenario)scenario identifier:(NSString *)identifier {
    @try {
        if (![self acceptsIdentifier:identifier]) return NO;
        Class target = DemoHostUncaughtCrash.class;
        SEL action = NULL;
        switch (scenario) {
            case DemoCrashTestScenarioHostUncaught: action = @selector(raiseWithIdentifier:); break;
            case DemoCrashTestScenarioHostBackgroundThread: action = @selector(startBackgroundWithIdentifier:); break;
            default: return NO;
        }
        if (![target respondsToSelector:action]) return NO;
        [target performSelector:action withObject:[identifier copy] afterDelay:0.2];
        return YES;
    } @catch (NSException *exception) {
        NSLog(@"[DemoCrashTest] 安排崩溃失败：%@", exception.name);
        return NO;
    }
}
@end
#endif
