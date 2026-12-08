#import "HXDemoHomeArtwork.h"
#import "HXDemoTheme.h"

@implementation HXDemoHomeArtwork

/// 相同网格与底色让各个入口保持一致。
+ (UIImage *)iconForFormat:(NSString *)format {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(48, 48)];
    // 图形直接由路径绘制，保持小尺寸清晰。
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [[HXDemoTheme.accentColor colorWithAlphaComponent:0.07] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 48, 48) cornerRadius:14] fill];
        if ([format isEqualToString:@"splash"]) [self drawSplash];
        else if ([format isEqualToString:@"interstitial"]) [self drawInterstitial];
        else if ([format isEqualToString:@"reward"]) [self drawReward];
        else if ([format isEqualToString:@"feed-list"]) [self drawList];
        else if ([format isEqualToString:@"feed-waterfall"]) [self drawWaterfall];
        else if ([format isEqualToString:@"feed-banner"]) [self drawBanner];
        else if ([format isEqualToString:@"feed-video"]) [self drawVideo];
        else [self drawNative];
    }];
}

/// 线条统一圆角、圆头和粗细。
+ (UIBezierPath *)linePath {
    UIBezierPath *path = [UIBezierPath bezierPath];
    path.lineWidth = 1.8;
    path.lineJoinStyle = kCGLineJoinRound;
    path.lineCapStyle = kCGLineCapRound;
    return path;
}

/// 轮廓使用品牌蓝，底色保持轻盈。
+ (void)outlineRect:(CGRect)rect radius:(CGFloat)radius {
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    path.lineWidth = 1.8;
    [HXDemoTheme.accentColor setStroke];
    [path stroke];
}

/// 仅以深浅两种蓝区分主体与辅助形状。
+ (void)fillRect:(CGRect)rect radius:(CGFloat)radius strong:(BOOL)strong {
    [[HXDemoTheme.accentColor colorWithAlphaComponent:strong ? 1 : 0.18] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius] fill];
}

/// 两点连线用于标题、文本与分页符号。
+ (void)lineFrom:(CGPoint)start to:(CGPoint)end {
    UIBezierPath *path = self.linePath;
    [path moveToPoint:start];
    [path addLineToPoint:end];
    [HXDemoTheme.accentColor setStroke];
    [path stroke];
}

/// 开屏用完整手机画幅和启动光点表达。
+ (void)drawSplash {
    [self outlineRect:CGRectMake(13, 6.5, 22, 35) radius:5];
    [self fillRect:CGRectMake(16, 12, 16, 22) radius:2.5 strong:NO];
    [self lineFrom:CGPointMake(21, 9.5) to:CGPointMake(27, 9.5)];
    [self lineFrom:CGPointMake(21, 38) to:CGPointMake(27, 38)];
    UIBezierPath *spark = self.linePath;
    [spark moveToPoint:CGPointMake(24, 17)];
    [spark addLineToPoint:CGPointMake(26, 21)];
    [spark addLineToPoint:CGPointMake(30, 23)];
    [spark addLineToPoint:CGPointMake(26, 25)];
    [spark addLineToPoint:CGPointMake(24, 29)];
    [spark addLineToPoint:CGPointMake(22, 25)];
    [spark addLineToPoint:CGPointMake(18, 23)];
    [spark addLineToPoint:CGPointMake(22, 21)];
    [spark closePath];
    [HXDemoTheme.accentColor setFill];
    [spark fill];
}

/// 插屏是页面上方独立出现的内容卡片。
+ (void)drawInterstitial {
    [self fillRect:CGRectMake(9, 7, 27, 33) radius:4 strong:NO];
    [self outlineRect:CGRectMake(9, 7, 27, 33) radius:4];
    [self lineFrom:CGPointMake(14, 12) to:CGPointMake(25, 12)];
    [UIColor.whiteColor setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 16, 26, 20) cornerRadius:4] fill];
    [self outlineRect:CGRectMake(14, 16, 26, 20) radius:4];
    [self fillRect:CGRectMake(18, 20, 18, 7) radius:2 strong:NO];
    [self fillRect:CGRectMake(22, 30, 10, 2.5) radius:1.25 strong:YES];
}

