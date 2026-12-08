#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 普通内容播放器，全屏切换只移动视图，不重建播放引擎。
@interface HXDemoContentPlayerView : UIView
/// 当前是否实际播放。
@property (nonatomic, readonly) BOOL playing;
/// 是否由用户明确点击暂停。
@property (nonatomic, readonly) BOOL userPaused;
/// 当前是否使用横屏控件布局。
@property (nonatomic, readonly) BOOL fullscreen;
/// 视频上方、操作栏下方的广告区域，空白处可穿透点击。
@property (nonatomic, strong, readonly) UIView *advertisementHost;
/// 只有用户点击暂停才触发。
@property (nonatomic, copy, nullable) void (^onUserPause)(void);
/// 点击播放或章节播放后通知页面收起暂停广告。
@property (nonatomic, copy, nullable) void (^onResume)(void);
/// 拖动或定位期间暂时收起广告，结束不冒充用户暂停。
@property (nonatomic, copy, nullable) void (^onSeekingChange)(BOOL seeking);
/// 全屏按钮与横屏返回由页面统一处理。
@property (nonatomic, copy, nullable) void (^onFullscreenToggle)(void);
/// 真实播放错误只通知一次。
@property (nonatomic, copy, nullable) void (^onFailure)(NSString *message);
/// 使用本地或 HTTP(S) 视频与封面建立播放器。
- (instancetype)initWithURL:(NSURL *)url poster:(UIImage *)poster;
/// 切换控件排版，保持原播放器与进度。
- (void)setFullscreen:(BOOL)fullscreen;
/// 前台可见时播放，结束后从头重播。
- (void)play;
/// 章节跳转可以继续播放，暂停状态下也能只调整进度。
- (void)seekToSeconds:(NSTimeInterval)seconds playAfterSeek:(BOOL)play;
/// 页面覆盖或应用失活时暂停，不触发用户暂停回调。
- (void)pauseForInterruption;
/// 永久停止并移除观察与延迟任务，可重复调用。
- (void)stop;
@end

NS_ASSUME_NONNULL_END
