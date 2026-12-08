#import "HXDemoContentPlayerView.h"
#import "HXDemoPlayerArtwork.h"
#import "HXDemoTheme.h"
#import <AVFoundation/AVFoundation.h>

/// 透明区域不截获点击，只有内部广告参与命中。
@interface HXDemoPlayerOverlayView : UIView
@end
@implementation HXDemoPlayerOverlayView
/// 空宿主把事件交还给播放器，广告子视图保持可点击。
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return hit == self ? nil : hit;
}
@end

/// 仅区分本组件注册的 KVO。
static void *HXDemoContentPlayerObservation = &HXDemoContentPlayerObservation;

@interface HXDemoContentPlayerView () <UIGestureRecognizerDelegate>
/// 在全屏和普通页面之间共用同一播放引擎。
@property (nonatomic, strong) AVPlayer *player;
/// 原始播放资源，用于解除观察。
@property (nonatomic, strong) AVPlayerItem *item;
/// 视频实际画面层。
@property (nonatomic, strong) AVPlayerLayer *videoLayer;
/// 输出首帧前显示封面。
@property (nonatomic, strong) UIImageView *posterView;
/// 广告只在这块区域接收点击。
@property (nonatomic, strong, readwrite) UIView *advertisementHost;
/// 控件层的透明区域可穿透。
@property (nonatomic, strong) HXDemoPlayerOverlayView *controls;
/// 进度与操作的半透明底栏。
@property (nonatomic, strong) UIView *bottomBar;
/// 播放、暂停与重播复用一个按钮。
@property (nonatomic, strong) UIButton *playButton;
/// 本地静音开关。
@property (nonatomic, strong) UIButton *muteButton;
/// 全屏和收起按钮。
@property (nonatomic, strong) UIButton *fullscreenButton;
/// 横屏顶部返回按钮。
@property (nonatomic, strong) UIButton *backButton;
/// 可拖动的视频进度。
@property (nonatomic, strong) UISlider *slider;
/// 当前时间和总时长。
@property (nonatomic, strong) UILabel *timeLabel;
/// 加载及错误提示。
@property (nonatomic, strong) UILabel *statusLabel;
/// 真实用户暂停标记，不被页面中断覆盖。
@property (nonatomic, readwrite) BOOL userPaused;
/// 全屏只改变控件排版。
@property (nonatomic, readwrite) BOOL fullscreen;
/// 下一次允许播放时的意图，后台会清除。
@property (nonatomic) BOOL wantsPlayback;
/// 用户正在拖动进度。
@property (nonatomic) BOOL scrubbing;
/// 当前正在等待精确定位。
@property (nonatomic) BOOL seeking;
/// 避免连续定位重复通知页面。
@property (nonatomic) BOOL reportedSeeking;
/// 只恢复当前内容播放器接管的音频配置。
@property (nonatomic) BOOL audioOwned;
/// 接管前的类别、模式和选项快照。
@property (nonatomic, copy) NSDictionary *previousAudio;
/// 拖动前的播放意图。
@property (nonatomic) BOOL resumeAfterScrub;
/// 是否自然播放到结尾。
@property (nonatomic) BOOL ended;
/// 错误只上报一次。
@property (nonatomic) BOOL failed;
/// stop 后丢弃所有迟到回调。
@property (nonatomic) BOOL stopped;
/// 观察已建立，清理时只移除一次。
@property (nonatomic) BOOL observing;
/// 隐藏控件的旧延迟任务版本。
@property (nonatomic) NSUInteger controlsVersion;
/// 丢弃过期定位回调。
@property (nonatomic) NSUInteger seekVersion;
/// 加载完成前暂存章节位置。
@property (nonatomic, strong) NSNumber *pendingPosition;
/// 控件是否显示。
@property (nonatomic) BOOL controlsVisible;
/// 定时读取真实播放时间。
@property (nonatomic, strong) id progressObserver;
@end