/// 信息流用文章中的图片卡表达原生嵌入。
+ (void)drawNative {
    [self outlineRect:CGRectMake(10, 7, 28, 34) radius:4];
    [self lineFrom:CGPointMake(15, 12) to:CGPointMake(28, 12)];
    [self fillRect:CGRectMake(14, 17, 20, 13) radius:2.5 strong:NO];
    UIBezierPath *landscape = self.linePath;
    [landscape moveToPoint:CGPointMake(16, 27)];
    [landscape addLineToPoint:CGPointMake(21, 22)];
    [landscape addLineToPoint:CGPointMake(25, 26)];
    [landscape addLineToPoint:CGPointMake(29, 23)];
    [landscape addLineToPoint:CGPointMake(32, 27)];
    [HXDemoTheme.accentColor setStroke];
    [landscape stroke];
    [self lineFrom:CGPointMake(15, 34) to:CGPointMake(30, 34)];
    [self lineFrom:CGPointMake(15, 37.5) to:CGPointMake(24, 37.5)];
}

/// 激励视频用播放画面与奖励徽章表达。
+ (void)drawReward {
    [self fillRect:CGRectMake(7, 9, 34, 23) radius:4 strong:NO];
    [self outlineRect:CGRectMake(7, 9, 34, 23) radius:4];
    UIBezierPath *play = self.linePath;
    [play moveToPoint:CGPointMake(20, 15)];
    [play addLineToPoint:CGPointMake(29, 20.5)];
    [play addLineToPoint:CGPointMake(20, 26)];
    [play closePath];
    [HXDemoTheme.accentColor setFill];
    [play fill];
    [UIColor.whiteColor setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(28, 26, 15, 15)] fill];
    [self outlineRect:CGRectMake(29, 27, 13, 13) radius:6.5];
    UIBezierPath *reward = self.linePath;
    [reward moveToPoint:CGPointMake(35.5, 30)];
    [reward addLineToPoint:CGPointMake(39, 33.5)];
    [reward addLineToPoint:CGPointMake(35.5, 37)];
    [reward addLineToPoint:CGPointMake(32, 33.5)];
    [reward closePath];
    [HXDemoTheme.accentColor setFill];
    [reward fill];
}

/// 列表用三行缩略图与文字强调连续阅读。
+ (void)drawList {
    for (NSUInteger index = 0; index < 3; index++) {
        CGFloat top = 9 + index * 11;
        [self fillRect:CGRectMake(8, top, 9, 8) radius:2 strong:index == 1];
        [self lineFrom:CGPointMake(22, top + 1.5) to:CGPointMake(39, top + 1.5)];
        [self lineFrom:CGPointMake(22, top + 6) to:CGPointMake(index == 1 ? 32 : 35, top + 6)];
    }
}

/// 瀑布流以错落的双列卡片表达。
+ (void)drawWaterfall {
    [self fillRect:CGRectMake(8, 8, 14, 19) radius:3 strong:NO];
    [self outlineRect:CGRectMake(8, 8, 14, 19) radius:3];
    [self fillRect:CGRectMake(26, 8, 14, 12) radius:3 strong:YES];
    [self fillRect:CGRectMake(8, 31, 14, 9) radius:3 strong:YES];
    [self fillRect:CGRectMake(26, 24, 14, 16) radius:3 strong:NO];
    [self outlineRect:CGRectMake(26, 24, 14, 16) radius:3];
}

/// Banner 用横向内容与分页圆点表达轮播。
+ (void)drawBanner {
    [self fillRect:CGRectMake(6, 11, 36, 23) radius:4 strong:NO];
    [self outlineRect:CGRectMake(6, 11, 36, 23) radius:4];
    [self fillRect:CGRectMake(10, 15, 11, 15) radius:2 strong:YES];
    [self lineFrom:CGPointMake(25, 17) to:CGPointMake(37, 17)];
    [self lineFrom:CGPointMake(25, 21.5) to:CGPointMake(34, 21.5)];
    [self fillRect:CGRectMake(25, 27, 9, 2.5) radius:1.25 strong:YES];
    [self fillRect:CGRectMake(17, 38, 7, 3) radius:1.5 strong:YES];
    [self fillRect:CGRectMake(27, 38, 3, 3) radius:1.5 strong:NO];
    [self fillRect:CGRectMake(33, 38, 3, 3) radius:1.5 strong:NO];
}
/// 视频用宽画幅、播放三角与进度条表达观看场景。
+ (void)drawVideo {
    [self fillRect:CGRectMake(6, 9, 36, 26) radius:5 strong:NO];
    [self outlineRect:CGRectMake(6, 9, 36, 26) radius:5];
    UIBezierPath *play = self.linePath;
    [play moveToPoint:CGPointMake(21, 15)];
    [play addLineToPoint:CGPointMake(30, 21)];
    [play addLineToPoint:CGPointMake(21, 27)];
    [play closePath];
    [HXDemoTheme.accentColor setFill];
    [play fill];
    [self lineFrom:CGPointMake(10, 40) to:CGPointMake(38, 40)];
    [self fillRect:CGRectMake(17, 37.5, 5, 5) radius:2.5 strong:YES];
}
@end
