#import "HXDemoFeedPlaceholderView.h"
#import <QuartzCore/QuartzCore.h>

@interface HXDemoFeedPlaceholderView ()
/// 双列占位采用不同封面比例。
@property (nonatomic) BOOL compact;
/// 同批次卡片的顺序。
@property (nonatomic) NSUInteger index;
/// 封面、标题和作者的灰色占位。
@property (nonatomic, copy) NSArray<UIView *> *blocks;
/// 扫光仅覆盖卡片内部。
@property (nonatomic, strong) CAGradientLayer *shimmer;
@end

@implementation HXDemoFeedPlaceholderView
/// 扫光和真实内容共用圆角，不显示虚构广告素材。
- (instancetype)initWithCompact:(BOOL)compact index:(NSUInteger)index {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _compact = compact; _index = index;
    self.backgroundColor = UIColor.whiteColor;
    self.layer.cornerRadius = 16;
    self.clipsToBounds = YES;
    self.userInteractionEnabled = NO;
    self.accessibilityLabel = @"内容加载中";
    NSMutableArray *blocks = [NSMutableArray array];
    for (NSUInteger i = 0; i < 4; i++) {
        UIView *block = [UIView new];
        block.backgroundColor = [UIColor colorWithWhite:0.93 alpha:1];
        block.layer.cornerRadius = i ? 5 : 12;
        [self addSubview:block];
        [blocks addObject:block];
    }
    _blocks = [blocks copy];
    _shimmer = [CAGradientLayer layer];
    _shimmer.colors = @[(id)UIColor.clearColor.CGColor, (id)[UIColor colorWithWhite:1 alpha:0.72].CGColor, (id)UIColor.clearColor.CGColor];
    _shimmer.startPoint = CGPointMake(0, 0.5); _shimmer.endPoint = CGPointMake(1, 0.5);
    [self.layer addSublayer:_shimmer];
    for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIAccessibilityReduceMotionStatusDidChangeNotification]) {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateShimmer) name:name object:nil];
    }
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(stopShimmer) name:UIApplicationWillResignActiveNotification object:nil];
    return self;
}
/// 封面高低交错，列表保留完整作者栏。
- (CGFloat)preferredHeightForWidth:(CGFloat)width {
    return self.compact ? width * (self.index % 3 == 0 ? 1.2 : 0.86) + 100 : (width - 24) * 0.68 + 180;
}
/// 占位留白与真实卡片接近，不让布局先挤成一条线。
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    CGFloat coverY = self.compact ? 0 : 60;
    CGFloat coverHeight = [self preferredHeightForWidth:width] - (self.compact ? 100 : 180);
    self.blocks[0].frame = CGRectMake(self.compact ? 0 : 12, coverY, width - (self.compact ? 0 : 24), coverHeight);
    CGFloat y = coverY + coverHeight + 14;
    self.blocks[1].frame = CGRectMake(12, y, MAX(1, width - 28), 14);
    self.blocks[2].frame = CGRectMake(12, y + 23, MAX(1, width * 0.62), 12);
    self.blocks[3].frame = CGRectMake(12, self.compact ? y + 50 : 20, MAX(1, width * 0.42), 16);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    self.shimmer.frame = self.bounds;
    [CATransaction commit];
    [self updateShimmer];
}
/// 只有屏幕上的占位播放，后台和减少动态效果时停用。
- (void)updateShimmer {
    BOOL active = self.window && UIApplication.sharedApplication.applicationState == UIApplicationStateActive && !UIAccessibilityIsReduceMotionEnabled();
    if (!active) { [self.shimmer removeAnimationForKey:@"loading"]; return; }
    if ([self.shimmer animationForKey:@"loading"] || self.bounds.size.width <= 0) return;
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
    animation.fromValue = @(-self.bounds.size.width); animation.toValue = @(self.bounds.size.width);
    animation.duration = 1.15; animation.repeatCount = HUGE_VALF;
    [self.shimmer addAnimation:animation forKey:@"loading"];
}
/// 复用或离屏时同步播放状态。
- (void)didMoveToWindow { [super didMoveToWindow]; [self updateShimmer]; }
/// 收到退后台通知就停，不等待应用状态切换。
- (void)stopShimmer { [self.shimmer removeAnimationForKey:@"loading"]; }
/// 观察者不跨卡片生命周期保留。
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
@end