@implementation HXDemoContentPlayerView

/// 视频直接使用视图背板，尺寸动画与控件保持同一条时间线。
+ (Class)layerClass { return AVPlayerLayer.class; }

/// 先建立界面，再观察播放状态，避免同步回调访问未创建控件。
- (instancetype)initWithURL:(NSURL *)url poster:(UIImage *)poster {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.backgroundColor = UIColor.blackColor;
    self.clipsToBounds = YES;
    [self buildInterface:poster];
    BOOL valid = url.isFileURL ? [NSFileManager.defaultManager fileExistsAtPath:url.path] :
        (url.host.length && [@[@"http", @"https"] containsObject:url.scheme.lowercaseString]);
    if (!valid) {
        __weak typeof(self) weakSelf = self;
        // 让调用方有机会先设置错误回调。
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf reportFailure:@"视频文件不存在或地址无效。"]; });
        return self;
    }
    self.item = [AVPlayerItem playerItemWithURL:url];
    self.player = [AVPlayer playerWithPlayerItem:self.item];
    self.videoLayer = (AVPlayerLayer *)self.layer;
    self.videoLayer.player = self.player;
    self.videoLayer.videoGravity = AVLayerVideoGravityResizeAspect;
    [self beginObserving];
    return self;
}

/// 实际播放状态不把缓冲或进度拖动算作播放。
- (BOOL)playing { return !self.stopped && self.player.timeControlStatus == AVPlayerTimeControlStatusPlaying; }

/// 画面、广告和控件从下到上独立排布。
- (void)buildInterface:(UIImage *)poster {
    self.posterView = [[UIImageView alloc] initWithImage:poster];
    self.posterView.contentMode = UIViewContentModeScaleAspectFit;
    [self addSubview:self.posterView];
    self.advertisementHost = [HXDemoPlayerOverlayView new];
    self.advertisementHost.clipsToBounds = YES;
    [self addSubview:self.advertisementHost];
    self.controls = [HXDemoPlayerOverlayView new];
    [self addSubview:self.controls];
    self.bottomBar = [UIView new];
    self.bottomBar.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.56];
    self.bottomBar.layer.cornerRadius = 12;
    [self.controls addSubview:self.bottomBar];
    self.playButton = [self button:@"play" label:@"播放视频" action:@selector(playTapped)];
    self.muteButton = [self button:@"sound" label:@"静音" action:@selector(muteTapped)];
    self.fullscreenButton = [self button:@"fullscreen" label:@"进入全屏" action:@selector(fullscreenTapped)];
    for (UIButton *button in @[self.playButton, self.muteButton, self.fullscreenButton]) [self.bottomBar addSubview:button];
    self.backButton = [self button:@"back" label:@"退出全屏" action:@selector(fullscreenTapped)];
    self.backButton.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.42];
    self.backButton.layer.cornerRadius = 12;
    self.backButton.hidden = YES;
    [self.controls addSubview:self.backButton];
    [self buildProgress];
    self.statusLabel = [HXDemoTheme label:@"正在准备视频…" size:13 weight:UIFontWeightMedium];
    self.statusLabel.textColor = UIColor.whiteColor;
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    [self.controls addSubview:self.statusLabel];
    self.controlsVisible = YES;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(videoTapped)];
    tap.delegate = self;
    tap.cancelsTouchesInView = NO;
    [self addGestureRecognizer:tap];
}

