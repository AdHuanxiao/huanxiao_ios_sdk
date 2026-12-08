#import "HXDemoBaseViewController.h"

NS_ASSUME_NONNULL_BEGIN
/// 四类广告共用接入页面，渲染方式由服务端决定。
@interface HXDemoAdViewController : HXDemoBaseViewController
/// format 支持 splash、interstitial、native、reward。
- (instancetype)initWithFormat:(NSString *)format;
@end
NS_ASSUME_NONNULL_END
