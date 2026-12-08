#import "HXDemoVideoView.h"
#import <AVFoundation/AVFoundation.h>

@interface HXDemoVideoView ()
/// 广告拥有播放器，播放器不反向持有广告。
@property (nonatomic, weak) HXNativeAd *ad;
/// 实际播放引擎。
@property (nonatomic, strong) AVPlayer *player;
/// 视频画面层。
@property (nonatomic, strong) AVPlayerLayer *playerLayer;
/// 每半秒观察一次播放进度。
@property (nonatomic, strong) id progressObserver;
/// 是否已经回传首次播放。
@property (nonatomic) BOOL started;
/// 是否已经播放结束。
@property (nonatomic) BOOL finished;
/// 当前播放失败是否已经上报。
@property (nonatomic) BOOL failed;
/// 停止后丢弃已排队的进度和错误事件。
@property (nonatomic) BOOL stopped;
/// 是否正在观察播放器状态。
@property (nonatomic) BOOL observing;
@end

@implementation HXDemoVideoView

/// 创建播放器；何时播放由 SDK 的可见性回调决定。
- (instancetype)initWithAd:(HXNativeAd *)ad {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _ad = ad;
    self.backgroundColor = UIColor.blackColor;
    NSURL *url = [NSURL URLWithString:ad.renderData.videoUrl ?: @""];
    if (!url.host.length || ![@[@"https", @"http"] containsObject:url.scheme.lowercaseString]) return self;
    _player = [AVPlayer playerWithURL:url];
    _player.muted = ad.videoMuted;
    _playerLayer = [AVPlayerLayer playerLayerWithPlayer:_player];
    _playerLayer.videoGravity = AVLayerVideoGravityResizeAspect;
    [self.layer addSublayer:_playerLayer];
    [_player.currentItem addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionNew context:NULL];
    _observing = YES;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(didFinish:) name:AVPlayerItemDidPlayToEndTimeNotification object:_player.currentItem];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(didFail:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:_player.currentItem];
    __weak typeof(self) weakSelf = self;
    _progressObserver = [_player addPeriodicTimeObserverForInterval:CMTimeMakeWithSeconds(0.5, 600) queue:dispatch_get_main_queue() usingBlock:^(CMTime time) { [weakSelf updateProgress:time]; }];
    return self;
}

/// 将真实播放时间回传给 SDK，开始播放只报一次。
- (void)updateProgress:(CMTime)time {
    if (self.stopped) return;
    NSTimeInterval seconds = CMTimeGetSeconds(time);
    NSTimeInterval duration = CMTimeGetSeconds(self.player.currentItem.duration);
    if (!isfinite(seconds) || seconds <= 0 || self.failed || self.finished) return;
    if (!self.started) {
        self.started = YES;
        [self.ad notifyCustomVideoDidStart];
        if (self.onEvent) self.onEvent(@"自定义视频开始", @"播放器已输出画面");
    }
    if (isfinite(duration) && duration > 0) [self.ad notifyCustomVideoDidReachProgress:MIN(1, seconds / duration)];
}

/// 播放到结尾后回传完成，不据此发放奖励。
- (void)didFinish:(NSNotification *)notification {
    if (self.stopped || self.finished || self.failed) return;
    self.finished = YES;
    [self.ad notifyCustomVideoDidComplete];
    if (self.onEvent) self.onEvent(@"自定义视频完成", @"已回传播放统计");
}

/// 记录真实播放错误，避免重复回传。
- (void)reportFailure:(NSError *)error {
    if (self.stopped || self.failed) return;
    self.failed = YES;
    [self.ad notifyCustomVideoDidFailWithError:error];
    if (self.onEvent) self.onEvent(@"自定义视频失败", error.localizedDescription ?: @"视频地址无效");
}

/// 播放期间的资源错误。
- (void)didFail:(NSNotification *)notification {
    [self reportFailure:notification.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey]];
}

/// 加载阶段的资源错误统一切回主线程处理。
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if ([keyPath isEqualToString:@"status"]) {
        if (self.player.currentItem.status == AVPlayerItemStatusFailed) {
            __weak typeof(self) weakSelf = self;
            dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf reportFailure:weakSelf.player.currentItem.error]; });
        }
    } else [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

/// 广告可见时恢复播放器。
- (void)nativeAdRequestResumeVideo:(HXNativeAd *)nativeAd {
    if (nativeAd != self.ad || self.stopped || self.finished || self.failed) return;
    if (!self.player) { [self reportFailure:nil]; return; }
    [self.player play];
}
/// 广告不可见或打开落地页时暂停。
- (void)nativeAdRequestPauseVideo:(HXNativeAd *)nativeAd { if (nativeAd == self.ad) [self.player pause]; }
/// SDK 静音变化同步到播放器。
- (void)nativeAd:(HXNativeAd *)nativeAd requestMuteVideo:(BOOL)muted { if (nativeAd == self.ad) self.player.muted = muted; }
/// SDK 关闭广告后解除播放观察。
- (void)nativeAdRequestStopVideo:(HXNativeAd *)nativeAd { if (nativeAd == self.ad) [self stop]; }
/// 画面随容器尺寸调整。
- (void)layoutSubviews { [super layoutSubviews]; self.playerLayer.frame = self.bounds; }

/// 停止播放并释放所有观察者，可重复调用。
- (void)stop {
    if (self.stopped) return;
    self.stopped = YES;
    [self.player pause];
    if (self.progressObserver) [self.player removeTimeObserver:self.progressObserver];
    self.progressObserver = nil;
    if (self.observing) [self.player.currentItem removeObserver:self forKeyPath:@"status"];
    self.observing = NO;
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self.player replaceCurrentItemWithPlayerItem:nil];
}
/// 页面释放后不留下视频与定时回调。
- (void)dealloc { [self stop]; }
@end