/// 按钮保留 44pt 点击范围，图形使用自绘小图标。
- (UIButton *)button:(NSString *)icon label:(NSString *)label action:(SEL)action {
    UIButton *button = [HXDemoTheme iconButton:@"" accessibilityLabel:label];
    [button setImage:[HXDemoPlayerArtwork iconNamed:icon] forState:UIControlStateNormal];
    button.tintColor = UIColor.whiteColor;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

/// 进度拖动采用独立回调，不冒充用户暂停。
- (void)buildProgress {
    self.slider = [UISlider new];
    self.slider.minimumTrackTintColor = HXDemoTheme.accentColor;
    self.slider.maximumTrackTintColor = [UIColor.whiteColor colorWithAlphaComponent:0.32];
    self.slider.thumbTintColor = UIColor.whiteColor;
    self.slider.enabled = NO;
    self.slider.accessibilityLabel = @"播放进度";
    [self.slider addTarget:self action:@selector(scrubBegan) forControlEvents:UIControlEventTouchDown];
    [self.slider addTarget:self action:@selector(scrubChanged) forControlEvents:UIControlEventValueChanged];
    [self.slider addTarget:self action:@selector(scrubEnded) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    self.timeLabel = [HXDemoTheme label:@"00:00 / 00:00" size:10 weight:UIFontWeightMedium];
    self.timeLabel.font = [UIFont monospacedDigitSystemFontOfSize:10 weight:UIFontWeightMedium];
    self.timeLabel.textColor = UIColor.whiteColor;
    self.timeLabel.textAlignment = NSTextAlignmentCenter;
    self.timeLabel.numberOfLines = 1;
    [self.bottomBar addSubview:self.slider];
    [self.bottomBar addSubview:self.timeLabel];
}

/// 观察回调只同步状态，不在重新挂载视图时重建资源。
- (void)beginObserving {
    [self.item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionNew context:HXDemoContentPlayerObservation];
    [self.item addObserver:self forKeyPath:@"duration" options:NSKeyValueObservingOptionNew context:HXDemoContentPlayerObservation];
    [self.player addObserver:self forKeyPath:@"timeControlStatus" options:NSKeyValueObservingOptionNew context:HXDemoContentPlayerObservation];
    [self.videoLayer addObserver:self forKeyPath:@"readyForDisplay" options:NSKeyValueObservingOptionNew context:HXDemoContentPlayerObservation];
    self.observing = YES;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(didEnd:) name:AVPlayerItemDidPlayToEndTimeNotification object:self.item];
    [center addObserver:self selector:@selector(didFail:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:self.item];
    [center addObserver:self selector:@selector(applicationInterrupted:) name:UIApplicationWillResignActiveNotification object:nil];
    [center addObserver:self selector:@selector(audioInterrupted:) name:AVAudioSessionInterruptionNotification object:nil];
    __weak typeof(self) weakSelf = self;
    // 主线程进度刷新只读取实际时间，拖动时保留用户预览值。
    self.progressObserver = [self.player addPeriodicTimeObserverForInterval:CMTimeMakeWithSeconds(0.25, 600) queue:dispatch_get_main_queue() usingBlock:^(CMTime time) { [weakSelf updateProgress]; }];
    [self synchronizeState];
}

/// SDK 与播放器的异步观察统一切到主线程。
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context != HXDemoContentPlayerObservation) { [super observeValueForKeyPath:keyPath ofObject:object change:change context:context]; return; }
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf synchronizeState]; });
}

/// 加载、首帧和播放状态共用一个显示入口。
- (void)synchronizeState {
    if (self.stopped || self.failed) return;
    if (self.item.status == AVPlayerItemStatusFailed) { [self reportFailure:self.item.error.localizedDescription ?: @"视频加载失败，请返回后重试。"]; return; }
    self.statusLabel.hidden = self.item.status == AVPlayerItemStatusReadyToPlay;
    if (self.videoLayer.readyForDisplay) self.posterView.hidden = YES;
    if (self.pendingPosition && self.item.status == AVPlayerItemStatusReadyToPlay && self.duration > 0) {
        NSTimeInterval seconds = self.pendingPosition.doubleValue;
        self.pendingPosition = nil;
        [self seekInternally:seconds resume:self.wantsPlayback];
        return;
    }
    [self updateProgress];
    [self updatePlayButton];
    if (self.playing) [self scheduleControlsHide];
    else if (!self.wantsPlayback) [self showControls:YES];
}

