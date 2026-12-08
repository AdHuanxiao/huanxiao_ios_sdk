#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
/// SDK 初始化状态变化通知，始终在主线程发送。
FOUNDATION_EXPORT NSNotificationName const HXDemoConfigurationDidChangeNotification;

/// 读取工程配置，并管理页面手动输入的广告位。
@interface HXDemoConfiguration : NSObject
/// 当前应用标识，来自配置文件。
@property (nonatomic, copy, readonly) NSString *appID;
/// 面向页面的初始化状态。
@property (nonatomic, copy, readonly) NSString *initializationStatus;
/// SDK 是否已可用。
@property (nonatomic, readonly) BOOL ready;
/// 隐私授权或 SDK 初始化尚未完成。
@property (nonatomic, readonly) BOOL initializing;
/// 全工程共用配置。
+ (instancetype)sharedConfiguration;
/// 支持的广告配置键。
+ (NSArray<NSString *> *)formats;
/// 校验标识符字符与长度。
+ (BOOL)isValidIdentifier:(NSString *)value;
/// 注入 Info 配置；存储参数仅用于清理旧版广告位覆盖。
- (instancetype)initWithDictionary:(NSDictionary *)dictionary defaults:(NSUserDefaults *)defaults;
/// 优先读取本次运行的手动输入，否则使用 Info 默认值。
- (NSString *)placementForFormat:(NSString *)format;
/// 手动输入只在本次运行有效，失败时保留原值。
- (BOOL)setPlacement:(NSString *)placement forFormat:(NSString *)format;
/// 清除本次运行的覆盖值，恢复 Info 配置。
- (void)resetPlacements;
/// 按接入文档异步初始化，可在失败后重试。
- (void)initializeSDK;
@end
NS_ASSUME_NONNULL_END