/// 非有限时长不进入进度计算。
- (NSTimeInterval)duration {
    NSTimeInterval duration = CMTimeGetSeconds(self.item.duration);
    return isfinite(duration) && duration > 0 ? duration : 0;
}
/// 时间展示固定使用分钟和秒，避免 NaN 进入格式化。
- (NSString *)timeText:(NSTimeInterval)seconds {
    NSUInteger value = isfinite(seconds) && seconds > 0 ? (NSUInteger)MIN(seconds, 359999) : 0;
    return [NSString stringWithFormat:@"%02lu:%02lu", (unsigned long)(value / 60), (unsigned long)(value % 60)];
}
/// 同步时间和进度，不覆盖拖动中的滑块。
- (void)updateProgress {
    if (self.stopped || self.scrubbing || self.seeking) return;
    NSTimeInterval current = CMTimeGetSeconds(self.player.currentTime);
    if (!isfinite(current) || current < 0) current = 0;
    NSTimeInterval duration = self.duration;
    self.slider.enabled = duration > 0 && !self.failed;
    self.slider.value = duration > 0 ? MIN(1, current / duration) : 0;
    self.timeLabel.text = [NSString stringWithFormat:@"%@ / %@", [self timeText:current], [self timeText:duration]];
}
/// 按钮反映播放意图，缓冲时也可以取消播放。
- (void)updatePlayButton {
    NSString *icon = self.ended ? @"replay" : (self.wantsPlayback ? @"pause" : @"play");
    [self.playButton setImage:[HXDemoPlayerArtwork iconNamed:icon] forState:UIControlStateNormal];
    self.playButton.accessibilityLabel = self.ended ? @"重新播放" : (self.wantsPlayback ? @"暂停视频" : @"播放视频");
    self.playButton.enabled = !self.failed && !self.stopped;
}

/// 播放入口只在前台可见时生效，不安排后台自动恢复。
- (void)play {
    if (self.stopped || self.failed || !self.player || !self.window || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    self.userPaused = NO;
    self.wantsPlayback = YES;
    if (self.onResume) self.onResume();
    if (self.ended) [self seekInternally:0 resume:YES];
    else if (!self.seeking && self.wantsPlayback) [self resumePlayback];
    [self updatePlayButton];
    [self showControls:YES];
}
/// 只有这个按钮分支会发出用户暂停事件。
- (void)playTapped {
    if (!self.wantsPlayback) { [self play]; return; }
    self.wantsPlayback = NO;
    self.userPaused = YES;
    self.resumeAfterScrub = NO;
    self.seekVersion++;
    self.seeking = NO;
    self.pendingPosition = nil;
    [self.player pause];
    [self releaseAudioSession];
    [self notifySeeking];
    [self updatePlayButton];
    [self showControls:YES];
    if (self.onUserPause) self.onUserPause();
}

/// 章节播放清理真实用户暂停；纯定位不会触发广告回调。
- (void)seekToSeconds:(NSTimeInterval)seconds playAfterSeek:(BOOL)play {
    if (self.stopped || self.failed || !isfinite(seconds) || seconds < 0) return;
    BOOL resume = play && self.window && UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    if (resume) { self.userPaused = NO; if (self.onResume) self.onResume(); }
    [self seekInternally:seconds resume:resume];
}
/// 精确定位通过版本隔离旧回调，中断后不会被迟到回调恢复。
- (void)seekInternally:(NSTimeInterval)seconds resume:(BOOL)resume {
    self.wantsPlayback = resume;
    self.ended = NO;
    [self.player pause];
    NSUInteger version = ++self.seekVersion;
    self.seeking = YES;
    [self notifySeeking];
    [self showControls:YES];
    [self updatePlayButton];
    if (self.item.status != AVPlayerItemStatusReadyToPlay || self.duration <= 0) {
        self.pendingPosition = @(seconds);
        return;
    }
    self.pendingPosition = nil;
    NSTimeInterval target = MIN(seconds, self.duration);
    __weak typeof(self) weakSelf = self;
    // 完成后重新核对意图与前台状态，不使用旧的 resume 值。
    [self.player seekToTime:CMTimeMakeWithSeconds(target, 600) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished) {
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) self = weakSelf;
            if (!self || self.stopped || version != self.seekVersion) return;
            self.seeking = NO;
            self.ended = finished && target >= self.duration - 0.01;
            if (self.ended) self.wantsPlayback = NO;
            if (finished && self.wantsPlayback && self.window && UIApplication.sharedApplication.applicationState == UIApplicationStateActive) [self resumePlayback];
            else self.wantsPlayback = NO;
            if (!self.wantsPlayback) [self releaseAudioSession];
            [self notifySeeking];
            [self updatePlayButton]; [self updateProgress]; [self showControls:YES];
        });
    }];
}
/// 拖动只记录原播放意图，不修改用户暂停状态。
- (void)scrubBegan {
    if (self.stopped || self.failed) return;
    self.scrubbing = YES;
    self.resumeAfterScrub = self.wantsPlayback;
    self.seekVersion++;
    self.seeking = NO;
    [self.player pause];
    [self notifySeeking];
    [self showControls:YES];
}
/// 拖动时预览目标时间，不连续发起昂贵的定位。
- (void)scrubChanged {
    self.timeLabel.text = [NSString stringWithFormat:@"%@ / %@", [self timeText:self.slider.value * self.duration], [self timeText:self.duration]];
}
/// 松手后按拖动前意图继续，暂停中的拖动仍保持暂停。
- (void)scrubEnded {
    if (!self.scrubbing || self.stopped) return;
    self.scrubbing = NO;
    [self seekInternally:self.slider.value * self.duration resume:self.resumeAfterScrub];
}

/// 页面中断保留 userPaused，仅取消本轮自动播放意图。
- (void)pauseForInterruption {
    if (self.stopped) return;
    self.wantsPlayback = NO;
    self.resumeAfterScrub = NO;
    self.pendingPosition = nil;
    self.seekVersion++;
    self.seeking = NO;
    self.scrubbing = NO;
    [self.player pause];
    [self releaseAudioSession];
    [self notifySeeking];
    [self updatePlayButton];
    [self showControls:YES];
}
/// 应用失活立即暂停，返回前台不自动恢复。
- (void)applicationInterrupted:(NSNotification *)notification { [self pauseForInterruption]; }
/// 音频中断也只暂停，不将系统中断算作广告触发。
- (void)audioInterrupted:(NSNotification *)notification {
    if ([notification.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] != AVAudioSessionInterruptionTypeBegan) return;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf pauseForInterruption]; });
}
/// 自然结束展示重播，不触发用户暂停广告。
- (void)didEnd:(NSNotification *)notification {
    __weak typeof(self) weakSelf = self;
    NSUInteger version = self.seekVersion;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self || self.stopped || self.failed || self.seeking || self.scrubbing || version != self.seekVersion) return;
        if (self.duration > 0 && CMTimeGetSeconds(self.player.currentTime) < self.duration - 0.05) return;
        self.ended = YES; self.wantsPlayback = NO; self.userPaused = NO;
        [self releaseAudioSession];
        [self updatePlayButton]; [self updateProgress]; [self showControls:YES];
    });
}
/// 播放期间的失败也走统一提示。
- (void)didFail:(NSNotification *)notification {
    NSString *message = [notification.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey] localizedDescription] ?: @"视频播放失败，请返回后重试。";
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf reportFailure:message]; });
}
/// 真实错误保留控制栏与返回入口，只停止播放操作。
- (void)reportFailure:(NSString *)message {
    if (self.stopped || self.failed) return;
    self.failed = YES;
    [self pauseForInterruption];
    self.statusLabel.text = message;
    self.statusLabel.hidden = NO;
    self.slider.enabled = NO;
    if (self.onFailure) self.onFailure(message);
}

/// 页面只感知定位是否还在进行，不重新制造暂停事件。
- (void)notifySeeking {
    BOOL active = self.seeking || self.scrubbing || self.pendingPosition != nil;
    if (self.reportedSeeking == active) return;
    self.reportedSeeking = active;
    if (self.onSeekingChange) self.onSeekingChange(active);
}
/// 外部已改音频配置时放弃恢复，避免覆盖 SDK 的播放会话。
- (BOOL)ownsCurrentAudioConfiguration {
    AVAudioSession *audio = AVAudioSession.sharedInstance;
    return self.audioOwned && [audio.category isEqualToString:AVAudioSessionCategoryPlayback] &&
        [audio.mode isEqualToString:AVAudioSessionModeMoviePlayback] && audio.categoryOptions == 0;
}
/// 开始内容播放前启用视频音频模式，静音按钮仍控制当前 AVPlayer。
- (void)resumePlayback {
    if (!self.wantsPlayback || self.stopped || self.failed || !self.window || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    AVAudioSession *audio = AVAudioSession.sharedInstance;
    if (![self ownsCurrentAudioConfiguration]) {
        self.audioOwned = NO;
        self.previousAudio = @{@"category":audio.category, @"mode":audio.mode, @"options":@(audio.categoryOptions)};
        NSError *error = nil;
        BOOL configured = [audio setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeMoviePlayback options:0 error:&error];
        self.audioOwned = configured;
        if (!configured || ![audio setActive:YES error:&error]) {
            [self releaseAudioSession];
            [self reportFailure:error.localizedDescription ?: @"无法开启视频声音，请稍后重试。"]; return;
        }
    }
    [self.player play];
}
/// 用户暂停先归还音频，再让页面展示 SDK 广告。
- (void)releaseAudioSession {
    BOOL restore = [self ownsCurrentAudioConfiguration];
    NSDictionary *previous = self.previousAudio;
    self.audioOwned = NO; self.previousAudio = nil;
    if (!restore) return;
    AVAudioSession *audio = AVAudioSession.sharedInstance;
    NSError *error = nil;
    if (![audio setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:&error]) {
        NSLog(@"[Demo Player] 音频会话释放失败：%@", error.localizedDescription); return;
    }
    if (previous && ![audio setCategory:previous[@"category"] mode:previous[@"mode"] options:[previous[@"options"] unsignedIntegerValue] error:&error])
        NSLog(@"[Demo Player] 音频配置恢复失败：%@", error.localizedDescription);
}

/// 静音仅修改当前内容播放器。
- (void)muteTapped {
    self.player.muted = !self.player.muted;
    [self.muteButton setImage:[HXDemoPlayerArtwork iconNamed:self.player.muted ? @"muted" : @"sound"] forState:UIControlStateNormal];
    self.muteButton.accessibilityLabel = self.player.muted ? @"开启声音" : @"静音";
    [self showControls:YES];
}
/// 页面负责横屏容器，播放器只通知用户意图。
- (void)fullscreenTapped { [self showControls:YES]; if (self.onFullscreenToggle) self.onFullscreenToggle(); }
/// 横屏返回与全屏按钮共用状态，视频资源不变。
- (void)setFullscreen:(BOOL)fullscreen {
    _fullscreen = fullscreen;
    self.backButton.hidden = !fullscreen;
    [self.fullscreenButton setImage:[HXDemoPlayerArtwork iconNamed:fullscreen ? @"shrink" : @"fullscreen"] forState:UIControlStateNormal];
    self.fullscreenButton.accessibilityLabel = fullscreen ? @"退出全屏" : @"进入全屏";
    [self setNeedsLayout]; [self showControls:YES];
}
/// 广告和操作控件自己处理点击，不同时切换控制栏。
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if ([touch.view isDescendantOfView:self.advertisementHost]) return NO;
    for (UIView *view = touch.view; view && view != self; view = view.superview) if ([view isKindOfClass:UIControl.class]) return NO;
    return YES;
}
/// 暂停时保持操作可见，播放中点击画面切换控件。
- (void)videoTapped { [self showControls:!self.wantsPlayback || !self.controlsVisible]; }
/// 控件只做局部淡入淡出，广告层始终独立显示。
- (void)showControls:(BOOL)visible {
    self.controlsVersion++;
    self.controlsVisible = visible;
    self.controls.userInteractionEnabled = visible;
    [HXDemoTheme animateView:self changes:^{ self.controls.alpha = visible ? 1 : 0; }];
    if (visible) [self scheduleControlsHide];
}
/// 播放中的延迟隐藏可被任何新交互或中断取消。
- (void)scheduleControlsHide {
    if (!self.playing || !self.wantsPlayback || self.scrubbing || self.seeking) return;
    NSUInteger version = ++self.controlsVersion;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (self && !self.stopped && version == self.controlsVersion && self.playing && self.wantsPlayback && !self.scrubbing && !self.seeking) [self showControls:NO];
    });
}

/// 横屏避开刘海与底部手势区，广告不覆盖播放操作。
- (void)layoutSubviews {
    [super layoutSubviews];
    self.posterView.frame = self.bounds;
    self.controls.frame = self.bounds;
    UIEdgeInsets safe = self.safeAreaInsets;
    CGFloat width = self.bounds.size.width, height = self.bounds.size.height;
    CGFloat left = safe.left + 8, right = safe.right + 8;
    self.bottomBar.frame = CGRectMake(left, MAX(0, height - safe.bottom - 56), MAX(1, width - left - right), 48);
    CGFloat barWidth = self.bottomBar.bounds.size.width;
    self.playButton.frame = CGRectMake(2, 2, 44, 44);
    self.muteButton.frame = CGRectMake(barWidth - 90, 2, 44, 44);
    self.fullscreenButton.frame = CGRectMake(barWidth - 46, 2, 44, 44);
    self.slider.frame = CGRectMake(50, 0, MAX(1, barWidth - 144), 28);
    self.timeLabel.frame = CGRectMake(50, 28, MAX(1, barWidth - 144), 16);
    self.backButton.frame = CGRectMake(left, safe.top + 6, 44, 44);
    CGFloat top = self.fullscreen ? safe.top + 56 : 8;
    self.advertisementHost.frame = CGRectMake(left, top, MAX(1, width - left - right), MAX(0, CGRectGetMinY(self.bottomBar.frame) - top - 8));
    self.statusLabel.frame = CGRectInset(self.advertisementHost.frame, 12, 8);
}

/// 停止后释放播放器观察、延迟任务和媒体资源。
- (void)stop {
    if (self.stopped) return;
    self.stopped = YES; self.wantsPlayback = NO;
    self.seekVersion++; self.controlsVersion++;
    self.pendingPosition = nil;
    [self.player pause];
    [self releaseAudioSession];
    if (self.progressObserver) [self.player removeTimeObserver:self.progressObserver];
    self.progressObserver = nil;
    if (self.observing) {
        [self.item removeObserver:self forKeyPath:@"status" context:HXDemoContentPlayerObservation];
        [self.item removeObserver:self forKeyPath:@"duration" context:HXDemoContentPlayerObservation];
        [self.player removeObserver:self forKeyPath:@"timeControlStatus" context:HXDemoContentPlayerObservation];
        [self.videoLayer removeObserver:self forKeyPath:@"readyForDisplay" context:HXDemoContentPlayerObservation];
    }
    self.observing = NO;
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [self.player replaceCurrentItemWithPlayerItem:nil];
    self.videoLayer.player = nil;
}
/// 页面销毁时不会留下进度观察或继续播放声音。
- (void)dealloc { [self stop]; }
@end
